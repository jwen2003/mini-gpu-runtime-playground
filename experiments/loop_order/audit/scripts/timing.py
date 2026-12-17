"""Independent audit. No imports from the experiment's statistical code."""
import csv
import itertools
import math
import sys
from collections import defaultdict
from pathlib import Path

root = Path(__file__).resolve().parents[2]
out = Path(sys.argv[1])
raw = Path(sys.argv[2])
orders = 'ijk jik ikj kij jki kji'.split()
pair = ['ikj', 'kij']
cube = (1024,)*3
rect = [(4,256,4096),(4096,256,4)]
cases = [cube,*rect]
spec = {
    'orders': [(n,n,n) for n in [16,32,64,128,255,256,257,512,1024]]+[(256,255,256),(256,257,256)],
    'model': cases, 'vector': rect, 'scalar': [(256,)*3,*cases],
    'scan': [(m,256,16384//m) for m in (1,4,16,32,64,128,256,1024,4096)],
    'retest': cases,
}


def save(name, rows):
    with (out/name).open('w',newline='') as f:
        w = csv.DictWriter(f, rows[0].keys(), lineterminator='\n')
        w.writeheader()
        w.writerows(rows)


def q(xs, p=50):
    xs = sorted(xs)
    i, rem = divmod((len(xs)-1)*p,100)
    return xs[i] if not rem else xs[i]+(xs[i+1]-xs[i])*rem/100


def check(value, expected):
    assert math.isclose(float(value),expected,rel_tol=1e-12), (value,expected)


def dims(r):
    return tuple(int(r[d]) for d in 'mnk')


stats, cross, provenance = [], [], []
index = {}
count = 0
for stage,shapes in spec.items():
    test = stage == 'retest'
    with (raw/'timing.csv' if test else root/'raw'/f'{stage}.csv').open() as f:
        rows = [r for r in csv.DictReader(f) if r['m'] != 'm']
    if not test:
        count += len(rows)
    assert set(map(dims,rows)) == set(shapes)
    samples = defaultdict(dict)
    positions = defaultdict(dict)
    plans = {}
    for r in rows:
        shape = dims(r)
        x = r['order']
        b,t,pos,pilot,calls,ns = [int(r[k]) for k in ('batch','round','position','pilot_ns','calls','elapsed_ns')]
        assert b in (1,2) and 1<=t<=16 and min(ns,calls,pilot,pos)>0
        assert calls == min(65536,max(1,500000//pilot))
        assert plans.setdefault((shape,x,b),(pilot,calls)) == (pilot,calls)
        s = samples[shape,x]
        p = positions[shape,b,t]
        assert (b,t) not in s and pos not in p
        p[pos] = x
        s[b,t] = ns/calls
        if x in pair and shape in cases:
            provenance.append(dict(stage=stage,**r,ns_per_call=ns/calls))
    for shape in shapes:
        m,n,k = shape
        names = orders if stage in ('orders','vector') or (stage=='scalar' and shape!=cube) else pair
        names = names + ([] if test else ['zero'])
        assert {x for a,x in samples if a==shape} == set(names)
        for b in [1,2]:
            for t in range(1,17):
                p = positions[shape,b,t]
                assert sorted(p)==list(range(1,len(p)+1))
                if t%2==0:
                    prev = positions[shape,b,t-1]
                    assert all(prev[len(p)+1-i]==v for i,v in p.items()) and len(prev)==len(p)
            for x in names:
                pilot = plans[shape,x,b][0]
                size = 16 if x in pair else 4 if pilot>10**9 else 8 if pilot>10**8 else 16
                assert {t for j,t in samples[shape,x] if j==b} == set(range(1,size+1))
        for batch in [1,2,0]:
            data = {x:{key:v for key,v in samples[shape,x].items() if not batch or key[0]==batch}
                    for x in names}
            ratios = [v/data['kij'][i] for i,v in data['ikj'].items()]
            for x,d in data.items():
                times = list(d.values())
                med = q(times)
                ops = 2*m*n*k if x!='zero' else 0
                item = dict(stage=stage,build='no_vec' if stage=='scalar' else 'strict',
                            m=m,n=n,k=k,order=x,batch=batch or 'pooled',samples=len(times),
                            median_ns=med,p10_ns=q(times,10),p90_ns=q(times,90),
                            mean_ns=sum(times)/len(times),min_ns=min(times),max_ns=max(times),
                            gflops=ops/med if ops else '',median_gflops=q(ops/v for v in times) if ops else '',
                            paired=q(ratios),paired_p10=q(ratios,10),paired_p90=q(ratios,90),
                            ratio_of_medians=q(data['ikj'].values())/q(data['kij'].values()),
                            kij_wins=sum(v>1 for v in ratios))
                stats.append(item)
                index[stage,shape,x,batch] = item
    if test:
        continue
    for table in [stage]+(['fixed','square'] if stage=='orders' else []):
        valid = [s for s in shapes if table not in ('fixed','square') or
                 (s[0]==s[2]==256 if table=='fixed' else len(set(s))==1)]
        expected = {(s,x) for s,x in samples if s in valid}
        with (root/'summary'/f'{table}.csv').open() as f:
            for r in csv.DictReader(f):
                s,x = dims(r),r['order']
                expected.remove((s,x))
                a = index[stage,s,x,0]
                for key,metric in [('samples','samples'),('ns_median','median_ns'),('ns_p10','p10_ns'),
                                   ('ns_p90','p90_ns'),('gflops','gflops')]:
                    if a[metric]!='':
                        check(r[key],a[metric])
                for b in (1,2):
                    check(r[f'batch{b}_ns'],index[stage,s,x,b]['median_ns'])
                for base in ('ijk','ikj'):
                    if x!='zero' and (s,base) in samples:
                        check(r['vs_'+base],index[stage,s,base,0]['median_ns']/a['median_ns'])
        assert not expected
        with (root/'summary'/f'{table}_pairs.csv').open() as f:
            for r in csv.DictReader(f):
                s = dims(r)
                assert s in valid
                a,b = samples[s,r['base']],samples[s,r['candidate']]
                ratios = {i:a[i]/b[i] for i in a if i in b}
                check(r['pairs'],len(ratios))
                for key,p in [('median',50),('p10',10),('p90',90)]:
                    check(r['ratio_'+key],q(ratios.values(),p))
                for j in [1,2]:
                    z = [v for (batch,t),v in ratios.items() if batch==j]
                    check(r[f'batch{j}_median'],q(z))
                    check(r[f'batch{j}_wins'],sum(v>1 for v in z))
assert count==4656
for shape,x in sorted({(s,x) for _,s,x,_ in index}):
    stages = [a for a in spec if (a,shape,x,0) in index and a!='scalar']
    pairs = list(itertools.combinations(stages,2))
    if shape==(256,)*3:
        pairs.append(('square','fixed'))
    for a,b in pairs:
        same = a=='square'
        def metrics(label):
            key = 'orders' if same else label
            r = index[key,shape,x,0]
            return [r[f] for f in ('median_ns','p10_ns','p90_ns','paired')]+[
                index[key,shape,x,i]['median_ns'] for i in (1,2)]
        left,right = metrics(a),metrics(b)
        row = dict(m=shape[0],n=shape[1],k=shape[2],order=x,first=a,second=b,same_samples=same,
                   change_pct=(right[0]/left[0]-1)*100,paired_ikj_kij_flip=(left[3]-1)*(right[3]-1)<0)
        for prefix,values in [('first',left),('second',right)]:
            for key,value in zip(['median_ns','p10_ns','p90_ns','paired','b1_ns','b2_ns'],values):
                row[prefix+'_'+key] = value
        cross.append(row)
save('timing_consistency.csv',stats)
save('overlap.csv',cross)
save('trace.csv',provenance)
print(count,'archived samples verified;',len(cross),'cross-stage comparisons')
