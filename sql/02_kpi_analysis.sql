-- =====================================================================
-- 02_kpi_analysis.sql  |  KPI & analysis queries (run after 01_clean.sql)
-- Run each query one by one (select it, press Ctrl+Enter in DB Browser)
-- Productivity = CPO production / mature area (TM)  -> kg CPO per ha TM
-- =====================================================================

-- Q1. National KPIs per year (status ALL)
SELECT year,
       ROUND(SUM(production_ton) / 1e6, 2)                         AS production_mio_ton,
       ROUND(SUM(total_area_ha)  / 1e6, 2)                         AS area_mio_ha,
       ROUND(SUM(production_ton) * 1000.0 / SUM(tm_ha), 0)         AS productivity_kg_ha,
       ROUND(100.0 * SUM(tbm_ha) / SUM(total_area_ha), 1)          AS tbm_share_pct,
       ROUND(100.0 * SUM(ttm_ha) / SUM(total_area_ha), 1)          AS ttm_share_pct
FROM fact_province_year
WHERE status = 'ALL'
GROUP BY year
ORDER BY year;

-- Q2. YoY production growth per year (window function)
WITH y AS (
    SELECT year, SUM(production_ton) AS prod
    FROM fact_province_year WHERE status = 'ALL' GROUP BY year
)
SELECT year, ROUND(prod/1e6, 2) AS production_mio_ton,
       ROUND(100.0 * (prod - LAG(prod) OVER (ORDER BY year)) / LAG(prod) OVER (ORDER BY year), 2) AS yoy_pct
FROM y;

-- Q3. Share & productivity by producer category (2025)
SELECT status,
       ROUND(SUM(production_ton)/1e6, 2)                                       AS production_mio_ton,
       ROUND(100.0 * SUM(production_ton) /
             (SELECT SUM(production_ton) FROM fact_province_year
              WHERE year = 2025 AND status <> 'ALL'), 1)                       AS production_share_pct,
       ROUND(100.0 * SUM(total_area_ha) /
             (SELECT SUM(total_area_ha) FROM fact_province_year
              WHERE year = 2025 AND status <> 'ALL'), 1)                       AS area_share_pct,
       ROUND(SUM(production_ton) * 1000.0 / SUM(tm_ha), 0)                     AS productivity_kg_ha
FROM fact_province_year
WHERE year = 2025 AND status <> 'ALL'
GROUP BY status
ORDER BY production_mio_ton DESC;

-- Q4. Top 10 provinces 2025 (production, share, productivity)
SELECT province, island,
       ROUND(production_ton/1e6, 2) AS production_mio_ton,
       ROUND(100.0 * production_ton /
             (SELECT SUM(production_ton) FROM fact_province_year WHERE year=2025 AND status='ALL'), 1) AS share_pct,
       ROUND(productivity_calc_kg_ha, 0) AS productivity_kg_ha
FROM fact_province_year
WHERE year = 2025 AND status = 'ALL'
ORDER BY production_ton DESC
LIMIT 10;

-- Q5. Productivity gap: private estates (PBS) vs smallholders (PR), 2025 (self-JOIN)
SELECT s.province,
       ROUND(s.productivity_calc_kg_ha, 0)                              AS pbs_kg_ha,
       ROUND(r.productivity_calc_kg_ha, 0)                              AS pr_kg_ha,
       ROUND(s.productivity_calc_kg_ha - r.productivity_calc_kg_ha, 0)  AS gap_kg_ha,
       ROUND(r.tm_ha, 0)                                                AS pr_mature_ha,
       -- extra CPO if smallholders reached the PBS productivity in that province
       ROUND((s.productivity_calc_kg_ha - r.productivity_calc_kg_ha) * r.tm_ha / 1000.0, 0) AS potential_extra_ton
FROM fact_province_year s
JOIN fact_province_year r
  ON r.prov_no = s.prov_no AND r.year = s.year AND r.status = 'PR'
WHERE s.status = 'PBS' AND s.year = 2025
  AND s.tm_ha >= 10000 AND r.tm_ha >= 10000          -- ignore tiny provinces
ORDER BY potential_extra_ton DESC;

