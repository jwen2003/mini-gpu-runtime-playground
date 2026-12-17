"""Dependency-free SVG plots from the recalculated tables."""
import csv
import math
import sys
from pathlib import Path

from sample import ORDERS, SQUARE, FIXED, CASES, SCAN

root = Path(sys.argv[1])
colors = ['#1161ae','#be4b00','#007b64','#833db0','#ce304d','#746117']
ink = '#172b46'


def load(name):
    with (root/'summary'/f'{name}.csv').open() as f:
        return list(csv.DictReader(f))


def text(x,y,s,size=15,anchor='middle',color=ink):
    svg.append(f'<text x="{x}" y="{y}" fill="{color}" font-size="{size}" text-anchor="{anchor}">{s}</text>')


def line(x,y,u,v,color='#dfe5ef',width=1):
    svg.append(f'<path d="M{x},{y} L{u},{v}" stroke="{color}" stroke-width="{width}"/>')


def start(title, caption, ticks, labels, y):
    svg.clear()
    svg.append('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 940 510" font-family="sans-serif">')
    svg.append('<rect width="940" height="510" fill="white"/>')
    text(26,36,title,23,'start')
    text(26,64,caption,15,'start','#475c78')
    for t in ticks:
        line(72,y(t),900,y(t))
        text(61,y(t)+5,t,14,'end')
    for x,label in labels:
        text(x,479,label,15)


def save(name):
    (root/'plots'/f'{name}.svg').write_text('\n'.join(svg+['</svg>'])+'\n')


def path(xs,ys,color):
    for x,y,u,v in zip(xs,ys,xs[1:],ys[1:]):
        line(x,y,u,v,color,2.5)
    for x,y in zip(xs,ys):
        svg.append(f'<circle cx="{x}" cy="{y}" r="4" fill="{color}"/>')


def performance(stage,shapes,title,labels,names):
    data = {(int(r['m']),int(r['n']),int(r['k']),r['order']):float(r['gflops'])
            for r in load(stage) if r['order'] in names}
    xs = [115+736*i/(len(labels)-1) for i in range(len(labels))]
    minimum = math.floor(math.log2(min(data.values())))
    maximum = math.ceil(math.log2(max(data.values())))
    if stage == 'model':
        top = math.ceil(max(data.values())/5)*5
        def y(v):
            return 445-320*v/top
        ticks = range(0,top+1,5)
        scale = 'linear'
    else:
        def y(v):
            return 445-330*(math.log2(v)-minimum)/(maximum-minimum)
        ticks = [2**i for i in range(minimum,maximum+1)]
        scale = 'log'
    start(title, f'Median GFLOP/s  |  {scale} scale  |  equally spaced test cases',
          ticks,zip(xs,labels),y)
    for i,name in enumerate(names):
        c = colors[ORDERS.index(name)]
        x = 85+i*130
        line(x,89,x+26,89,c,3)
        text(x+34,94,name,16,'start',c)
        if stage == 'model':
            for x,s in zip(xs,shapes):
                v = data[*s,name]
                center = x + (i-0.5)*53
                line(center,y(v),center,445,c,42)
                text(center,y(v)-8,f'{v:.2f}',14,color=c)
        else:
            path(xs,[y(data[*s,name]) for s in shapes],c)
    save(stage)


svg = []
performance('square',SQUARE,'01    Square GEMM   /   side length',[s[0] for s in SQUARE],ORDERS)
performance('fixed',FIXED,'02    Fixed M = K = 256   /   varying N',[s[1] for s in FIXED],ORDERS)
performance('model',CASES,'03    Reuse model   /   predicted winner below each case',
            ['A   predict ikj','B   predict kij','C   predict ikj'],['ikj','kij'])

rows = load('scan_pairs')
xs = [85+66*math.log2(s[0]) for s in SCAN]
lo,mid,hi = [[float(r['ratio_'+q]) for r in rows] for q in ('p10','median','p90')]
low = math.floor(min(lo+[1])*5)/5
high = math.ceil(max(hi+[1])*5)/5


def y(v):
    return 440-327*(v-low)/(high-low)


start('04    Constant work   /   M (log scale), N = 256, K = 16384 / M',
      'Paired ikj time / kij time   |   median and P10 to P90   |   above 1 favors kij',
      [round(low+i*(high-low)/5,2) for i in range(6)],zip(xs,[s[0] for s in SCAN]),y)
line(72,y(1),900,y(1),ink,1.7)
for x,a,b in zip(xs,lo,hi):
    line(x,y(a),x,y(b),'#53aa99',4)
    for t in (a,b):
        line(x-6,y(t),x+6,y(t),'#53aa99',2)
path(xs,list(map(y,mid)),colors[2])
save('scan')
