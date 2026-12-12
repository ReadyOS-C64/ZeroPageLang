"""Peddle experiment inside the full Spreadsheet image. Keep all original addresses."""
import argparse
import json
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / 'scripts'))
from verify_private_placement import checker
from verify_static_calls import ROOT, command_tool, labels, sha

DRIVER = r"""
#include "zeropage_peddle.cpp"
#include <fstream>
#include <cassert>
#include <cstdio>

struct Runner : ZeroPagePeddleMachine {
    void load(const char *path) {
        std::ifstream f(path, std::ios::binary);
        f.seekg(2);
        f.read((char*)memory+0x801, 65536-0x801);
        assert(f.gcount()>0);
    }
    unsigned run(unsigned a, unsigned b, unsigned sp, unsigned flags) {
        resetCpu();
        clock = 0;
        reg.sp = sp;
        setP(flags);
        setPc(ENTRY);
        memory[NUM]=a; memory[NUM+1]=a>>8;
        memory[DEN]=b; memory[DEN+1]=b>>8;
        memory[256+((sp+1)&255)]=0xff;
        memory[256+((sp+2)&255)]=0xcd;
        while (reg.pc!=0xce00) {
            assert(reg.pc>=ENTRY && reg.pc<NUM && clock<50000);
            stepInstruction();
        }
        assert(reg.sp==((sp+2)&255));
        assert((reg.a|(reg.x<<8))==(b?a/b:65535));
        return clock;
    }
};

int main(int argc, char **argv) {
    assert(argc==3);
    Runner old,trial;
    old.load(argv[1]); trial.load(argv[2]);
    unsigned cases=0, t=0, u=0;
    for (unsigned a=0;a<65536;a+=127)
    for (unsigned b:{0,1,2,3,7,255,256,257,32767,32768,65535}) {
        unsigned sp=(a^b)&255, flags=0x20|((a+b)&0xc7);
        unsigned x=old.run(a,b,sp,flags),y=trial.run(a,b,sp,flags);
        assert(x>y && old.reg.a==trial.reg.a && old.reg.x==trial.reg.x &&
               old.reg.y==trial.reg.y && old.getP()==trial.getP());
        assert(!std::memcmp(old.memory,trial.memory,BEGIN));
        assert(!std::memcmp(old.memory+END,trial.memory+END,65536-END));
        t+=x; u+=y; ++cases;
    }
    std::printf("%u %u %u", cases,t,u);
}
"""


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--compiler', required=True, type=Path)
    ap.add_argument('--output', required=True, type=Path)
    args = ap.parse_args()
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=True)
    before = out/'spreadsheet.prg'
    trial = out/'trial.prg'
    subprocess.run([args.compiler.resolve(), 'compile', ROOT/'sampleapps/spreadsheet/standalone.zp64',
                    '-o', before], capture_output=True, check=True)
    old = labels(Path(str(before)+'.labels'))
    text = Path(str(before)+'.asm').read_text()
    at = text.index('    ldx math_divide_bits+1\n    lda math_divide_bits\n    asl\n    pha')
    end = text.index('    ldx math_divide_remainder+1', at)
    assert text[at:end].count('    stx zeropage_shift_value+1') == 2
    ops = ['trial_begin:']
    for name in ('math_divide_bits','math_divide_quotient'):
        ops.extend([f'    asl {name}',f'    rol {name}+1',f'    ldx {name}+1',
                    '    stx zeropage_shift_value+1',f'    lda {name}', '    pha', '    pla'])
    ops.extend(['    jmp trial_end', '    .fill 48-(*-trial_begin),0', 'trial_end:'])
    asm = out/'trial.asm'
    asm.write_text(text[:at]+'\n'.join(ops)+'\n'+text[end:])
    subprocess.run([command_tool('ZEROPAGE_64TASS','64tass','64tass'),'--m65xx','--cbm-prg',
                    '-q','--vice-labels','-l',out/'trial.labels','-o',trial,asm],check=True)
    new = labels(out/'trial.labels')
    assert old == {k:v for k,v in new.items() if k not in ('trial_begin','trial_end')}
    a, b = before.read_bytes(), trial.read_bytes()
    lo, hi = new['trial_begin'], new['trial_end']
    assert a[:lo-0x801+2]==b[:lo-0x801+2] and a[hi-0x801+2:]==b[hi-0x801+2:]
    defines = dict(ENTRY=old['math_divide'], NUM=old['math_divide_numerator'],
                   DEN=old['math_divide_denominator'], BEGIN=lo, END=hi)
    engine = checker(out, ''.join(f'#define {k} {v}\n' for k,v in defines.items())+DRIVER)
    count, x, y = map(int, subprocess.check_output([engine,before,trial],text=True).split())
    print(json.dumps(dict(cases=count, cycles=[x,y], images=[sha(before),sha(trial)],
                          prg_bytes=[len(a),len(b)], labels=len(old), bounds=[lo,hi],
                          source='sampleapps/spreadsheet/standalone.zp64', entry='math_divide'),indent=2))


if __name__ == '__main__':
    main()
