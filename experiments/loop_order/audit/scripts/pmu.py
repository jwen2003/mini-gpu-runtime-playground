"""Reparse perf records independently. Preserve window identities and denominators."""
import csv
import re
import sys
from collections import defaultdict
from pathlib import Path
from statistics import median

out, raw = map(Path, sys.argv[1:])
archive = Path(__file__).resolve().parents[2]
miss = 'L1-dcache-load-misses'
load = 'L1-dcache-loads'
parts = ['l2_request_g1.'+x for x in ['rd_blk_l','rd_blk_x','change_to_x']]
core = ['cycles','instructions',load,miss]
events = core+['cache-references','cache-misses','dTLB-loads','dTLB-load-misses']


def save(name,rows):
    with (out/name).open('w',newline='') as f:
        w = csv.DictWriter(f,rows[0].keys(),lineterminator='\n')
        w.writeheader()
        w.writerows(rows)


def windows(path,verbose=False):
    blocks = re.split('^case ',path.read_text(),flags=re.M)
    for idx,block in enumerate(blocks[1:],1):
        header,*lines = block.splitlines()
        assert [s for s in lines if s.startswith('Events ')] == [
            'Events disabled','Events enabled','Events disabled']
        counts = {}
        times = {}
        for line in lines:
            if ';;' not in line:
                continue
            val,unit,event,ns,pct,*_ = line.split(';')
            assert not unit and val.isdecimal() and int(ns)>0 and float(pct)==100
            if verbose:
                assert f'{event}: -1: {val} {ns} {ns}' in lines
            tag = event.removesuffix(':u')
            assert tag not in counts
            counts[tag] = int(val)
            times[tag] = int(ns)
        if verbose:
            assert len(set(times.values()))==1
        assert len(counts)==(2 if path.parent==archive/'raw' else 4)
        if path.name=='perf.txt':
            assert set(header.split()[-1].replace(':u','').strip('{}').split(','))==counts.keys()
        yield idx,header.split(),counts,times


assert '<not counted>' in (archive/'raw/perf_initial.txt').read_text()
original = defaultdict(dict)
refs = {}
for i,(m,n,k,x,c,_),values,times in windows(archive/'raw/perf.txt'):
    key = (m,n,k,x,c)
    for tag,val in values.items():
        assert tag not in original[key]
        original[key][tag] = (i,val,times[tag])
assert i==97 and len(original)==25
normalized = []
with (archive/'summary/perf.csv').open() as f:
    for r in csv.DictReader(f):
        key = tuple(r[t] for t in ('m','n','k','order','calls'))
        m,n,k,x,c = key
        rows = original.pop(key)
        assert set(rows)==set(events if c!='1' else events[:2])
        iters = int(m)*int(n)*int(k)
        ipc = rows['instructions'][1]/rows['cycles'][1]
        for tag,(window,total,ns) in rows.items():
            value = total/int(c)
            assert value==float(r[tag])
            normalized.append(dict(window=window,m=m,n=n,k=k,order=x,calls=c,event=tag,total=total,
                                   running_ns=ns,running_pct=100,per_call=value,per_mac=value/iters,
                                   per_kinst=total*1000/rows['instructions'][1],ipc=ipc,
                                   instructions_window=rows['instructions'][0]))
            refs[key,tag] = value
assert not original
save('pmu_normalization.csv',normalized)

records,split,controls = [],[],[]
counts = {}
for i,(b,m,n,k,flag,x,c,_),v,t in windows(raw/'perf.txt',True):
    assert flag=='--counter'
    base = dict(window=i,batch=b,m=m,n=n,k=k,order=x,calls=c,enabled_ns=t[next(iter(t))],running_pct=100)
    for tag,total in v.items():
        value = total/int(c)
        records.append(dict(**base,event=tag,total=total,per_call=value,per_mac=value/(int(m)*int(n)*int(k))))
    if 'cycles' in v:
        counts[b,m,n,k,x,c] = v[miss]/int(c)
    if parts[0] in v:
        split.append(dict(**base,combined=v[miss]/int(c),read=v[parts[0]]/int(c),
                          store=v[parts[1]]/int(c),state_change=v[parts[2]]/int(c),
                          residual_total=v[miss]-sum(v[p] for p in parts)))
assert i==201 and len(split)==54 and len(counts)==93
save('pmu_retest.csv',records)
save('components.csv',split)
for i,(b,n,stride,mode),v,t in windows(raw/'access.txt'):
    controls.append(dict(batch=b,working_elements=n,stride_bytes=int(stride)*4,mode=mode,
                         reads=2**24,writes=2**24 if mode=='rw' else 0,**v))
assert i==18
save('controls.csv',controls)
for a in controls[:6]:
    group = [r for r in controls if list(r.values())[1:4]==list(a.values())[1:4]]
    print(list(a.values())[1:4],[median(r[e] for r in group) for e in core])
print('max residual',max(abs(r['residual_total']) for r in split))
for x in 'ijk jik ikj kij jki kji'.split():
    print(x,'millions per call')
    for n in ['255','256','257']:
        values = [counts[b,'256',n,'256',x,'8']/1e6 for b in '123']
        print(n,*(round(v,4) for v in values))
    if x in ['jki','kji','ikj']:
        group = [r for r in split if r['order']==x and r['n']=='256']
        print('components',*[round(median(r[k] for r in group),2) for k in ['combined','read','store','state_change']])
        print('1/2/4/8',*[round(median(counts[b,'256','256','256',x,c] for b in '123')/1e6,4) for c in ['1','2','4','8']])
for m,k,a,b in [('4','4096','ikj','kij'),('4096','4','kij','ikj')]:
    print('reduction',m,100*(1-refs[(m,'256',k,b,'32'),miss]/refs[(m,'256',k,a,'32'),miss]),
          *[round(100*(1-counts[j,m,'256',k,b,'32']/counts[j,m,'256',k,a,'32']),3) for j in '123'])
