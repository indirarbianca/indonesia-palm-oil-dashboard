-- =====================================================================
-- 03_validation.sql  |  Data validation & anomaly checks
-- Run after 01_clean.sql and 02_kpi_analysis.sql.
-- Builds two tables:
--   validation_summary  : one row per test (PASS / FAIL / FLAG)
--   validation_detail   : every row that failed or was flagged
-- FAIL = data does not reconcile (beyond tolerance)
-- FLAG = data reconciles but looks unusual -> needs a human check
-- =====================================================================

DROP TABLE IF EXISTS validation_detail;
CREATE TABLE validation_detail (
    test_id TEXT, year INTEGER, province TEXT, status TEXT,
    expected REAL, actual REAL, diff REAL, note TEXT
);

-- Helper view: raw province x status table, typed
DROP VIEW IF EXISTS v_raw_ps;
CREATE VIEW v_raw_ps AS
SELECT CAST(edition AS INTEGER) edition, CAST(year AS INTEGER) year, prod_form,
       CAST(prov_no AS INTEGER) prov_no, province, status,
       IFNULL(CAST(NULLIF(area_ha,'') AS REAL),0)        area_ha,
       IFNULL(CAST(NULLIF(production_ton,'') AS REAL),0) production_ton
FROM raw_province_by_status;

DROP VIEW IF EXISTS v_raw_detail;
CREATE VIEW v_raw_detail AS
SELECT CAST(edition AS INTEGER) edition, CAST(year AS INTEGER) year, prod_form, status,
       CAST(prov_no AS INTEGER) prov_no, province,
       IFNULL(CAST(NULLIF(tbm_ha,'') AS REAL),0) tbm_ha,
       IFNULL(CAST(NULLIF(tm_ha,'') AS REAL),0) tm_ha,
       IFNULL(CAST(NULLIF(ttm_ha,'') AS REAL),0) ttm_ha,
       IFNULL(CAST(NULLIF(total_area_ha,'') AS REAL),0) total_area_ha,
       IFNULL(CAST(NULLIF(production_ton,'') AS REAL),0) production_ton,
       CAST(NULLIF(productivity_kg_ha,'') AS REAL) productivity_kg_ha
FROM raw_province_area_detail;

DROP VIEW IF EXISTS v_raw_monthly;
CREATE VIEW v_raw_monthly AS
SELECT CAST(edition AS INTEGER) edition, CAST(year AS INTEGER) year, status,
       CAST(prov_no AS INTEGER) prov_no, province, CAST(month AS INTEGER) month,
       IFNULL(CAST(NULLIF(production_ton,'') AS REAL),0) production_ton
FROM raw_monthly_production;

-- V01 Completeness: 38 provinces for every year x status in the clean fact table
INSERT INTO validation_detail
SELECT 'V01', year, NULL, status, 38, COUNT(*), COUNT(*) - 38, 'province rows'
FROM fact_province_year GROUP BY year, status HAVING COUNT(*) <> 38;

-- V02 PBN + PBS + PR = Total column (per province, production and area; tol. 5)
INSERT INTO validation_detail
SELECT 'V02', t.year, t.province, t.prod_form || ' ed' || t.edition,
       t.production_ton, SUM(s.production_ton), SUM(s.production_ton) - t.production_ton,
       CASE WHEN ABS(SUM(s.production_ton) - t.production_ton) <= 5 THEN 'rounding (<=5) production'
            ELSE 'production: categories vs total' END
FROM v_raw_ps t
JOIN v_raw_ps s ON s.edition=t.edition AND s.year=t.year AND s.prod_form=t.prod_form
               AND s.prov_no=t.prov_no AND s.status <> 'ALL'
WHERE t.status = 'ALL'
GROUP BY t.edition, t.year, t.prod_form, t.prov_no
HAVING SUM(s.production_ton) <> t.production_ton;

