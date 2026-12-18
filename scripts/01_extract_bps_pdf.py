"""Extract palm-oil tables (chapter 1) from BPS 'Statistik Tanaman Perkebunan Tahunan Indonesia'
2024 & 2025 editions into raw long-format CSVs. Values are kept exactly as published."""
import pdfplumber, glob, re, csv, sys, os
sys.path.insert(0, os.path.dirname(__file__)); import parse_pdf as P
SRC = sys.argv[1]; OUT = sys.argv[2]
PAGES = {'2024': range(49, 77), '2025': range(54, 87)}
STAT = {'Negara': 'PBN', 'Swasta': 'PBS', 'Rakyat': 'PR'}
nat, ps, tm, mon, log = [], [], [], [], []
for ed, pages in PAGES.items():
    f = glob.glob(os.path.join(SRC, f'BPS*{ed}*.pdf'))[0]
    with pdfplumber.open(f) as pdf:
        for i in pages:
            txt = P.text(pdf, i); head = ' '.join(txt.split('\n')[:6])
            if head.startswith('Lanjutan'):
                tno = cur_t; year, status, form = cur_meta
            else:
                tno = 'T' + re.search(r'\b1\.\d+\b', head).group(0)
                yrs = re.findall(r'(20\d\d)', head); year = int(yrs[0])  # Indonesian title year
                if len(set(yrs)) > 1: print(f'NOTE ed{ed} p{i+1} {tno}: title years differ {yrs} -> using {yrs[0]}')
                status = next((v for k, v in STAT.items() if re.search(k + r'\b', head)), 'ALL')
                form = 'TBS' if 'Tandan Buah Segar' in txt or 'Fresh Fruit Bunch' in txt else 'CPO'
                cur_t, cur_meta = tno, (year, status, form)
            kind = 'year' if 'Menurut Status Pengusahaan (' in head else 'prov'
            rows = P.rows(pdf, i, kind)
            log.append([ed, i + 1, tno, year, status, form, kind, len(rows)])
            for no, name, v in rows:
                if kind == 'year':
                    metric = 'area_ha' if 'Luas' in head else 'production_ton'
                    for st, val in zip(['PBN', 'PBS', 'PR', 'ALL'], v):
                        nat.append([ed, tno, no, st, metric, form, val])
                elif len(v) == 8:
                    for k, st in enumerate(['PBN', 'PBS', 'PR', 'ALL']):
                        ps.append([ed, tno, year, form, no, name, st, v[2*k], v[2*k+1]])
                elif len(v) == 6 and 'Produktivitas' in head:
                    tm.append([ed, tno, year, form, status, no, name] + v)
                else:  # monthly: page 1 = Jan-Jun (6 cols), page 2 = Jul-Dec + total (7 cols)
                    first = len(v) == 6
                    for k, val in enumerate(v[:6]):
                        mon.append([ed, tno, year, form, status, no, name, (k + 1) if first else (k + 7), val])
                    if not first: mon.append([ed, tno, year, form, status, no, name, 0, v[6]])
def w(name, hdr, data):
    with open(os.path.join(OUT, name), 'w', newline='', encoding='utf-8') as fh:
        c = csv.writer(fh); c.writerow(hdr); c.writerows(data)
w('raw_national_by_status.csv', ['edition','table_no','year','status','metric','prod_form','value'], nat)
w('raw_province_by_status.csv', ['edition','table_no','year','prod_form','prov_no','province','status','area_ha','production_ton'], ps)
w('raw_province_area_detail.csv', ['edition','table_no','year','prod_form','status','prov_no','province','tbm_ha','tm_ha','ttm_ha','total_area_ha','production_ton','productivity_kg_ha'], tm)
w('raw_monthly_production.csv', ['edition','table_no','year','prod_form','status','prov_no','province','month','production_ton'], mon)
w('extraction_log.csv', ['edition','pdf_page','table_no','year','status','prod_form','kind','rows_parsed'], log)
print('warnings:', P.WARN)
