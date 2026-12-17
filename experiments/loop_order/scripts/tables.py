"""Generate a compact, auditable Markdown appendix from summary CSVs."""
import csv
from pathlib import Path
import sys

from sample import CASES, FIXED, ORDERS, SCAN, SQUARE

root = Path(sys.argv[1])
lines = ['[English](tables.md) | [简体中文](tables_zh-CN.md)', '', '# 循环顺序统计附表', '',
         '时间均为每次调用的微秒数，含必要的输出初始化。吞吐率单位为 GFLOP/s。区间为 P10–P90。', '']


def rows(stage):
    with (root/'summary'/f'{stage}.csv').open() as f:
        return list(csv.DictReader(f))


def data(stage):
    return {(int(r['m']),int(r['n']),int(r['k']),r['order']):r for r in rows(stage)}


def table(header, body):
    lines.extend(['| '+' | '.join(header)+' |','|'+'---:|'*len(header)])
    lines.extend('| '+' | '.join(map(str,line))+' |' for line in body)
    lines.append('')


def shape(s):
    return '×'.join(map(str,s))


for stage, shapes, label in [('square',SQUARE,'方阵'), ('fixed',FIXED,'固定 M、K 时的')]:
    lines.extend(['## '+label+'吞吐率',''])
    values = data(stage)
    table(['M×N×K',*ORDERS],[[shape(s),*[f"{float(values[*s,x]['gflops']):.3f}" for x in ORDERS]]
                               for s in shapes])
    pairs = {(int(r['m']),int(r['n']),int(r['k']),r['base'],r['candidate']):r
             for r in rows(stage+'_pairs')}
    lines.extend(['同一内层下的配对中位时间比和稳定胜方。问号表示未通过两批稳定性判据。',''])
    body = []
    for s in shapes:
        line = [shape(s)]
        for a,b in zip(ORDERS[::2],ORDERS[1::2]):
            r = pairs[*s,a,b]
            winner = r['stable'] if r['stable'] != 'unclear' else '?'
            line.append(f"{float(r['ratio_median']):.3f} {winner}")
        body.append(line)
    table(['M×N×K','ijk/jik','ikj/kij','jki/kji'],body)


for stage, label in [('model','模型验证'),('scan','固定运算量')]:
    lines.extend(['## '+label,'','延迟中位数 [区间]，随后为吞吐率。清零为独立调用中位数。',''])
    latency, ratios = [], []
    for r in rows(stage+'_comparison'):
        name = shape([r[d] for d in 'mnk'])
        def interval(prefix,scale=1):
            a,b,c = [float(r[prefix+k])/scale for k in ('median','p10','p90')]
            return f'{a:.3f} [{b:.3f}, {c:.3f}]'
        latency.append([name,' / '.join(r[x+'_bytes'] for x in 'abc'),
                        *[interval(x+'_ns_',1000)+f" / {float(r[x+'_gflops']):.2f}" for x in ('ikj','kij')],
                        f"{float(r['zero_ns_median'])/1000:.3f}"])
        ratios.append([name,f"{float(r['median_ratio']):.3f}",interval('ratio_'),
                       *[f"{float(r[f'batch{i}_median']):.3f} ({r[f'batch{i}_wins']}/{r[f'batch{i}_pairs']})" for i in (1,2)],
                       '是' if r['consistent']=='True' else '否',
                       r['stable'] if r['stable']!='unclear' else '未定'])
    table(['M×N×K','A / B / C 字节','ikj','kij','清零'],latency)
    lines.extend(['时间比为 ikj / kij。括号内是 kij 胜场。',''])
    table(['M×N×K','中位时间之比','配对中位比 [区间]','批一','批二','同向','稳定胜方'],ratios)

lines.extend(['## 自动向量化对照','','各格为主构建 / 禁用自动向量化构建的吞吐率。横线表示未测。',''])
scalar = data('scalar')
normal = data('square') | data('vector')
body = []
for s in [FIXED[1],*CASES[1:],CASES[0]]:
    body.append([shape(s),*[f"{float(normal[*s,x]['gflops']):.3f} / {float(scalar[*s,x]['gflops']):.3f}"
                              if (*s,x) in scalar else '—' for x in ORDERS]])
table(['M×N×K',*ORDERS],body)

# Both editions render the same numeric cells. Fail if a new label lacks a translation.
translations = {
    '循环顺序统计附表': 'GEMM loop order results',
    '时间均为每次调用的微秒数，含必要的输出初始化。吞吐率单位为 GFLOP/s。区间为 P10–P90。':
        'Times are in microseconds per call, including required output initialization. Throughput is in GFLOP/s. Intervals span P10–P90.',
    '方阵吞吐率': 'Square GEMM throughput',
    '固定 M、K 时的吞吐率': 'Throughput at fixed M and K',
    '同一内层下的配对中位时间比和稳定胜方。问号表示未通过两批稳定性判据。':
        'Median paired time ratios for each inner loop. A question mark means neither order met the stability criterion in both batches.',
    '模型验证': 'Reuse model validation',
    '固定运算量': 'Fixed-FLOP sweep',
    '延迟中位数 [区间]，随后为吞吐率。清零为独立调用中位数。':
        'Median latency [interval] followed by throughput. Zeroing is the median of a separate measurement.',
    '时间比为 ikj / kij。括号内是 kij 胜场。':
        'Ratios use ikj time divided by kij time. Parentheses give kij wins over paired rounds.',
    '字节': 'bytes', '清零': 'Zeroing', '中位时间之比': 'Ratio of medians',
    '配对中位比 [区间]': 'Paired median [interval]', '批一': 'Batch 1', '批二': 'Batch 2',
    '同向': 'Same direction', '稳定胜方': 'Stable winner',
    '未定': 'Unclear', '是': 'Yes', '否': 'No',
    '自动向量化对照': 'Auto-vectorization control',
    '各格为主构建 / 禁用自动向量化构建的吞吐率。横线表示未测。':
        'Each cell gives throughput with default optimization / auto-vectorization disabled. A dash marks an unmeasured case.',
}
zh = '\n'.join(lines)
en = zh
for original, translated in translations.items():
    en = en.replace(original, translated)
if any('一' <= ch <= '鿿' for ch in en.split('\n', 1)[1]):
    raise ValueError('Untranslated table label')
for name, content in [('tables.md', en), ('tables_zh-CN.md', zh)]:
    (root/'summary'/name).write_text(content, encoding='utf-8')