INSERT INTO validation_detail
SELECT 'V02', t.year, t.province, t.prod_form || ' ed' || t.edition,
       t.area_ha, SUM(s.area_ha), SUM(s.area_ha) - t.area_ha,
       CASE WHEN ABS(SUM(s.area_ha) - t.area_ha) <= 5 THEN 'rounding (<=5) area'
            ELSE 'area: categories vs total' END
FROM v_raw_ps t
JOIN v_raw_ps s ON s.edition=t.edition AND s.year=t.year AND s.prod_form=t.prod_form
               AND s.prov_no=t.prov_no AND s.status <> 'ALL'
WHERE t.status = 'ALL'
GROUP BY t.edition, t.year, t.prod_form, t.prov_no
HAVING SUM(s.area_ha) <> t.area_ha;

-- V03 Sum of 38 provinces = INDONESIA row (tolerance 5 ton for rounding)
INSERT INTO validation_detail
SELECT 'V03', n.year, 'INDONESIA', n.status || ' ' || n.prod_form || ' ed' || n.edition,
       n.production_ton, SUM(p.production_ton), SUM(p.production_ton) - n.production_ton,
       CASE WHEN ABS(SUM(p.production_ton) - n.production_ton) <= 5 THEN 'rounding (<=5 ton)'
            ELSE 'does not reconcile' END
FROM v_raw_ps n
JOIN v_raw_ps p ON p.edition=n.edition AND p.year=n.year AND p.prod_form=n.prod_form
               AND p.status=n.status AND p.prov_no > 0
WHERE n.prov_no = 0
GROUP BY n.edition, n.year, n.prod_form, n.status
HAVING SUM(p.production_ton) <> n.production_ton;

-- V04 Year 2024 is identical in edition 2024 and edition 2025
INSERT INTO validation_detail
SELECT 'V04', 2024, a.province, a.status, a.production_ton, b.production_ton,
       b.production_ton - a.production_ton, 'revision between editions'
FROM v_raw_ps a
JOIN v_raw_ps b ON b.year=a.year AND b.prod_form=a.prod_form AND b.prov_no=a.prov_no
               AND b.status=a.status AND b.edition=2025
WHERE a.edition=2024 AND a.year=2024 AND a.prod_form='CPO'
  AND (a.production_ton <> b.production_ton OR a.area_ha <> b.area_ha);

-- V05 Monthly Jan-Dec sum = annual total printed in the same monthly table (tol. 5 ton)
INSERT INTO validation_detail
SELECT 'V05', m.year, m.province, m.status || ' ed' || m.edition,
       t.production_ton, SUM(m.production_ton), SUM(m.production_ton) - t.production_ton,
       CASE WHEN ABS(SUM(m.production_ton) - t.production_ton) <= 5 THEN 'rounding (<=5 ton)'
            ELSE 'does not reconcile' END
FROM v_raw_monthly m
JOIN v_raw_monthly t ON t.edition=m.edition AND t.year=m.year AND t.status=m.status
                    AND t.prov_no=m.prov_no AND t.month=0
WHERE m.month BETWEEN 1 AND 12
GROUP BY m.edition, m.year, m.status, m.prov_no
HAVING SUM(m.production_ton) <> t.production_ton;

-- V06 Annual total in monthly table = production in the annual area table
INSERT INTO validation_detail
SELECT 'V06', t.year, t.province, t.status || ' ed' || t.edition,
       a.production_ton, t.production_ton, t.production_ton - a.production_ton,
       CASE WHEN ABS(t.production_ton - a.production_ton) <= 5 THEN 'rounding (<=5 ton)'
            ELSE 'monthly table vs annual table' END
FROM v_raw_monthly t
JOIN v_raw_detail a ON a.edition=t.edition AND a.year=t.year AND a.status=t.status
                   AND a.prov_no=t.prov_no AND a.prod_form='CPO'
WHERE t.month = 0 AND t.production_ton <> a.production_ton;

