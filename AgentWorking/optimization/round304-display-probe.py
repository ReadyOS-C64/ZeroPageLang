"""Assembly experiments only. Compile unchanged sources with the R304 CLI."""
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


def transform(text, mode):
    # Test only the exact two released game images. Check final
    # addresses here. Indexed dummy reads require a separate audit.
    prefix = 'zeropage_loop_inline_drawCell_pixelOffset_8_'
    start = text.index(prefix+'rotate:')
    end = text.index('    .fill 13,0', start)
    code = text[start:end]
    spare = 13
    if mode in ('index', 'both'):
        # Y advances once per pixel. Subtract one from each step to
        # compensate. Keep the shared table for the ordinary helper.
        code = code.replace('zeropage_loop_step_drawCell_pixelOffset_8_steps,y', 'adjusted_steps-1,y')
        code = code.replace('    ldy #0\n', '').replace('    ldy glyphFilled_pixel\n', '')
        # Publish the last index after the branch. The immediate high
        # ADC restores V after reconstructing the final low byte.
        code = code.replace('    sty glyphFilled_pixel\n', '')
        code = code.replace('    jmp '+prefix+'exit', """    dey
    sty glyphFilled_pixel
    iny
    lda zeropage_ptr_tmp
    adc #7
    sta zeropage_ptr_tmp
    txa
    clc
    adc #216
    sec
    jmp """+prefix+'exit')
        code += 'adjusted_steps:\n    .byte 0,0,37,0,0,37,0,0\n'
        spare += 11 - 16 - 8
    if mode in ('carry', 'both'):
        # The screen page addition cannot overflow in these games.
        code = code.replace('    clc\n    adc #216\n    sta', '    adc #216\n    sta')
        spare += 2
    return text[:start]+code+f'    .fill {spare},0'+text[end+len('    .fill 13,0'):]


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
    proof = json.loads((HERE/'round297-display-slots.json').read_text())
    rows = []
    for item, game in zip(proof['native']['bindings'], ('ab3','acc'),strict=True):
        name = item['name']
        old = out/(name+'.prg')
        subprocess.run([args.compiler.resolve(),'compile',ROOT/item['source'],'-o',old],
                       env=dict(os.environ,ZEROPAGE_64TASS=str(tass)),capture_output=True,check=True)
        assert sha(old) == item['prg_sha256'][1]
        for mode in ("carry", "index", "both"):
            probe = out/(name+'-'+mode+'.prg')
            src = probe.with_suffix('.asm')
            src.write_text(transform(Path(str(old)+'.asm').read_text(),mode))
            subprocess.run([tass,'--m65xx','--cbm-prg','-q','-o',probe,src],check=True)
            assert old.stat().st_size-probe.stat().st_size == 0
            result = subprocess.check_output([checker,old,probe,game],text=True)
            cases,before,after,slower,peak,calls,events = map(int,result.split())
            assert cases == 272 and peak == 16 and calls == 32904
            rows.append(dict(name=name,mode=mode,prg_bytes=[old.stat().st_size,probe.stat().st_size],
                             cycles=[before,after],slower=slower,cases=cases,peak=peak,calls=calls,
                             events=events,prg_sha256=[sha(old),sha(probe)]))
    print(json.dumps(rows,indent=2))


if __name__ == '__main__':
    main()
