"""Inspect the actual Release objects and compare GCC optimization controls."""
import json
from pathlib import Path
import shlex
import subprocess
import sys
import tempfile


def run(*args):
    return subprocess.check_output(args, text=True)


build, out = map(Path, sys.argv[1:])
out = out/'assembly'
entries = json.loads((build/'compile_commands.json').read_text())
for entry in entries:
    source = Path(entry['file'])
    if source.name not in ('ijk.cpp','ikj.cpp','loop_orders.cpp'):
        continue
    name = source.stem
    cmd = shlex.split(entry['command'])
    flags = cmd[:cmd.index('-o')]
    obj = build/cmd[cmd.index('-o')+1]
    raw = run('objdump','-drC','-Mintel','--no-show-raw-insn',obj)
    (out/f'{name}.asm').write_text(raw[raw.index('Disassembly'):].rstrip()+'\n')
    with tempfile.TemporaryDirectory() as d:
        temp = Path(d)
        report = temp/'vec'
        dump = temp/'interchange'
        path = source.relative_to(Path.cwd())
        run(*flags,'-c',path,'-o',temp/'probe.o',f'-fopt-info-vec-all={report}',
            f'-fdump-tree-linterchange-details={dump}')
        lines = [s for s in report.read_text().splitlines() if s.startswith(str(path)+':')
                 and ('optimized:' in s or 'missed:' in s or 'vectorized ' in s)]
        (out/f'{name}.vec.txt').write_text('\n'.join(lines)+'\n')
        notes = [s for s in dump.read_text().splitlines()
                 if s.startswith(';; Function') or 'interchang' in s.lower()]
        run(*flags,'-c',path,'-o',temp/'control.o','-fno-loop-interchange')
        for file, tag in [(obj,'original'),(temp/'probe.o','probe'),(temp/'control.o','control')]:
            run('objcopy','-O','binary','-j','.text',file,temp/tag)
        original = (temp/'original').read_bytes()
        assert original and original == (temp/'probe').read_bytes()
        notes.append(f'.text identical with -fno-loop-interchange: {original == (temp/"control").read_bytes()}')
        (out/f'{name}.interchange.txt').write_text('\n'.join(notes)+'\n')