-- V07 Reported productivity = production / TM area (tolerance 0.5%)
INSERT INTO validation_detail
SELECT 'V07', year, province, status || ' ' || prod_form || ' ed' || edition,
       ROUND(production_ton*1000.0/tm_ha, 1), productivity_kg_ha,
       ROUND(productivity_kg_ha - production_ton*1000.0/tm_ha, 1),
       'reported vs recalculated kg/ha'
FROM v_raw_detail
WHERE prov_no > 0 AND tm_ha > 0 AND productivity_kg_ha IS NOT NULL
  AND ABS(productivity_kg_ha - production_ton*1000.0/tm_ha) > 0.005 * productivity_kg_ha;

-- V08 TBM + TM + TTM = total area
INSERT INTO validation_detail
SELECT 'V08', year, province, status || ' ed' || edition,
       total_area_ha, tbm_ha + tm_ha + ttm_ha, tbm_ha + tm_ha + ttm_ha - total_area_ha,
       CASE WHEN ABS(tbm_ha + tm_ha + ttm_ha - total_area_ha) <= 5 THEN 'rounding (<=5 ha)'
            ELSE 'area components vs total' END
FROM v_raw_detail
WHERE prod_form='CPO' AND tbm_ha + tm_ha + ttm_ha <> total_area_ha;

-- V09 Unit check: CPO / TBS extraction rate must be 18%-26% (catches TBS-CPO mix-up)
INSERT INTO validation_detail
SELECT 'V09', c.year, c.province, c.status, NULL,
       ROUND(100.0 * c.production_ton / t.production_ton, 1), NULL,
       'CPO/TBS % outside 18-26%'
FROM v_raw_ps c
JOIN v_raw_ps t ON t.edition=c.edition AND t.year=c.year AND t.prov_no=c.prov_no
               AND t.status=c.status AND t.prod_form='TBS'
WHERE c.prod_form='CPO' AND t.production_ton > 1000
  AND (100.0*c.production_ton/t.production_ton NOT BETWEEN 18 AND 26);

-- V10 Clean facts: no negatives, Tableau totals rebuild the SQL totals
INSERT INTO validation_detail
SELECT 'V10', year, province, status, 0, production_ton, NULL, 'negative value'
FROM fact_province_year WHERE production_ton < 0 OR total_area_ha < 0;

INSERT INTO validation_detail
SELECT 'V10', a.year, 'INDONESIA', 'ALL vs PBN+PBS+PR',
       a.prod, b.prod, b.prod - a.prod,
       CASE WHEN ABS(b.prod - a.prod) <= 5 THEN 'rounding (<=5 ton): BPS total column vs sum of categories'
            ELSE 'tableau table total vs SQL total' END
FROM (SELECT year, SUM(production_ton) prod FROM fact_province_year WHERE status='ALL' GROUP BY year) a
JOIN (SELECT year, SUM(production_ton) prod FROM tableau_province_year GROUP BY year) b USING (year)
WHERE a.prod <> b.prod;

-- V11 ANOMALY: YoY production change beyond +/-30% (production >= 10,000 ton)
INSERT INTO validation_detail
SELECT 'V11', b.year, b.region_2023, b.status, a.prod, b.prod,
       ROUND(100.0*(b.prod-a.prod)/a.prod, 1), 'YoY % change'
FROM (SELECT year, region_2023, status, SUM(production_ton) prod
      FROM fact_province_year GROUP BY year, region_2023, status) a
JOIN (SELECT year, region_2023, status, SUM(production_ton) prod
      FROM fact_province_year GROUP BY year, region_2023, status) b
  ON b.region_2023=a.region_2023 AND b.status=a.status AND b.year=a.year+1
WHERE a.prod >= 10000 AND ABS(100.0*(b.prod-a.prod)/a.prod) > 30;