-- Q6. Production growth 2023 -> 2025 per comparable region (handles Papua split)
WITH r AS (
    SELECT region_2023, island, year, SUM(production_ton) AS prod
    FROM fact_province_year WHERE status = 'ALL'
    GROUP BY region_2023, island, year
)
SELECT a.region_2023, a.island,
       ROUND(a.prod/1e3, 0) AS prod_2023_kton,
       ROUND(b.prod/1e3, 0) AS prod_2025_kton,
       ROUND(100.0 * (b.prod - a.prod) / a.prod, 1) AS growth_pct
FROM r a JOIN r b ON b.region_2023 = a.region_2023 AND b.year = 2025
WHERE a.year = 2023 AND a.prod > 0
ORDER BY growth_pct DESC;

-- Q7. Replanting signals per province 2025: young (TBM) and damaged (TTM) area share
SELECT province, island,
       ROUND(total_area_ha/1e3, 0)                    AS area_kha,
       ROUND(100.0 * tbm_ha / total_area_ha, 1)       AS tbm_share_pct,
       ROUND(100.0 * ttm_ha / total_area_ha, 1)       AS ttm_share_pct
FROM fact_province_year
WHERE year = 2025 AND status = 'ALL' AND total_area_ha >= 100000
ORDER BY ttm_share_pct DESC;

-- Q8. Seasonality: average monthly share of annual production (national, 2023-2025)
WITH m AS (
    SELECT year, month, SUM(production_ton) AS prod
    FROM fact_monthly WHERE status = 'ALL' GROUP BY year, month
), t AS (
    SELECT year, SUM(prod) AS annual FROM m GROUP BY year
)
SELECT m.month,
       ROUND(AVG(100.0 * m.prod / t.annual), 2) AS avg_share_pct,
       ROUND(AVG(12.0 * m.prod / t.annual), 3)  AS seasonal_index   -- 1.0 = average month
FROM m JOIN t USING (year)
GROUP BY m.month ORDER BY m.month;

-- Q9. Long-term trend: growth 2015 -> 2025 per producer category (national series)
--     (CAGR is computed later in Excel: =(end/start)^(1/10)-1, since older SQLite has no POWER())
SELECT a.status,
       ROUND(a.area_ha/1e6, 2) AS area_2015_mio_ha, ROUND(b.area_ha/1e6, 2) AS area_2025_mio_ha,
       ROUND(100.0 * (b.area_ha - a.area_ha) / a.area_ha, 1)                      AS area_growth_pct,
       ROUND(a.production_ton/1e6, 2) AS prod_2015_mio_ton, ROUND(b.production_ton/1e6, 2) AS prod_2025_mio_ton,
       ROUND(100.0 * (b.production_ton - a.production_ton) / a.production_ton, 1) AS prod_growth_pct
FROM fact_national a JOIN fact_national b ON b.status = a.status AND b.year = 2025
WHERE a.year = 2015;

-- =====================================================================
-- Tables for Tableau (export each as CSV: File > Export > Table(s) as CSV)
-- Status 'ALL' is excluded on purpose: Tableau rebuilds totals by summing
-- PBN+PBS+PR, and 03_validation compares those totals back to SQL.
-- =====================================================================
DROP TABLE IF EXISTS tableau_province_year;
CREATE TABLE tableau_province_year AS
SELECT year, prov_no, province, island, region_2023,
       CASE status WHEN 'PBN' THEN 'Government Estate (PBN)'
                   WHEN 'PBS' THEN 'Private Estate (PBS)'
                   WHEN 'PR'  THEN 'Smallholder (PR)' END AS producer_category,
       data_note, tbm_ha, tm_ha, ttm_ha, total_area_ha, production_ton
FROM fact_province_year
WHERE status <> 'ALL';

DROP TABLE IF EXISTS tableau_monthly;
CREATE TABLE tableau_monthly AS
SELECT month_date, year, month, prov_no, province, island, region_2023,
       CASE status WHEN 'PBN' THEN 'Government Estate (PBN)'
                   WHEN 'PBS' THEN 'Private Estate (PBS)'
                   WHEN 'PR'  THEN 'Smallholder (PR)' END AS producer_category,
       production_ton
FROM fact_monthly
WHERE status <> 'ALL';

DROP TABLE IF EXISTS tableau_national;
CREATE TABLE tableau_national AS
SELECT year,
       CASE status WHEN 'PBN' THEN 'Government Estate (PBN)'
                   WHEN 'PBS' THEN 'Private Estate (PBS)'
                   WHEN 'PR'  THEN 'Smallholder (PR)' END AS producer_category,
       area_ha, production_ton
FROM fact_national
WHERE status <> 'ALL';
