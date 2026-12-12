"""Unaccepted fixed-extent funnel-shift instruction-selection probe."""
import json,re,subprocess,sys,shutil
from pathlib import Path
sys.path.insert(0,'scripts');from call_calibration_measure import labels
from run_call_calibration import sha
w=Path('build/opt-after/round261');old=Path('build/opt-after/round260/applications/spreadsheet-after.prg');raw=Path(str(old)+'.asm').read_text()
pattern=re.compile(r'''    ldx (?P<a>[A-Za-z_][A-Za-z0-9_]*)\+1
    lda (?P=a)
    asl
    pha
    txa
    rol
    tax
    pla
    stx zeropage_shift_value\+1
    ldx zeropage_shift_value\+1
    pha
    txa
    pha
    ldx (?P<b>[A-Za-z_][A-Za-z0-9_]*)\+1
    lda (?P=b)
    txa
(?:    lsr
){7}    ldx #0
    sta zeropage_math_tmp
    stx zeropage_math_tmp\+1
    pla
    tax
    pla
    ora zeropage_math_tmp
    pha
    txa
    ora zeropage_math_tmp\+1
    tax
    pla
''')
selected=[]
for m in pattern.finditer(raw):
 owner=raw[:m.start()].rfind('; zeropage_section_begin owner=function:');owner=raw[owner:].splitlines()[0].split('owner=function:')[1].split()[0]
 if owner in('math_divide','math_mean'):selected.append((m,owner))
assert len(selected)==2
text=raw;bound=raw
for i,(m,owner) in reversed(list(enumerate(selected))):
 a,b=m['a'],m['b'];prefix=f'zeropage_funnel_probe_{i}_';new=f'''{prefix}start:
    lda {b}+1
    asl
    lda {a}
    rol
    pha
    lda {a}+1
    rol
    tax
    stx zeropage_shift_value+1
    pla
    pha
    and #1
    sta zeropage_math_tmp
    lda #0
    sta zeropage_math_tmp+1
    txa
    pha
    pla
    lda {b}+1
    asl
    asl
    pla
    jmp {prefix}done
    .fill 15,0
{prefix}done:
'''
 text=text[:m.start()]+new+text[m.end():]
 bound=bound[:m.start()]+prefix+'start:\n'+m[0]+prefix+'done:\n'+bound[m.end():]
rows=[]
for phase,body in [('before',bound),('after',text)]:
 asm=w/(phase+'.asm');asm.write_text(body);prg=w/(phase+'.prg');lab=w/(phase+'.labels');q=subprocess.run(['../zeropage-tooling/bin/64tass','--m65xx','--cbm-prg','--vice-labels','-l',str(lab),'-o',str(prg),str(asm)],capture_output=True,text=True);(w/(phase+'-assemble.log')).write_text(q.stdout+q.stderr);q.check_returncode();rows.append(labels(lab));assert prg.stat().st_size==old.stat().st_size,(phase,prg.stat().st_size,old.stat().st_size)
 if phase=='before':assert prg.read_bytes()==old.read_bytes()
for k,v in rows[0].items():
 if rows[1].get(k)!=v:raise AssertionError((k,v,rows[1].get(k)))
load=0x801;before=(w/'before.prg').read_bytes();after=(w/'after.prg').read_bytes();spans=[(rows[0][f'zeropage_funnel_probe_{i}_start'],rows[0][f'zeropage_funnel_probe_{i}_done'])for i in range(2)]
assert all(any(lo<=load+i-2<hi for lo,hi in spans)for i,(a,b) in enumerate(zip(before,after))if a!=b)
(w/'prototype-images.json').write_text(json.dumps(dict(status='unaccepted',before=str(w/'before.prg'),after=str(w/'after.prg'),prg_bytes=len(after),functions=[o for m,o in selected],spans=spans,sha256={str(p):sha(p)for p in[Path(__file__),old,w/'before.prg',w/'after.prg',w/'before.asm',w/'after.asm',w/'before.labels',w/'after.labels']}),indent=2)+'\n');print('Two exact56B packets replaced by41Binstruction+15fill, all original labels/calls/frames and other bytes exact',flush=True)
