-- =====================================================================
-- 04_dashboard_test.sql  |  Expected values for the dashboard test scenarios
-- Each query = one scenario in docs/test_scenarios.md (TS01 ... TS12).
-- Run each query (select it, Ctrl+Enter), write the result in the
-- "Expected (SQL)" column, then compare with what the dashboard shows.
-- Source tables are the same CSVs Tableau reads (tableau_*), so any
-- difference points to a dashboard (calculation / filter / format) issue.
-- =====================================================================

-- TS01-TS04  KPI tiles per year (Pilih Tahun = 2023 / 2024 / 2025)
WITH y AS (
    SELECT year,
           SUM(production_ton)                       AS prod,
           SUM(total_area_ha)                        AS area,
           SUM(production_ton) * 1000.0 / SUM(tm_ha) AS kg_ha,
           SUM(CASE WHEN producer_category = 'Private Estate (PBS)'
                    THEN production_ton END) * 100.0 / SUM(production_ton) AS share_pbs_pct
    FROM tableau_province_year
    GROUP BY year
)
SELECT year,
       prod, ROUND(prod / 1e6, 2)  AS prod_mio,
       area, ROUND(area / 1e6, 2)  AS area_mio,
       ROUND(kg_ha, 0)             AS productivity_kg_ha,
       ROUND(share_pbs_pct, 1)     AS share_pbs_pct,
       ROUND(100.0 * (prod - LAG(prod) OVER (ORDER BY year)) / LAG(prod) OVER (ORDER BY year), 1) AS yoy_pct
FROM y ORDER BY year;

-- TS05  Map tooltip 2025: Riau, and the two merged Papua regions
SELECT region_2023, SUM(production_ton) AS production_ton
FROM tableau_province_year
WHERE year = 2025 AND region_2023 IN ('Riau',
      'Papua (incl. Selatan, Tengah, Pegunungan)', 'Papua Barat (incl. Papua Barat Daya)')
GROUP BY region_2023;

-- TS06  Bar chart 2025: island totals and category split (Sumatera, Kalimantan)
SELECT island, producer_category, SUM(production_ton) AS production_ton
FROM tableau_province_year
WHERE year = 2025 AND island IN ('Sumatera', 'Kalimantan')
GROUP BY island, producer_category
UNION ALL
SELECT island, 'TOTAL', SUM(production_ton)
FROM tableau_province_year
WHERE year = 2025 AND island IN ('Sumatera', 'Kalimantan')
GROUP BY island;

-- TS07  Category filter = Smallholder (PR) only, 2025 (bar chart total)
SELECT producer_category, SUM(production_ton) AS production_ton
FROM tableau_province_year
WHERE year = 2025
GROUP BY producer_category;

-- TS08  Map action: click Riau -> Tren Bulanan total (all months 2023-2025)
SELECT SUM(production_ton) AS riau_monthly_total
FROM tableau_monthly
WHERE region_2023 = 'Riau';

-- TS09  Gap chart 2025: Riau PBS vs PR, and provinces shown (TM >= 10,000 ha)
SELECT province, producer_category,
       ROUND(SUM(production_ton) * 1000.0 / SUM(tm_ha), 0) AS productivity_kg_ha
FROM tableau_province_year
WHERE year = 2025 AND province = 'Riau' AND producer_category <> 'Government Estate (PBN)'
GROUP BY province, producer_category;

SELECT COUNT(DISTINCT province) AS provinces_shown
FROM tableau_province_year
WHERE year = 2025 AND producer_category <> 'Government Estate (PBN)' AND tm_ha >= 10000;

-- TS10  Tren Bulanan grand total vs annual table (known source anomaly)
SELECT (SELECT SUM(production_ton) FROM tableau_monthly)       AS monthly_total,
       (SELECT SUM(production_ton) FROM tableau_province_year) AS annual_total,
       (SELECT SUM(production_ton) FROM tableau_monthly)
     - (SELECT SUM(production_ton) FROM tableau_province_year) AS diff;

-- TS11  Validation dashboard: number of tests and non-rounding detail rows
SELECT (SELECT COUNT(*) FROM validation_summary) AS tests,
       (SELECT COUNT(*) FROM validation_detail WHERE note NOT LIKE 'rounding%') AS detail_rows;
