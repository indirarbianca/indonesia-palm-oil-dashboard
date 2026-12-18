# Insights & Recommendations

Scope: province-level BPS data, 2023–2025 (CPO production, planted area by maturity). These are **industry-level** findings, not estate-level operations, so they work as a benchmark and a starting point for questions, not as final answers.

## 1. Private estates produce most of the oil, but national growth now comes from smallholders
- 2025: private estates (PBS) = **57.9%** of CPO production on **52.7%** of the area. Smallholders (PR) = **37.6%** of production on **43.9%** of the area.
- 2024 production fell **-3.5%**, and **all of it came from PBS**: PBS -8.0% (-2.30M t) while PR **grew +4.6%**. In 2025 PBS recovered +3.8% but is still **4.6% below 2023** (27.35M vs 28.66M t). PR grew +4.6% again.
- The data does not show *why* PBS dropped in 2024. Weather (dry season lag), replanting or age profile are hypotheses to check, not conclusions.

**Recommendation:** Track estate yield against this provincial PBS benchmark every year. If an estate followed the 2024 drop, check whether its own age profile or rainfall explains it.

## 2. The smallholder productivity gap is concentrated in three provinces
- National productivity 2025: PBN **4,630** · PBS **3,727** · PR **3,299** kg CPO/ha mature area.
- In 11 of the 18 provinces with ≥10,000 ha mature area in both groups, PBS outperforms PR. In the other 7 the gap is zero or reversed, so "smallholders are always worse" is **not** true.
- If PR reached the PBS level only where PBS is higher, that adds about **2.94M t CPO** (+16.6% of PR output, +6.2% nationally). **Riau alone accounts for 1.53M t (52%)**, then Kalimantan Barat (0.48M) and Kalimantan Tengah (0.35M).

**Recommendation:** Partnership and productivity programs for smallholders (plasma, certified seed, agronomy support) give the most extra supply per program in Riau, Kalimantan Barat and Kalimantan Tengah. For a company with mills there, this is a direct way to secure more fresh fruit bunch (FFB) supply.

## 3. Regions have different business models
- Kalimantan: **81%** of production comes from PBS (company-led).
- Sumatera: only **40.5%** from PBS. Smallholders produce more (13.7M vs 10.7M t).

**Recommendation:** In Kalimantan the main levers are estate efficiency and yield. In Sumatera, FFB sourcing from smallholders and partnerships matter as much as the company's own estates.

## 4. Production is seasonal: plan for an October–November peak
- Average monthly index 2023–2025 (1.00 = average month): lowest in **February (0.85)**, peak in **October (1.13)** and November (1.10). Peak months are about **33% above** the low month.

**Recommendation:** Size mill capacity, harvesting labour and logistics for Aug–Dec. Schedule mill maintenance in Feb–Apr.

## 5. Replanting signals
- Damaged/old area (TTM) share 2025: PBN **8.1%**, PR 5.0%, PBS 3.3%. Among large provinces, **Jambi (10.8%)** and **Aceh (8.5%)** stand out.
- Smallholders have a much larger young (immature, TBM) share: **19.1%** vs 10.4% for PBS. That is future supply, because young palms typically start bearing fruit within a few years.

**Recommendation:** Jambi and Aceh are candidates for replanting programs. The large PR TBM share means smallholder supply should keep rising, which supports insight #2 (secure that supply through partnerships).

## 6. Data quality: reconcile before you report
- The BPS source itself has inconsistencies: a monthly typo (Maluku Utara Jan 2023 = "2" t), a 29,438 t mismatch in the Kalimantan Timur 2025 monthly total, a productivity figure that doesn't match production ÷ area, and a mislabelled table year.
- The dashboard handles these by summing categories instead of BPS totals and recalculating productivity. All cases are listed on the Data Validation page.

**Recommendation:** Run automated reconciliation (as in `sql/03_validation.sql`) every time new data is loaded, before the numbers reach a management dashboard.
