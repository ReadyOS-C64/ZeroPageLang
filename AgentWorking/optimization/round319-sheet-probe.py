"""Measure an address-preserving private division trial inside both Spreadsheet PRGs."""
import argparse
import json
from pathlib import Path
import re
import subprocess
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / 'scripts'))
from verify_private_placement import checker
from verify_static_calls import command_tool, labels, sha

# The spreadsheet version preserves Y. Its last two hardware stack slots
# contain the shifted quotient low and pre-subtraction remainder high.
TRIAL = """math_divide:
    ldx math_divide_numerator+1
    lda math_divide_numerator
    sta math_divide_bits
    stx math_divide_bits+1
    ldx #0
    txa
    sta math_divide_quotient
    stx math_divide_quotient+1
    sta math_divide_remainder
    stx math_divide_remainder+1
    lda #16
    sec
    sbc #1
    sta math_divide_count
    inc math_divide_count
trial_loop:
    clv
    asl math_divide_bits
    rol math_divide_bits+1
    rol math_divide_remainder
    txa
    rol
    tax
    asl math_divide_quotient
    rol math_divide_quotient+1
    lda math_divide_quotient
    pha
    txa
    pha
    pla
    pla
    lda math_divide_remainder
    cpx math_divide_denominator+1
    bne trial_cmp
    cmp math_divide_denominator
trial_cmp:
    bcc trial_next
    sbc math_divide_denominator
    sta math_divide_remainder
    txa
    sbc math_divide_denominator+1
    tax
    inc math_divide_quotient
trial_next:
    dec math_divide_count
    bne trial_loop
    stx math_divide_remainder+1
    lda math_divide_quotient
    and #1
    beq trial_even
    lda math_divide_denominator
    ldx math_divide_denominator+1
    jmp trial_publish
trial_even:
    lda math_divide_remainder
    and #1
    ldx #0
trial_publish:
    sta zeropage_math_tmp
    stx zeropage_math_tmp+1
    sec
    ldx math_divide_quotient+1
    stx zeropage_shift_value+1
    lda math_divide_quotient
    rts
trial_end:
    .fill 253-(*-math_divide),0
"""

DRIVER = r"""
#include "zeropage_peddle.cpp"
#include <cstdio>
#include <fstream>
#include <cassert>
struct Runner : ZeroPagePeddleMachine {
    void load(const char *path) {
        std::ifstream f(path, std::ios::binary);
        unsigned addr=f.get();
        addr+=256*f.get();
        assert(addr==ORIGIN);
        f.read((char*)memory+addr,65536-addr);
        assert(f.gcount()==SIZE-2);
    }
    std::vector<unsigned> screen;
    unsigned calls;
    void write(peddle::u16 addr, peddle::u8 val) override {
        if ((addr>=1024 && addr<2024) || (addr>=0xd800 && addr<0xdbe8))
            screen.push_back(addr*256+val);
        ZeroPagePeddleMachine::write(addr,val);
    }
    unsigned render(unsigned word, unsigned right, unsigned width, unsigned mask) {
        resetCpu();
        clock=0;
        unsigned sp=word&255;
        reg.sp=sp;
        setP(0x20);
        setPc(RENDER);
        memory[RIGHT]=right; memory[RIGHT+1]=right>>8;
        memory[WORD]=word; memory[WORD+1]=word>>8;
        memory[INK]=3; memory[WIDTH]=width; memory[MASK]=mask;
        memory[256+((sp+1)&255)]=0xff;
        memory[256+((sp+2)&255)]=0xcd;
        for(unsigned i=0;i<width;i++){
            memory[1024+right-i]=32;
            memory[0xd800+right-i]=0;
        }
        screen.clear();
        calls=0;
        while(reg.pc!=0xce00) {
            assert(reg.pc>=ORIGIN && reg.pc<ORIGIN+SIZE-2 && clock<60000);
            if(reg.pc==ENTRY) ++calls;
            stepInstruction();
        }
        assert(calls>=1 && calls<=5 && reg.sp==((sp+2)&255));
        char digits[10];
        unsigned n=std::snprintf(digits,sizeof digits,"%d",int(int16_t(word)));
        for(unsigned i=0;i<width;i++){
            int code=n>width?'#':i<n?digits[n-1-i]:32;
            assert(memory[1024+right-i]==(code==32?32:code|mask));
            assert(memory[0xd800+right-i]==(code==32?0:3));
        }
        return clock;
    }
    unsigned run(unsigned a, unsigned b, unsigned flags) {
        resetCpu();
        clock=0;
        unsigned sp=(a^b)&255;
        reg.sp=sp;
        reg.y=(a+b)&255;
        setP(flags);
        setPc(ENTRY);
        memory[NUM]=a; memory[NUM+1]=a>>8;
        memory[DEN]=b; memory[DEN+1]=b>>8;
        memory[256+((sp+1)&255)]=0xff;
        memory[256+((sp+2)&255)]=0xcd;
        while(reg.pc!=0xce00) {
            assert(reg.pc>=ENTRY && reg.pc<NUM && clock<50000);
            stepInstruction();
        }
        assert(reg.sp==((sp+2)&255) && reg.y==((a+b)&255));
        if(!(flags&8)) assert((reg.a|(reg.x<<8))==(b?a/b:65535));
        return clock;
    }
};
int main(int argc,char **argv) {
    assert(argc==3);
    Runner old,trial;
    old.load(argv[1]); trial.load(argv[2]);
    for(unsigned d:{0,8}) {
        unsigned cases=0,t=0,u=0;
        for(unsigned a=0;a<65536;a+=127)
        for(unsigned b:{0,1,2,3,7,255,256,257,32767,32768,65535}) {
            unsigned flags=0x20|d|((a+b)&0xc7);
            unsigned x=old.run(a,b,flags),y=trial.run(a,b,flags);
            assert(x>y && old.reg.a==trial.reg.a && old.reg.x==trial.reg.x &&
                   old.getP()==trial.getP());
            assert(!std::memcmp(old.memory,trial.memory,ENTRY));
            assert(!std::memcmp(old.memory+NUM,trial.memory+NUM,65536-NUM));
            t+=x; u+=y; ++cases;
        }
        std::printf("%u %u %u\n",cases,t,u);
    }
    uint64_t total=0, after=0, count=0;
    for(unsigned w=0;w<65536;w++) {
        unsigned right=5+((w*71)%995), width=3+(w%4), mask=(w&128);
        unsigned x=old.render(w,right,width,mask), y=trial.render(w,right,width,mask);
        assert(x>y && old.reg.a==trial.reg.a && old.reg.x==trial.reg.x &&
               old.reg.y==trial.reg.y && old.getP()==trial.getP());
        assert(old.screen==trial.screen && old.calls==trial.calls);
        assert(!std::memcmp(old.memory,trial.memory,ENTRY));
        assert(!std::memcmp(old.memory+NUM,trial.memory+NUM,65536-NUM));
        total+=x; after+=y; count+=old.calls;
    }
    std::printf("%llu %llu %llu\n",(unsigned long long)count,
                (unsigned long long)total,(unsigned long long)after);
}
"""


