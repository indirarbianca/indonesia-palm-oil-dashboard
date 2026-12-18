# Indonesia Palm Oil Plantation Performance Dashboard (2023–2025)

An end-to-end BI project: official BPS statistics extracted from PDF, cleaned and modelled in SQL, reconciled with automated data-quality checks, and visualised in an interactive Tableau dashboard.

**🔗 Live dashboard:** [Tableau Public: palm-oil](https://public.tableau.com/app/profile/indira.bianca/viz/palm-oil/Overview)

![Overview dashboard](docs/img/overview.png)

---

## Business questions
1. Which provinces and producer groups (smallholders, private estates, government estates) drive Indonesia's crude palm oil (CPO) production?
2. Where is the productivity gap between smallholders and private estates largest, and how much extra supply would closing it unlock?
3. How does production move across years and months (seasonality)?
4. Can the official figures be trusted as published? Do they reconcile?

## Data
| Source | Content | Used for |
|---|---|---|
| BPS, [*Statistik Tanaman Perkebunan Tahunan Indonesia 2024*](https://www.bps.go.id/id/publication/2025/08/29/8d2a6ab3510f9828daf73191) | Area & CPO production by province × producer group (2023–2024), monthly production, national series 2003–2024 | Facts 2023, cross-edition check |
| BPS, *Statistik Tanaman Perkebunan Tahunan Indonesia 2025* | Same tables for 2024–2025, plus a fresh fruit bunch (TBS) version | Facts 2024–2025, unit check |

- **Coverage:** 38 provinces · 3 producer groups (PBN = government, PBS = private, PR = smallholder) · 2023–2025 annual & monthly
- **Size:** about 10,000 rows extracted from 61 PDF table pages
- **Key fields:** immature (TBM), mature (TM) and damaged (TTM) area in ha; CPO production in tonnes

## Approach
```
BPS PDF ──Python (pdfplumber)──► raw CSV ──SQLite──► clean facts ──► KPI & validation SQL ──► CSV ──► Tableau Public
                                                        │
                                                        └──► Excel / Power Query cross-check
```
| Step | What | Files |
|---|---|---|
| 1. Extract | Parse 61 table pages; strip the BPS watermark; keep values exactly as published | `scripts/01_extract_bps_pdf.py` |
| 2. Clean & model | Type casting, latest-edition rule, province → island → comparable region mapping (Papua was split in 2022), CPO only | `sql/01_clean.sql` |
| 3. KPI analysis | `JOIN`, self-join, `GROUP BY`, CTE, window function `LAG` | `sql/02_kpi_analysis.sql` |
| 4. Validation | 13 automated reconciliation & anomaly tests | `sql/03_validation.sql` |
| 5. Excel check | Power Query group-by + `SUMIFS` reconciliation + CAGR | `excel/palm_oil_excel_check.xlsx` |
| 6. Dashboard | KPI tiles, map filter action, drill-down, parameter, validation page | Tableau Public |
| 7. Dashboard testing | 11 number scenarios + 6 display checks (dashboard vs SQL) | `sql/04_dashboard_test.sql`, `docs/test_scenarios.md` |

## KPIs
| KPI | Definition |
|---|---|
| CPO production | Sum of production (t), selected year |
| Planted area | TBM + TM + TTM (ha) |
| Productivity | CPO production ÷ mature area (kg/ha) |
| YoY production | (this year − last year) ÷ last year |
| Private-estate share | PBS production ÷ total production |

Dashboard features: year parameter, producer-group filter, click-a-province filter action, island → province drill-down, monthly trend, PBS vs PR productivity dot plot.

## Data validation
| Test | Result |
|---|---|
| V01 Completeness: 38 provinces per year × group | PASS |
| V02 PBN + PBS + PR = published total | PASS (rounding ≤ 5) |
| V03 Sum of provinces = national row | PASS (rounding ≤ 5) |
| V04 2024 identical across both editions | PASS |
| V05 Monthly Jan–Dec sum = annual total | **FAIL**: 3 mismatches from 2 source errors |
| V06 Monthly-table annual = annual-table production | PASS (rounding) |
| V07 Published productivity = production ÷ mature area | **FAIL**: 2 cases |
| V08 TBM + TM + TTM = total area | PASS (rounding) |
| V09 CPO/TBS extraction rate 18–26% (unit check) | PASS |
| V10 Dashboard dataset rebuilds SQL totals | PASS (rounding) |
| V11–V13 Anomaly flags (YoY > 30%, productivity out of range, extreme months) | 22 flags for review |

**Issues found in the official source:**
- Maluku Utara private-estate production for January 2023 is printed as **2 t**; the annual total implies about 1,726 t.
- The Kalimantan Timur 2025 monthly total is **29,438 t** above its annual figure.
- Sumatera Selatan 2024 productivity is published as 3,684 kg/ha, but production ÷ area gives **3,664**.
- In Table 1.17 (2024 edition), the Indonesian title says 2023 while the English title says 2024.

**Structural issue handled:** four new Papua provinces have no 2023 data. They were mapped to the pre-2022 borders so that years can be compared.

**Dashboard testing:** all 11 number scenarios and 6 display checks passed (see [`docs/test_scenarios.md`](docs/test_scenarios.md)).

## Key insights
1. **The 2024 production drop (-3.5%) came entirely from private estates** (-8.0%). Smallholders grew +4.6% in both 2024 and 2025.
2. **Closing the smallholder productivity gap** where private estates perform better would add about **2.94M t CPO (+6.2%)**. **Riau accounts for 52% of that**, followed by Kalimantan Barat and Kalimantan Tengah.
3. **The two main islands work differently.** In Kalimantan, 81% of production comes from private estates; in Sumatera, smallholders produce more than private estates.
4. **Seasonality:** production peaks in October, about 33% above February, the lowest month.
5. **Replanting signals:** damaged-area share is highest in Jambi (10.8%) and Aceh (8.5%). Smallholders have 19% immature area, which points to more smallholder supply in the coming years.

Full write-up with recommendations: [`docs/insights.md`](docs/insights.md)

## Limitations
- Province-level, annual data: a benchmark, not estate-level operations.
- Province totals are rebuilt from the producer groups, so they can differ from BPS totals by ≤ 5 t because of rounding.
- Causes (weather, tree age, replanting) are not in the data. They are stated as hypotheses.

## Repository structure
```
├── data_raw/      raw CSVs extracted from the BPS PDFs + extraction log
├── data_clean/    CSVs exported from SQL and used by Tableau
├── scripts/       PDF extraction (Python)
├── sql/           01 clean · 02 KPI · 03 validation · 04 dashboard tests
├── excel/         Power Query + formula cross-check
└── docs/          insights, test scenarios, screenshots
```

## Reproduce
1. Download both BPS PDFs from the links above. Run `python scripts/01_extract_bps_pdf.py <pdf_folder> data_raw`.
2. In DB Browser for SQLite, import the `data_raw/raw_*.csv` files and run `sql/01` → `02` → `03`.
3. Export the `tableau_*` and `validation_*` tables to `data_clean/` and connect Tableau to them.

## Tools
Python (pdfplumber, pandas) · SQL (SQLite, DB Browser) · Excel (Power Query, SUMIFS) · Tableau Public

---
**Author:** Indira Rubita Bianca, Data Science, BINUS University
