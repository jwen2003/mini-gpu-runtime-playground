"""Run one stage in independent, CPU-pinned child processes."""
import csv
from pathlib import Path
import subprocess
import sys

ORDERS = 'ijk jik ikj kij jki kji'.split()
SQUARE = [(s,s,s) for s in (16,32,64,128,255,256,257,512,1024)]
FIXED = [(256,n,256) for n in (255,256,257)]
CASES = [(1024,)*3, (4,256,4096), (4096,256,4)]
SCAN = [(m,256,16384//m) for m in (1,4,16,32,64,128,256,1024,4096)]
STAGES = {
    'orders': [(s,'all') for s in SQUARE + FIXED[::2]],
    'model': [(s,'pair') for s in CASES],
    'scan': [(s,'pair') for s in SCAN],
    'scalar': [(s,'all') for s in [FIXED[1], *CASES[1:]]] + [(CASES[0],'pair')],
    'vector': [(s,'all') for s in CASES[1:]],
}

def validate(stage, rows):
    groups = {}
    for r in rows:
        shape = tuple(int(r[x]) for x in 'mnk')
        group = groups.setdefault((shape,int(r['batch'])), {})
        key = int(r['round']), r['order']
        assert key not in group and int(r['elapsed_ns']) > 0
        group[key] = r
    assert len(groups) == 2 * len(STAGES[stage])
    for shape, mode in STAGES[stage]:
        for batch in (1,2):
            group = groups[shape,batch]
            names = (ORDERS if mode == 'all' else ['ikj','kij']) + ['zero']
            expected = set()
            for name in names:
                first = group[1,name]
                pilot = int(first['pilot_ns'])
                assert pilot > 0 and int(first['calls']) == max(1,min(65536,500000//pilot))
                count = 16 if name in ('ikj','kij') else 4 if pilot > 1e9 else 8 if pilot > 1e8 else 16
                for i in range(1,count+1):
                    r = group[i,name]
                    assert all(r[k] == first[k] for k in ('pilot_ns','calls'))
                    expected.add((i,name))
            assert set(group) == expected
            for i in range(1,17,2):
                def order(j):
                    return sorted((int(r['position']),name) for (t,name),r in group.items() if t==j)
                a,b = order(i),order(i+1)
                assert [p for p,_ in a] == list(range(1,len(a)+1))
                assert [x for _,x in a] == [x for _,x in b[::-1]]
    print(stage, len(rows), 'validated', flush=True)

if __name__ == '__main__':
    exe, output, stage = sys.argv[1:]
    path = Path(output)/'raw'/f'{stage}.csv'
    with path.open('x') as out:
        for batch in (1,2):
            for shape, mode in STAGES[stage]:
                print(stage, batch, shape, flush=True)
                data = subprocess.check_output(['taskset','-c','4',exe,*map(str,shape),mode,str(batch)],text=True)
                out.write(data if not out.tell() else data.split('\n',1)[1])
                out.flush()
    with path.open() as f:
        validate(stage,list(csv.DictReader(f)))
