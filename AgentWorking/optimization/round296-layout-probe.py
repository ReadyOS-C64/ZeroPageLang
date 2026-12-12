"""Assembly experiments only. Compile unchanged sources with the R296 CLI."""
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
    # Assembly-only experiment for these two exact compiler outputs.
    # The original clear loop is unreachable after its entry JMP.
    if mode in ('carry','both'):
        before = "    sta drawBoard_i\n    lda #0"
        after = "    sta drawBoard_i\n    tay\n    lda #0"
        reload = "    lda drawBoard_i\n    tay\n"
        assert text.count(before)==text.count(reload)==1
        text = text.replace(before,after).replace(reload,'')
        text = text.replace("    jmp zeropage_scheduled_call_drawBoard_9\n",
                            "    jmp zeropage_scheduled_call_drawBoard_9\n"+"    nop\n"*3)
    if mode in ('pack','both'):
        start = text.index('\nclearScreen:\n')
        keyboard = text.index('\nkeyboardWaitPetscii:\n',start)
        slots = text.index('\n; global static compiler/runtime slots',keyboard)
        end = text.index('\n; module rodata constants',slots)
        data = text[slots:end]
        keys = text[keyboard:slots]
        clear = "\nclearScreen:\n    ldx #0\n    lda #32\nclearScreenLoop:\n    jmp zeropage_clear_unrolled\n"
        text = text[:start]+text[end:]
        hole = '    .fill 9,0\nzeropage_forward_staged:'
        assert text.count(hole)==1
        text = text.replace(hole,data+'\nzeropage_forward_staged:')
        pad = '    nop\n'*(29 if mode=='both' else 26)+'zeropage_scheduled_call_drawBoard_9:'
        assert text.count(pad)==1
        if mode=='both':
            new = keys+clear+'    nop\n'
        else:
            new = keys+'    nop\n'*5
            text += clear
        text=text.replace(pad,new+'zeropage_scheduled_call_drawBoard_9:')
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
    proof = json.loads((HERE/'round296-display-calls.json').read_text())
    rows = []
    for item, game in zip(proof['native']['bindings'], ('ab3','acc'),strict=True):
        name = item['name']
        old = out/(name+'.prg')
        subprocess.run([args.compiler.resolve(),'compile',ROOT/item['source'],'-o',old],
                       env=dict(os.environ,ZEROPAGE_64TASS=str(tass)),capture_output=True,check=True)
        assert sha(old) == item['prg_sha256'][1]
        for mode in ("carry", "pack", "both"):
            probe = out/(name+'-'+mode+'.prg')
            src = probe.with_suffix('.asm')
            src.write_text(transform(Path(str(old)+'.asm').read_text(),mode))
            subprocess.run([tass,'--m65xx','--cbm-prg','-q','-o',probe,src],check=True)
            assert old.stat().st_size-probe.stat().st_size == dict(carry=0, pack=43, both=50)[mode]
            result = subprocess.check_output([checker,old,probe,game],text=True)
            cases,before,after,slower,peak,calls,events = map(int,result.split())
            assert cases == 272 and peak == 16 and calls == 32904
            rows.append(dict(name=name,mode=mode,prg_bytes=[old.stat().st_size,probe.stat().st_size],
                             cycles=[before,after],slower=slower,cases=cases,peak=peak,calls=calls,
                             events=events,prg_sha256=[sha(old),sha(probe)]))
    print(json.dumps(rows,indent=2))


if __name__ == '__main__':
    main()
