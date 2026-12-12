import json,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from parameter_alias_protocol import oracle
w=Path('build/opt-after/round267');rows=[];binding=json.load(open(w/'binding-proof.json'))['rows'];out=w/'adverse';out.mkdir(exist_ok=True)
def run(name,task,before,after,case,change):
 path=out/(name+'.cases');path.write_text(' '.join(map(str,case))+'\n');p=subprocess.run([str(w/'native-compare'),str(before),str(after),task['plan'],str(path)],capture_output=True,text=True);log=out/(name+'.log');log.write_text(p.stdout+p.stderr);assert p.returncode==5 and not p.stdout,(name,p.returncode,p.stdout,p.stderr);rows.append(dict(name=name,before=str(before),after=str(after),change=change,exit_code=p.returncode,log=str(log)));print(name,'rejected',p.stderr.strip()[:160],flush=True)
for task in binding:
 name=task['name'];before,after=map(Path,task['images']);raw=after.read_bytes();link=task['removed_links'][0];value=((link[3]*29)^(link[3]>>8)^0x73)&255
 if name=='xor':target='workload_xor_state';case=[value,0,1,((0xc103*29)^(0xc103>>8)^0x73)&255,1,oracle(value,1),0,0x24,247]
 else:target='math_divide_numerator';x,y=256+value,1;case=[x&255,x>>8,y&255,y>>8,2,((x//y)+1)&65535,((y//x)+1)&65535,0x24,247]
 ins=next(r for r in task['instructions']if r[-1]=='lda '+target);pc=ins[2];mutant=bytearray(raw);assert ins[3]==3;mutant[pc-0x801+3:pc-0x801+5]=link[3].to_bytes(2,'little');image=out/(name+'-equal-value-freed-read.prg');image.write_bytes(mutant);run(name+'-equal-value-freed-read',task,before,image,case,dict(actual_pc=pc,new_read_address=link[3],first_read_value_matches_original=True))
 original=before.read_bytes();mutant=bytearray(original);pc=link[1];assert link[2]==2;mutant[pc-0x801+3]^=1;image=out/(name+'-wrong-old-link-pointer.prg');image.write_bytes(mutant);run(name+'-wrong-old-link-pointer',task,image,after,case,dict(actual_pc=pc,operand_byte_fault=True))
 asm=Path(task['after']+'.asm').read_text();at=asm.index('; constant stack guard ');packet=asm[at:].split('zeropage_stack_guard_',1)[0];import re
 hi=int(re.search(r'lda #(\d+)',packet)[1]);lo=int(re.search(r'ldx #(\d+)',packet)[1]);compare=re.search(r'(cmp|cpx) #(\d+)',packet);text=compare[0];ins=next(r for r in task['instructions']if r[-1]==text);pc=ins[2];mutant=bytearray(raw);mutant[pc-0x801+3]=lo if compare[1]=='cpx'else hi;image=out/(name+'-guard-flag-cut.prg');image.write_bytes(mutant);run(name+'-guard-flag-cut',task,before,image,case,dict(actual_pc=pc,only_compare_immediate_changed=True,flags_fault_before_later_flag_kills=True))
(out/'proof.json').write_text(json.dumps(dict(status='green',rows=rows,method='Six actual native operand faults: equal-value freed-link reads (first raw CPU still equal), wrong old indirect write pointers, and intermediate guard flag cuts. No mutant timing contributes to results.'),indent=2)+'\n')
