# Dashboard Test Scenarios

**Dashboard:** Indonesia Palm Oil Plantation Performance (Tableau Public)
**Tested against:** `sql/04_dashboard_test.sql`, which runs on the same CSVs Tableau reads (`data_clean/tableau_*.csv`)
**Tester:** Indira Rubita Bianca  ·  **Date:** 16 December 2026

How to test: run the SQL query for each scenario, set the dashboard to the stated state, and read the value from the tile, tooltip (hover) or axis. Then fill in **Actual** and **Status** (PASS / FAIL). Totals that the web view cannot sum were read from the Tableau Desktop status bar. A value counts as matching when it is equal after the dashboard's display rounding (e.g. 47,236,622 → 47.24M).

## A. Numbers: dashboard vs SQL

| ID | Scenario | Dashboard state / steps | Expected (SQL) | Actual (dashboard) | Status |
|---|---|---|---|---|---|
| TS01 | KPI tiles, 2025 | Overview, Pilih Tahun = 2025, no filters | Production 47,236,622 t (47.24M) · Area 16,160,115 ha (16.16M) · Productivity 3,584 kg/ha · Share PBS 57.9% · YoY +4.0% | 16.16M · 47.24M · 3,584 · 57.9% · 4.0% | PASS |
| TS02 | KPI tiles, 2024 | Pilih Tahun = 2024 | Production 45.44M · Area 16.01M · Productivity 3,529 · Share PBS 58.0% · YoY -3.5% | 16.01M · 45.44M · 3,529 · 58.0% · -3.5% | PASS |
| TS03 | KPI tiles, 2023 (no prior year) | Pilih Tahun = 2023 | Production 47.08M · Area 15.93M · Productivity 3,630 · Share PBS 60.9% · **YoY blank** (2022 not in scope) | 15.93M · 47.08M · 3,630 · 60.9% · YoY blank | PASS |
| TS04 | Parameter drives every chart | Switch 2025 → 2023 → 2025 | KPI, map, bar chart and gap chart all change; Tren Bulanan stays 2023–2025 by design | KPI, map shading, bar lengths and gap dots change per year; trend unchanged | PASS |
| TS05 | Map tooltip, 2025 | Hover Riau / Papua / Papua Barat | Riau 9,502,591 · Papua (merged) 658,805 · Papua Barat (merged) 91,487 | Riau 9,502,591 (3,523 kg/ha) · Papua (merged) 658,805 · Papua Barat not hovered | PASS |
| TS06 | Bar chart + drill-down, 2025 | Hover bars; click ⊞ on Island | Sumatera 26,298,576 (PR 13,672,402 · PBS 10,654,472 · PBN 1,971,702) · Kalimantan 19,019,645 · drill-down shows Riau 9,502,591 under Sumatera | Drill-down Island → Province works, Riau ranked first in Sumatera; Riau PR segment tooltip 5,540,091 (SQL: 5,540,091) | PASS |
| TS07 | Category filter | Producer Category = Smallholder (PR) only, 2025 | Bar chart total 17,745,022 · map & trend show PR only · **KPI unchanged** (47.24M) | Bar, map and trend show PR only; KPI stays 47.24M (web view shows no grand total, behaviour checked) | PASS |
| TS08 | Map → filter action | Click Riau on the map | Tren Bulanan shows Riau only (sum of all months 27,861,163) · bar chart shows Sumatera/Riau only · gap chart shows Riau only · click empty area resets | Bar shows Sumatera (Riau) only, trend rescales to Riau (≈0.2–0.55M t/month), gap shows Riau only | PASS |
| TS09 | Gap chart, 2025 | No filters | Riau PBS 4,056 vs PR 3,179 kg/ha · 23 provinces shown (TM ≥ 10,000 ha rule; e.g. Kepulauan Riau hidden) | Riau PR ≈3,180 · PBS ≈4,050 (axis) · 23 provinces listed in Tableau Desktop; Kepulauan Riau not shown | PASS |
| TS10 | Monthly vs annual total | Tren Bulanan, no filters; compare status-bar sum | Monthly 139,755,424 vs annual 139,757,121 → diff **-1,697 t**. Expected, not a bug: BPS typo for Maluku Utara Jan 2023 (-1,724) plus rounding (see V05) | Tableau Desktop status bar: 139,755,424 (monthly) vs 139,757,121 (annual) | PASS |
| TS11 | Validation dashboard | Data Validation tab | 13 tests (V01–V13), 27 detail rows, FAIL = V05 & V07 | Web view: 13 tests, 27 detail rows (V05 3 · V07 2 · V11 8 · V12 11 · V13 3), FAIL on V05 & V07 | PASS |

## B. Display checks (dashboard shown as required)

| ID | Check | Expected | Status |
|---|---|---|---|
| TS12a | Tabs on Tableau Public | Only 2 tabs: Overview, Data Validation | PASS |
| TS12b | Map coverage | No "unknown" locations; all 38 provinces covered (6 Papua provinces via 2 merged regions) | PASS |
| TS12c | Number formats | Millions with 2 decimals, productivity without decimals, percentages with 1 decimal | PASS |
| TS12d | Colors | Same category colors in every chart (PBN blue, PBS orange, PR red); validation PASS green / FAIL red / FLAG orange | PASS |
| TS12e | Titles & source | Dashboard title and "Source: BPS…" line visible, nothing cut off | PASS |
| TS12f | Web interactivity | On public.tableau.com: parameter, filter and map click all work | PASS |

**Result: 11/11 number scenarios PASS, 6/6 display checks PASS.**

## C. Findings log

| # | Found in | Description | Impact | Action |
|---|---|---|---|---|
| 1 | V05 / TS10 | BPS monthly table lists Maluku Utara PBS Jan 2023 as "2" t; the annual total implies ~1,726 t | Monthly trend is 1,724 t below annual total | Kept as published; documented |
| 2 | V05 | BPS 2025 monthly "ALL" table for Kalimantan Timur is 29,438 t above its annual total and above PBN+PBS+PR | National monthly "ALL" total inflated | Dashboard sums categories instead of using the ALL table |
| 3 | V07 | Sumatera Selatan 2024 reported productivity 3,684 vs recalculated 3,664 kg/ha | Small inconsistency inside BPS table | Dashboard recalculates productivity from production ÷ TM area |
| 4 | Extraction | BPS Table 1.17 (2024 ed.): Indonesian title says 2023, English title says 2024 | Risk of mislabelled year | Indonesian title used; confirmed by V06 (matches 2023 annual table) |
| 5 | Mapping | 4 new Papua provinces not in Tableau's map; 2023 data still reported under the old 2 provinces | Province-level map/YoY not comparable for Papua | Mapped to `region_2023` (pre-2022 borders) |
| _(add any issue you find while testing)_ | | | | |
