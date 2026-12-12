"""Assembly experiments only. Compile unchanged sources with the R292 CLI."""
import argparse
import json
import os
from pathlib import Path
import subprocess
import sys

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / 'scripts'))
from run_call_calibration import command_tool, sha


def transform(text, reorder):
    # renderMode has a shared save, LDX and five store pairs. The first
    # divergent instruction either stores X or redefines A. The STX arm
    # reloads A before its next use. Keep this an exact probe.
    lines = text.splitlines()
    start = lines.index('renderMode:') + 1
    first = start + 5
    other = lines.index(lines[start+3].split()[-1]+':') + 1
    prefix = lines[first:first+17]
    assert prefix == lines[other:other+17] and prefix[-1] == '    stx $d87e'
    assert lines[first+17:first+20] == ['    stx $047f', '    stx $d87f', '    lda #9']
    assert lines[other+17] == '    lda #50'
    code = '\n'.join(lines[:start]+prefix+lines[start:first]+lines[first+17:other]+lines[other+17:])+'\n'
    code = code.replace('    .fill 34,0\n','')
    if reorder:
        markers = ['; zeropage_section_begin owner=function:'+fn+' kind=code'
                   for fn in ('renderOutcome','renderMessage','render')]
        a,b,c = [code.index(s) for s in markers]
        assert a < b < c
        code = code[:a] + code[b:c] + '    .fill 5,0\n' + code[a:b] + code[c:]
    return code


def main():
    if not __debug__:
        raise RuntimeError('requires Python assertions')
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('output', type=Path)
    parser.add_argument('--compiler', type=Path, default=ROOT/'zig-out/bin/zp64c')
    args = parser.parse_args()
    out = args.output.resolve()
    out.mkdir(parents=True,exist_ok=True)
    checker = out/'check'
    lib = ROOT/'third_party/peddle'
    subprocess.run([os.environ.get('CXX','c++'),'-O2','-std=c++20','-I',lib,'-I',lib/'Peddle',
                    HERE/'round287-tail-keys.cpp',*sorted((lib/'Peddle').glob('*.cpp')),
                    '-o',checker],check=True)
    tass = command_tool('ZEROPAGE_64TASS','64tass','64tass')
    proof = json.loads((HERE/'round292-rotate-publication.json').read_text())
    rows = []
    for item, game in zip(proof['native']['bindings'], ('ab3','acc'),strict=True):
        name = item['name']
        old = out/(name+'.prg')
        subprocess.run([args.compiler.resolve(),'compile',ROOT/item['source'],'-o',old],
                       env=dict(os.environ,ZEROPAGE_64TASS=str(tass)),capture_output=True,check=True)
        assert sha(old) == item['prg_sha256'][1]
        for reorder in ([False,True] if name=='idiomatic' else [False]):
            probe = out/(name+('-ordered' if reorder else '-lifted')+'.prg')
            src = probe.with_suffix('.asm')
            src.write_text(transform(Path(str(old)+'.asm').read_text(),reorder))
            subprocess.run([tass,'--m65xx','--cbm-prg','-q','-o',probe,src],check=True)
            result = subprocess.check_output([checker,old,probe,game],text=True)
            cases,before,after,slower,peak,calls,events = map(int,result.split())
            assert cases == 272 and peak == 16 and calls == 32904
            rows.append(dict(name=name,reorder=reorder,prg_bytes=[old.stat().st_size,probe.stat().st_size],
                             cycles=[before,after],slower=slower,cases=cases,peak=peak,calls=calls,
                             events=events,prg_sha256=[sha(old),sha(probe)]))
    print(json.dumps(rows,indent=2))


if __name__ == '__main__':
    main()
