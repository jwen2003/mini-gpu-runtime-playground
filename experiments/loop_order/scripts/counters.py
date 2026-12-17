"""Normalize valid perf stat user counts by the requested call count."""
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[3]/'benchmarks'))
from run_blocked_experiment import write_csv

root = Path(sys.argv[1])
rows = {}
for line in (root/'raw'/'perf.txt').read_text().splitlines():
    if line.startswith('case '):
        _,m,n,k,name,calls,events = line.split()
        key = (m,n,k,name,calls)
        row = rows.setdefault(key,dict(m=m,n=n,k=k,order=name,calls=calls))
    elif ';;' in line and ':u;' in line:
        count,_,event,elapsed,pct,*rest = line.split(';')
        assert event in events.split(',')
        if count.isdigit() and int(elapsed)>0:
            row[event[:-2]] = int(count)/int(calls)
            row['min_running_pct'] = min(float(pct),row.get('min_running_pct',100))
if rows:
    keys = dict.fromkeys(k for r in rows.values() for k in r)
    write_csv(root/'summary'/'perf.csv',[keys|r for r in rows.values()])
