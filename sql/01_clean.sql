-- =====================================================================
-- 01_clean.sql  |  Indonesia Palm Oil Dashboard
-- Input : raw_* tables imported from data_raw/*.csv (all columns TEXT)
-- Output: dim_province, fact_province_year, fact_monthly, fact_national
-- Rules :
--   * Only CPO (crude palm oil) production goes to the main facts.
--     TBS (fresh fruit bunch) rows are kept only for validation (03_validation.sql).
--   * Year 2024 is published in both editions -> take the latest edition (2025).
--   * '–' (nil) in BPS = 0. Exception: 2023 data for 4 new Papua provinces is
--     'not available' (reported inside the parent province) -> kept as NULL.
-- =====================================================================

DROP TABLE IF EXISTS dim_province;
CREATE TABLE dim_province (
    prov_no        INTEGER PRIMARY KEY,
    province       TEXT,
    island         TEXT,
    region_2023    TEXT   -- comparable region across years (pre-2022 Papua borders)
);
INSERT INTO dim_province (prov_no, province)
SELECT DISTINCT CAST(prov_no AS INTEGER), province
FROM raw_province_by_status
WHERE CAST(edition AS INTEGER) = 2025 AND CAST(prov_no AS INTEGER) > 0;

UPDATE dim_province SET island = CASE
    WHEN prov_no BETWEEN 1  AND 10 THEN 'Sumatera'
    WHEN prov_no BETWEEN 11 AND 16 THEN 'Jawa'
    WHEN prov_no BETWEEN 17 AND 19 THEN 'Bali & Nusa Tenggara'
    WHEN prov_no BETWEEN 20 AND 24 THEN 'Kalimantan'
    WHEN prov_no BETWEEN 25 AND 30 THEN 'Sulawesi'
    WHEN prov_no BETWEEN 31 AND 32 THEN 'Maluku'
    ELSE 'Papua' END;

UPDATE dim_province SET region_2023 = CASE
    WHEN prov_no IN (33, 34)         THEN 'Papua Barat (incl. Papua Barat Daya)'
    WHEN prov_no IN (35, 36, 37, 38) THEN 'Papua (incl. Selatan, Tengah, Pegunungan)'
    ELSE province END;

-- ---------------------------------------------------------------------
-- Province x status x year (area by maturity + CPO production)
-- ---------------------------------------------------------------------
DROP TABLE IF EXISTS fact_province_year;
CREATE TABLE fact_province_year AS
WITH src AS (
    SELECT CAST(a.edition AS INTEGER)  AS edition,
           CAST(a.year    AS INTEGER)  AS year,
           a.status,
           CAST(a.prov_no AS INTEGER)  AS prov_no,
           CAST(NULLIF(a.tbm_ha, '')            AS REAL) AS tbm_ha,
           CAST(NULLIF(a.tm_ha, '')             AS REAL) AS tm_ha,
           CAST(NULLIF(a.ttm_ha, '')            AS REAL) AS ttm_ha,
           CAST(NULLIF(a.total_area_ha, '')     AS REAL) AS total_area_ha,
           CAST(NULLIF(a.production_ton, '')    AS REAL) AS production_ton,
           CAST(NULLIF(a.productivity_kg_ha,'') AS REAL) AS productivity_reported
    FROM raw_province_area_detail a
    WHERE a.prod_form = 'CPO' AND CAST(a.prov_no AS INTEGER) > 0
),
latest AS (   -- keep the newest edition for each year
    SELECT s.* FROM src s
    WHERE s.edition = (SELECT MAX(edition) FROM src s2 WHERE s2.year = s.year)
)
SELECT l.year,
       l.prov_no,
       p.province,
       p.island,
       p.region_2023,
       l.status,
       CASE WHEN l.year = 2023 AND l.prov_no IN (34,36,37,38) THEN 'in parent province'
            ELSE 'reported' END                                   AS data_note,
       CASE WHEN l.year = 2023 AND l.prov_no IN (34,36,37,38) THEN NULL ELSE IFNULL(l.tbm_ha,0) END         AS tbm_ha,
       CASE WHEN l.year = 2023 AND l.prov_no IN (34,36,37,38) THEN NULL ELSE IFNULL(l.tm_ha,0) END          AS tm_ha,
       CASE WHEN l.year = 2023 AND l.prov_no IN (34,36,37,38) THEN NULL ELSE IFNULL(l.ttm_ha,0) END         AS ttm_ha,
       CASE WHEN l.year = 2023 AND l.prov_no IN (34,36,37,38) THEN NULL ELSE IFNULL(l.total_area_ha,0) END  AS total_area_ha,
       CASE WHEN l.year = 2023 AND l.prov_no IN (34,36,37,38) THEN NULL ELSE IFNULL(l.production_ton,0) END AS production_ton,
       l.productivity_reported                                    AS productivity_reported_kg_ha,
       ROUND(l.production_ton * 1000.0 / NULLIF(l.tm_ha, 0), 1)   AS productivity_calc_kg_ha,
       l.edition                                                  AS source_edition
FROM latest l
JOIN dim_province p ON p.prov_no = l.prov_no;

-- ---------------------------------------------------------------------
-- Monthly CPO production per province x status
-- ---------------------------------------------------------------------
DROP TABLE IF EXISTS fact_monthly;
CREATE TABLE fact_monthly AS
WITH src AS (
    SELECT CAST(edition AS INTEGER) AS edition, CAST(year AS INTEGER) AS year, status,
           CAST(prov_no AS INTEGER) AS prov_no, CAST(month AS INTEGER) AS month,
           CAST(NULLIF(production_ton,'') AS REAL) AS production_ton
    FROM raw_monthly_production
    WHERE prod_form = 'CPO' AND CAST(prov_no AS INTEGER) > 0 AND CAST(month AS INTEGER) BETWEEN 1 AND 12
),
latest AS (
    SELECT s.* FROM src s
    WHERE s.edition = (SELECT MAX(edition) FROM src s2 WHERE s2.year = s.year)
)
SELECT l.year, l.month,
       DATE(printf('%04d-%02d-01', l.year, l.month)) AS month_date,
       l.prov_no, p.province, p.island, p.region_2023, l.status,
       CASE WHEN l.year = 2023 AND l.prov_no IN (34,36,37,38) THEN NULL
            ELSE IFNULL(l.production_ton, 0) END AS production_ton,
       l.edition AS source_edition
FROM latest l
JOIN dim_province p ON p.prov_no = l.prov_no;

-- ---------------------------------------------------------------------
-- National series 2003-2025 (latest edition wins for overlapping years)
-- ---------------------------------------------------------------------
DROP TABLE IF EXISTS fact_national;
CREATE TABLE fact_national AS
WITH src AS (
    SELECT CAST(edition AS INTEGER) AS edition, CAST(year AS INTEGER) AS year,
           status, metric, CAST(NULLIF(value,'') AS REAL) AS value
    FROM raw_national_by_status
)
SELECT year, status,
       MAX(CASE WHEN metric = 'area_ha'        THEN value END) AS area_ha,
       MAX(CASE WHEN metric = 'production_ton' THEN value END) AS production_ton,
       MAX(edition) AS source_edition
FROM src s
WHERE s.edition = (SELECT MAX(edition) FROM src s2 WHERE s2.year = s.year)
GROUP BY year, status;
