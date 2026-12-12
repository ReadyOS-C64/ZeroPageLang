"""Assembly experiments only. Compile unchanged sources with the R295 CLI."""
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
    # Keep every existing JSR at its original address and require exact
    # input packets. These experiments target the two unedited images.
    def edit(original, replacement):
        nonlocal text
        assert text.count(original)==1
        text = text.replace(original, replacement)

    if mode in ('stores', 'both'):
        old = """    lda drawCell_cell
    sta zeropage_call_arg_0
    lda drawCell_selected
    sta zeropage_call_arg_1
    lda zeropage_call_arg_0
    sta glyphColor_cell
    lda zeropage_call_arg_1
    sta glyphColor_selected
    jsr glyphColor"""
        new = """    lda drawCell_cell
    sta zeropage_call_arg_0
    sta glyphColor_cell
    lda drawCell_selected
    sta zeropage_call_arg_1
    sta glyphColor_selected
    jmp call_color
    .fill 3,0
call_color:
    jsr glyphColor"""
        edit(old, new)
        edit("""    sta glyphFilled_selected
    lda drawCell_cell
    sta zeropage_call_arg_0
    lda drawCell_selected
    sta zeropage_call_arg_1
    ldx drawCell_base+1""", """    sta glyphFilled_selected
    jmp staged
    .fill 9,0
staged:
    ldx drawCell_base+1""")
    if mode in ('formals','both'):
        # Move invariant words and cursor to the preheader. Retain every
        # scratch store in the body and reload A for the real call.
        edit("""    sta drawBoard_screen
    stx drawBoard_screen+1""", """    sta drawBoard_screen
    stx drawBoard_screen+1
    sta drawCell_screen
    stx drawCell_screen+1""")
        edit("""    sta drawBoard_color
    stx drawBoard_color+1""", """    sta drawBoard_color
    stx drawBoard_color+1
    sta drawCell_color
    stx drawCell_color+1
    lda drawBoard_cursor
    sta drawCell_cursor""")
        edit("""    lda #0
    sta drawCell_screen
    sta drawCell_color
    lda #4
    sta drawCell_screen+1
    stx drawCell_color+1
    lda drawBoard_cursor
    sta zeropage_call_arg_4
    sta drawCell_cursor
    jmp zeropage_scheduled_call_drawBoard_9""", """    lda drawBoard_cursor
    sta zeropage_call_arg_4
    jmp zeropage_scheduled_call_drawBoard_9
    nop""")
    return text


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
    proof = json.loads((HERE/'round295-mask-shift.json').read_text())
    rows = []
    for item, game in zip(proof['native']['bindings'], ('ab3','acc'),strict=True):
        name = item['name']
        old = out/(name+'.prg')
        subprocess.run([args.compiler.resolve(),'compile',ROOT/item['source'],'-o',old],
                       env=dict(os.environ,ZEROPAGE_64TASS=str(tass)),capture_output=True,check=True)
        assert sha(old) == item['prg_sha256'][1]
        for mode in ("stores", "formals", "both"):
            probe = out/(name+'-'+mode+'.prg')
            src = probe.with_suffix('.asm')
            src.write_text(transform(Path(str(old)+'.asm').read_text(),mode))
            subprocess.run([tass,'--m65xx','--cbm-prg','-q','-o',probe,src],check=True)
            assert len(probe.read_bytes()) == len(old.read_bytes())
            result = subprocess.check_output([checker,old,probe,game],text=True)
            cases,before,after,slower,peak,calls,events = map(int,result.split())
            assert cases == 272 and peak == 16 and calls == 32904
            rows.append(dict(name=name,mode=mode,prg_bytes=[old.stat().st_size,probe.stat().st_size],
                             cycles=[before,after],slower=slower,cases=cases,peak=peak,calls=calls,
                             events=events,prg_sha256=[sha(old),sha(probe)]))
    print(json.dumps(rows,indent=2))


if __name__ == '__main__':
    main()