def reject_mutations(engine, before, trial, symbols):
    faults = []
    for tag, site, offset, old, new in [
        ('carry', 'trial_loop', 1, 0x0e, 0x2e),
        ('shift', 'trial_loop', 4, 0x2e, 0x0e),
        ('stack', 'trial_loop', 24, 0x48, 0x08),
        ('count', 'trial_next', 0, 0xce, 0xee),
        ('restore', 'trial_publish', 6, 0x38, 0x18),
    ]:
        pc = symbols[site] + offset
        data = bytearray(trial.read_bytes())
        i = pc - int.from_bytes(data[:2], 'little') + 2
        assert data[i] == old
        data[i] = new
        damaged = trial.with_name(tag+'.prg')
        damaged.write_bytes(data)
        result = subprocess.run([engine,before,damaged],capture_output=True,text=True,timeout=10)
        assert result.returncode != 0 and 'assert' in result.stderr.lower()
        faults.append(dict(name=tag,pc=pc,old=old,new=new,diagnostic=result.stderr.strip(),
                           sha256=sha(damaged)))
    return faults


def experiment(before, out):
    out.mkdir(parents=True, exist_ok=True)
    old = labels(Path(str(before)+'.labels'))
    text = Path(str(before)+'.asm').read_text()
    at = text.index('math_divide:\n')
    end = text.index('; zeropage_section_end owner=function:math_divide kind=code', at)
    lo, hi = old['math_divide'], old['math_divide_numerator']
    assert hi-lo == 253 and text[at:end].count('    pha\n') == 6
    internal = set(re.findall(r'^(\w+):',text[at:end],re.M)) - {'math_divide'}
    assert len(internal) == 7
    for key in internal:
        assert not re.search(r'\b'+key+r'\b',text[:at]+text[end:])
    asm = out/'trial.asm'
    trial = out/'trial.prg'
    asm.write_text(text[:at]+TRIAL+text[end:])
    subprocess.run([command_tool('ZEROPAGE_64TASS','64tass','64tass'),'--m65xx','--cbm-prg',
                    '-q','--vice-labels','-l',out/'trial.labels','-o',trial,asm],check=True)
    new = labels(out/'trial.labels')
    assert {k:v for k,v in old.items() if k not in internal} == {
        k:v for k,v in new.items() if not k.startswith('trial_')}
    a,b = before.read_bytes(),trial.read_bytes()
    origin = int.from_bytes(a[:2],'little')
    assert a[:lo-origin+2]==b[:lo-origin+2] and a[hi-origin+2:]==b[hi-origin+2:]
    defines = dict(ENTRY=lo, NUM=hi, DEN=old['math_divide_denominator'], ORIGIN=origin, SIZE=len(a))
    for key in ['right','word','ink_color','width','mask','']:
        defines[key.split('_')[0].upper() if key else 'RENDER'] = old['digits_decimal'+('_'+key if key else '')]
    engine = checker(out,''.join(f'#define {k} {v}\n' for k,v in defines.items())+DRIVER)
    rows = {}
    output = subprocess.check_output([engine,before,trial],text=True)
    for mode,line in zip(('binary','decimal'),output.splitlines()[:2],strict=True):
        n,x,y = map(int,line.split())
        assert n==5687
        rows[mode] = dict(cases=n,cycles=[x,y])
    calls,x,y = map(int,output.splitlines()[2].split())
    rows['decimal_rendering'] = dict(cases=65536,divide_calls=calls,cycles=[x,y])
    faults = reject_mutations(engine,before,trial,new)
    return dict(adverse=faults,image=before.name,sha256=[sha(before),sha(trial)],prg_bytes=[len(a),len(b)],
                bounds=[lo,hi],external_labels=len(old)-len(internal),
                instruction_bytes=[hi-lo,new['trial_end']-lo],timings=rows)


if __name__ == '__main__':
    if not __debug__:
        raise SystemExit('Use Python with assertions enabled')
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--images',required=True,type=Path)
    parser.add_argument('--output',required=True,type=Path)
    args = parser.parse_args()
    print(json.dumps([experiment(args.images/(key+'.prg'),args.output/key)
                      for key in ('standalone','zsheet')],indent=2))
