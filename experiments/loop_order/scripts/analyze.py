"""Recalculate all summaries from the original integer nanosecond counts."""
import csv
import itertools
import sys
from pathlib import Path
from statistics import median, quantiles

from sample import STAGES, ORDERS, SQUARE, FIXED, validate

sys.path.insert(0, str(Path(__file__).resolve().parents[3] / 'benchmarks'))
from run_dispatch_experiment import direction, write_csv


def describe(values, prefix):
    q = quantiles(values, n=10, method='inclusive')
    return {prefix + key: x for key, x in zip(('median','p10','p90'), (median(values),q[0],q[8]))}


def compare(a, b, samples):
    pairs = sorted(samples[a].keys() & samples[b].keys())
    ratios = {key: samples[a][key] / samples[b][key] for key in pairs}
    row = dict(base=a, candidate=b, pairs=len(pairs), **describe(ratios.values(),'ratio_'))
    labels = []
    for batch in (1,2):
        x = [v for (i,_),v in ratios.items() if i == batch]
        label = {'ikj':a, 'SSE':b, 'unclear':'unclear'}[direction(x)]
        labels.append(label)
        row.update({f'batch{batch}_median':median(x), f'batch{batch}_wins':sum(t>1 for t in x),
                    f'batch{batch}_pairs':len(x), f'batch{batch}_direction':label})
    row['consistent'] = (row['batch1_median']-1)*(row['batch2_median']-1) > 0
    row['stable'] = labels[0] if labels[0] == labels[1] else 'unclear'
    return row


def summarize(root, stage):
    with (root/'raw'/f'{stage}.csv').open() as f:
        rows = list(csv.DictReader(f))
    validate(stage,rows)
    totals, contrasts = [], []
    for shape, mode in STAGES[stage]:
        m,n,k = shape
        names = ORDERS if mode == 'all' else ['ikj','kij']
        samples = {x:{} for x in names + ['zero']}
        for r in rows:
            if tuple(int(r[d]) for d in 'mnk') == shape:
                samples[r['order']][int(r['batch']),int(r['round'])] = int(r['elapsed_ns'])/int(r['calls'])
        meta = dict(m=m,n=n,k=k,a_bytes=4*m*k,b_bytes=4*k*n,c_bytes=4*m*n)
        for name, times in samples.items():
            t = median(times.values())
            row = dict(**meta, order=name, samples=len(times), **describe(times.values(),'ns_'),
                       gflops=2*m*n*k/t if name != 'zero' else '')
            for i in (1,2):
                x = [v for (b,_),v in times.items() if b==i]
                row[f'batch{i}_samples'] = len(x)
                row[f'batch{i}_ns'] = median(x)
            for base in ('ijk','ikj'):
                row['vs_'+base] = median(samples[base].values())/t if base in samples and name != 'zero' else ''
            totals.append(row)
        for a,b in itertools.combinations(names,2):
            contrasts.append(dict(**meta, **compare(a,b,samples)))
    if stage in ('model','scan'):
        joined = []
        for pair in contrasts:
            row = pair.copy()
            for r in totals:
                if all(r[d] == pair[d] for d in 'mnk'):
                    for key in ('ns_median','ns_p10','ns_p90','gflops','batch1_ns','batch2_ns'):
                        row[r['order']+'_'+key] = r[key]
            row['median_ratio'] = row['ikj_ns_median']/row['kij_ns_median']
            joined.append(row)
        write_csv(root/'summary'/f'{stage}_comparison.csv',joined)
    for suffix,data in [('',totals),('_pairs',contrasts)]:
        write_csv(root/'summary'/f'{stage}{suffix}.csv',data)
        if stage == 'orders':
            for label,shapes in [('square',SQUARE),('fixed',FIXED)]:
                write_csv(root/'summary'/f'{label}{suffix}.csv',
                          [r for s in shapes for r in data if tuple(r[d] for d in 'mnk') == s])


def verify_numerics(root):
    probes = {
        'alternating_cancellation': (4096, 0, 0),
        'magnitude_mixed_cancellation': (4096, 1, 2048),
        'lane_sensitive_single_vector': (8, 2, 4),
        'lane_sensitive_repeated': (4096, 2, 2048),
        'small_terms_between_large': (8, 3, 6),
    }
    shapes = [(s,s,s) for s in (1,2,3,4,7,8,15,16,17,31,32,33,63,64,65,127,128,255,256,257)]
    shapes += [(1,256,4096),(4,256,4096),(4096,256,4),(3,17,29),(17,3,29),(17,29,3)]
    expected = {('random', *s, x) for s in shapes for x in ORDERS}
    expected.update((name,1,1,k,x) for name,(k,_,_) in probes.items() for x in ORDERS)
    for file in ('numerics','numerics_scalar'):
        pending = expected.copy()
        with (root/'raw'/f'{file}.csv').open() as f:
            for r in csv.DictReader(f):
                name = r['case']
                m,n,k = (int(r[d]) for d in 'mnk')
                pending.remove((name,m,n,k,r['order']))
                assert int(r['bitwise_matches']) == m*n
                if name == 'random':
                    assert int(r['failures']) == 0
                else:
                    assert (k,float(r['first']),float(r['reference'])) == probes[name]
                    assert int(r['failures']) == int(name != 'alternating_cancellation')
        assert not pending
        print(file, len(expected), 'validated')


if __name__ == '__main__':
    root = Path(sys.argv[1])
    if len(sys.argv) == 2:
        verify_numerics(root)
    for stage in sys.argv[2:] or STAGES:
        summarize(root,stage)
