"""Price removal of the uncalled glyph routine after R305 on Peddle."""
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
from call_calibration_measure import labels


def shifts(name, image, symbols):
    # Check the cost of all remaining branches, including decimal paths.
    # The two application data arrays below move with the code.
    layout = (HERE / f'round305-{name}.layout').read_text().splitlines()
    base = symbols['glyphFilled_cell']
    branches = []
    data = bytes(0x7ff) + image.read_bytes()
    for row in layout[1:1+int(layout[0])]:
        start, owner, widths = row.split()
        pc = int(start)
        if pc < base:
            continue
        for w in map(int, widths):
            if data[pc] & 0x1f == 0x10:
                assert w == 2
                dest = pc+2+int.from_bytes(data[pc+1:pc+2],signed=True)
                assert dest >= base
                branches.append((pc+2, dest))
            pc += w
    assert len(branches)>20
    def crosses(a,b):
        return a>>8 != b>>8
    # A single global shift may cost a page crossing. Group each
    # routine with all its private data and try ordering whole groups.
    from itertools import permutations
    names=sorted(('glyphColor','drawCell','drawBoard','renderMode','renderOutcome',
                  'renderMessage','render','handleKey'),key=symbols.get)
    runs={}
    for i,fn in enumerate(names):
        begin=symbols[fn]
        end=symbols[names[i+1]] if i+1<len(names) else len(data)
        edges=[(a,b) for a,b in branches if begin<=a-2<end]
        assert all(begin<=b<end for a,b in edges)
        arrays=[symbols[k] for k in ('render_board','drawBoard_board_cells')
                if name=='original' and begin<=symbols[k]<end]
        allowed=[]
        for pos in range(256):
            delta=begin-pos
            if any(crosses(a-delta,b-delta) and not crosses(a,b) for a,b in edges):
                continue
            if any((addr-delta)%256>247 for addr in arrays):
                continue
            allowed.append(pos)
        assert allowed
        runs[fn]=(end-begin, [min((v-pos)%256 for v in allowed) for pos in range(256)])
    def schedule(order):
        at=base+3-201
        result=[]
        for fn in order:
            size,pads=runs[fn]
            pad=pads[at%256]
            result.append((fn,pad))
            at+=size+pad
        return result
    def cost(run):
        return sum(pad for fn,pad in run)
    first=schedule(names)
    best=min((schedule(order) for order in permutations(names)),key=cost)
    return names,first,best


def main():
    if not __debug__:
        raise RuntimeError('requires Python assertions')
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('output',type=Path)
    parser.add_argument('--compiler',type=Path,default=ROOT/'zig-out/bin/zp64c')
    args = parser.parse_args()
    out = args.output.resolve()
    out.mkdir(parents=True,exist_ok=True)
    tass = command_tool('ZEROPAGE_64TASS','64tass','64tass')
    peddle = ROOT/'third_party/peddle'
    checker = out/'keys'
    subprocess.run([os.environ.get('CXX','c++'),'-O2','-std=c++20','-I',peddle,'-I',peddle/'Peddle',
                    HERE/'round287-tail-keys.cpp',*sorted((peddle/'Peddle').glob('*.cpp')),
                    '-o',checker],check=True)
    trial = json.loads((HERE/'round304-private-word-writes.json').read_text())['experimental_display']
    rows = []
    for name,game in [('original','ab3'),('idiomatic','acc')]:
        old = out/(name+'.prg')
        src = ROOT/'sampleapps/tictactoe'/('tictactoe'+('_idiomatic' if name=='idiomatic' else '')+'.zp64')
        subprocess.run([args.compiler.resolve(),'compile',src,'-o',old],check=True,capture_output=True,
                       env=dict(os.environ,ZEROPAGE_64TASS=str(tass)))
        expected = next(r for r in trial if r['name']==name and r['mode']=='screen')
        assert sha(old)==expected['prg_sha256'][1]
        text = Path(str(old)+'.asm').read_text()
        first = text.index('; zeropage_section_begin owner=function:glyphFilled kind=code')
        end = text.index('; zeropage_section_begin owner=function:glyphFilled kind=static_frame',first)
        symbols = labels(Path(str(old)+'.labels'))
        assert symbols['glyphFilled_cell']-symbols['glyphFilled']==201
        names,first_fit,packed = shifts(name,old,symbols)
        indices = [text.index('; zeropage_section_begin owner=function:'+fn+' kind=code') for fn in names]
        indices.append(text.index('; module rodata constants',indices[-1]))
        blocks = {fn:text[indices[i]:indices[i+1]] for i,fn in enumerate(names)}
        for mode,run in [('raw',[(fn,0) for fn in names]),('ordered',first_fit),('packed',packed)]:
            delta=201-sum(pad for fn,pad in run)
            image = out/f'{name}-{mode}.prg'
            asm = image.with_suffix('.asm')
            group=''.join((f'    .fill {pad},0\n' if pad else '')+blocks[fn] for fn,pad in run)
            asm.write_text(text[:first]+text[end:indices[0]]+group+text[indices[-1]:])
            subprocess.run([tass,'--m65xx','--cbm-prg','-q','-o',image,asm],check=True)
            assert old.stat().st_size-image.stat().st_size==delta
            result = subprocess.check_output([checker,old,image,game],text=True)
            cases,before,after,slower,peak,calls,events = map(int,result.split())
            assert cases==272 and before==expected['cycles'][1] and calls==32904 and peak==16
            rows.append(dict(name=name,mode=mode,removed=delta,order=run,branch_pages_safe=mode!="raw",prg_bytes=[old.stat().st_size,image.stat().st_size],
                             cycles=[before,after],slower=slower,cases=cases,peak=peak,calls=calls,events=events,
                             prg_sha256=[sha(old),sha(image)]))
    print(json.dumps(rows,indent=2))


if __name__=='__main__':
    main()
