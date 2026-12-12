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
    # These are exact-image experiments. Check dummy reads separately
    # so matching writes cannot hide a page crossing.
    prefix = 'zeropage_loop_inline_drawCell_pixelOffset_8_'
    start = text.index(prefix+'rotate:')
    end = text.index('    .fill 13,0', start)
    code = text[start:end]
    spare = 13
    if mode == 'screen':
        # Keep the screen page in X. The store leaves mask carry
        # untouched, so compensate for that bit in the set arm.
        code = code.replace('    txa\n    bcs ', '    stx zeropage_ptr_tmp+1\n    bcs ')
        for first, delta in [(4, 212), (3, 211)]:
            code = code.replace(f'    adc #{first}\n    sta zeropage_ptr_tmp+1\n', '')
            code = code.replace('    clc\n    adc #216', f'    adc #{delta}', 1)
        code = code.replace(prefix+'binary:\n', prefix+'binary:\n'
                            '    sta zeropage_ptr_tmp\n    txa\n    clc\n    adc #4\n    tax\n')
        code = code.replace('    jmp '+prefix+'exit',
                            '    txa\n    sbc #4\n    tax\n    jmp '+prefix+'exit')
        code = code.replace('    ldy #0\n', prefix+'screen:\n    ldy #0\n')
        code = code.replace('    jmp '+prefix+'masked', '    jmp '+prefix+'screen')
        spare -= 2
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
    # The historical driver checks writes, CPU and game state at GETIN.
    # Extend its ordered trace to include screen and color RAM reads.
    source = (HERE/'round287-tail-keys.cpp').read_text()
    assert source.count('    void write(') == 1
    source = source.replace('    void write(', """    std::vector<U> bus;
    peddle::u8 read(peddle::u16 at) override {
        auto v=ZeroPagePeddleMachine::read(at);
        if ((at>=0x400 && at<0x800)||(at>=0xd800 && at<0xdc00))
            bus.push_back(0x1000000|(U(at)<<8)|v);
        return v;
    }
    void write(""").replace('        ZeroPagePeddleMachine::write(at,value);', """
        if ((at>=0x400 && at<0x800)||(at>=0xd800 && at<0xdc00))
            bus.push_back((U(at)<<8)|value);
        ZeroPagePeddleMachine::write(at,value);""")
    source = source.replace('cuts.clear();','bus.clear();cuts.clear();')
    source = source.replace('U count=0,','U mismatches=0,reads=0,count=0,')
    source = source.replace('count++;before+=l;', """
        assert(a.bus.size()==b.bus.size());
        for (size_t i=0;i<a.bus.size();++i) {
            reads+=a.bus[i]>>24;
            if(a.bus[i]!=b.bus[i]) {
                assert((a.bus[i]>>24)==1 && (b.bus[i]>>24)==1);
                assert((a.bus[i]>>8)==(b.bus[i]>>8)+256);
                ++mismatches;
            }
        }
        count++;before+=l;""")
    source = source.replace('<<events<<', '<<events<<" "<<reads<<" "<<mismatches<<')
    driver = out/'display-bus.cpp'
    driver.write_text(source)
    lib = ROOT/'third_party/peddle'
    subprocess.run([os.environ.get('CXX','c++'),'-O2','-std=c++20','-I',lib,'-I',lib/'Peddle',
                    driver,*sorted((lib/'Peddle').glob('*.cpp')),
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
        for mode in ("carry", "index", "both", "screen"):
            probe = out/(name+'-'+mode+'.prg')
            src = probe.with_suffix('.asm')
            src.write_text(transform(Path(str(old)+'.asm').read_text(),mode))
            subprocess.run([tass,'--m65xx','--cbm-prg','-q','-o',probe,src],check=True)
            assert old.stat().st_size-probe.stat().st_size == 0
            result = subprocess.check_output([checker,old,probe,game],text=True)
            cases,before,after,slower,peak,calls,events,reads,mismatches = map(int,result.split())
            assert cases == 272 and peak == 16 and calls == 32904
            assert reads > 0 and mismatches == (6072 if mode in ("index", "both") else 0)
            rows.append(dict(name=name,mode=mode,prg_bytes=[old.stat().st_size,probe.stat().st_size],
                             cycles=[before,after],slower=slower,cases=cases,peak=peak,calls=calls,
                             events=events,display_reads=reads,changed_reads=mismatches,prg_sha256=[sha(old),sha(probe)]))
    print(json.dumps(rows,indent=2))


if __name__ == '__main__':
    main()