-- V12 ANOMALY: productivity outside 1,500-6,000 kg CPO/ha (TM >= 5,000 ha)
--     expected = the bound that is breached, diff = distance outside the range
INSERT INTO validation_detail
SELECT 'V12', year, province, status,
       CASE WHEN productivity_calc_kg_ha < 1500 THEN 1500 ELSE 6000 END,
       productivity_calc_kg_ha,
       ROUND(productivity_calc_kg_ha - CASE WHEN productivity_calc_kg_ha < 1500 THEN 1500 ELSE 6000 END, 1),
       CASE WHEN productivity_calc_kg_ha < 1500 THEN 'below typical range 1,500-6,000 kg/ha'
            ELSE 'above typical range 1,500-6,000 kg/ha' END
FROM fact_province_year
WHERE tm_ha >= 5000 AND (productivity_calc_kg_ha < 1500 OR productivity_calc_kg_ha > 6000);

-- V13 ANOMALY: single month far from the province's own monthly average (<20% or >200%)
--     expected = province monthly average, actual = that month, diff = actual - expected (ton)
INSERT INTO validation_detail
SELECT 'V13', m.year, m.province, m.status || ' month ' || m.month,
       ROUND(a.avg_prod, 0), m.production_ton, ROUND(m.production_ton - a.avg_prod, 0),
       printf('%.1f%% of province monthly average', 100.0*m.production_ton/a.avg_prod)
FROM fact_monthly m
JOIN (SELECT year, prov_no, status, AVG(production_ton) avg_prod
      FROM fact_monthly GROUP BY year, prov_no, status) a
  ON a.year=m.year AND a.prov_no=m.prov_no AND a.status=m.status
WHERE a.avg_prod >= 500
  AND (m.production_ton < 0.2*a.avg_prod OR m.production_ton > 2*a.avg_prod);

-- ---------------------------------------------------------------------
-- Summary
-- ---------------------------------------------------------------------
DROP TABLE IF EXISTS validation_summary;
CREATE TABLE validation_summary AS
WITH tests(test_id, test_name, test_type) AS (VALUES
 ('V01','Completeness: 38 provinces per year x category','reconciliation'),
 ('V02','PBN + PBS + PR = Total per province','reconciliation'),
 ('V03','Sum of provinces = INDONESIA row','reconciliation'),
 ('V04','2024 identical across editions 2024 & 2025','reconciliation'),
 ('V05','Monthly Jan-Dec sum = annual total in monthly table','reconciliation'),
 ('V06','Monthly-table annual = annual-table production','reconciliation'),
 ('V07','Reported productivity = production / TM area (0.5%)','reconciliation'),
 ('V08','TBM + TM + TTM = total area','reconciliation'),
 ('V09','CPO/TBS extraction rate 18-26% (unit check)','reconciliation'),
 ('V10','No negatives; Tableau dataset rebuilds SQL totals','reconciliation'),
 ('V11','YoY production change > 30%','anomaly'),
 ('V12','Productivity outside 1,500-6,000 kg/ha','anomaly'),
 ('V13','Monthly value <20% or >200% of own average','anomaly'))
SELECT t.test_id, t.test_name, t.test_type,
       COUNT(d.test_id) AS issues,
       SUM(CASE WHEN d.note LIKE 'rounding%' THEN 1 ELSE 0 END) AS rounding_only,
       CASE WHEN COUNT(d.test_id) = 0 THEN 'PASS'
            WHEN t.test_type = 'anomaly' THEN 'FLAG'
            WHEN COUNT(d.test_id) = SUM(CASE WHEN d.note LIKE 'rounding%' THEN 1 ELSE 0 END)
                 THEN 'PASS (rounding)'
            ELSE 'FAIL' END AS result
FROM tests t LEFT JOIN validation_detail d ON d.test_id = t.test_id
GROUP BY t.test_id ORDER BY t.test_id;

SELECT * FROM validation_summary;
