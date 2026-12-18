import pdfplumber, re, sys
TOK=r'(?:~0|[\d.,]+|–|-|…|\.\.\.)'
ROW=re.compile(r'^\s*(\d{1,2})\s+([A-Za-z][A-Za-z .\'-]*?[A-Za-z])\d?\s+((?:'+TOK+r'\s*)+)$')
TOT=re.compile(r'^\s*(INDONESIA)\s+((?:'+TOK+r'\s*)+)$')
YR=re.compile(r'^\s*((?:19|20)\d\d)\*?\s+((?:'+TOK+r'\s*)+)$')
GOOD=re.compile(r'^\d{1,3}(\.\d{3})*(,\d+)?$')
WARN=[]
def keep(o):
    if o.get('object_type')!='char': return True
    c=o.get('non_stroking_color')
    if isinstance(c,(list,tuple)) and len(c)==3 and all(v==0 for v in c): return False  # RGB-black watermark
    return o.get('size',0)<15
def tonum(s,ctx):
    if s in ('–','-','…','...'): return None
    if s=='~0': WARN.append((ctx,s)); return 0.0
    t=s.strip('.')
    if not GOOD.match(t):
        WARN.append((ctx,s)); t2=t.replace('.','')
        return float(t2.replace(',','.'))
    return float(t.replace('.','').replace(',','.'))
def text(pdf,i):
    return pdf.pages[i].filter(keep).extract_text() or ''
def rows(pdf,i,kind='prov'):
    out=[]
    for line in text(pdf,i).split('\n'):
        if kind=='year':
            m=YR.match(line)
            if m: out.append((int(m.group(1)),'',[tonum(x,(i,line)) for x in m.group(2).split()]))
            continue
        m=ROW.match(line)
        if m:
            out.append((int(m.group(1)),m.group(2).strip(),[tonum(x,(i,line)) for x in m.group(3).split()])); continue
        m=TOT.match(line)
        if m: out.append((0,'INDONESIA',[tonum(x,(i,line)) for x in m.group(2).split()]))
    return out
