"""Reject actual wrong pointer-immediate and flags-only return faults."""
import json,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from call_calibration_measure import labels
w=Path('build/opt-after/round260');out=w/'adverse';out.mkdir(exist_ok=True);name='original';before=w/'applications/tictactoe_original-before.prg';after=w/'applications/tictactoe_original-after.prg';raw=Path(str(after)+'.asm').read_text();a='    adc #4\n';assert raw.count(a)==2;raw=raw.replace(a,'r260_fault_high:\n'+a,1);a='    lda #9\n    cmp #9\n; zeropage_loop_end id=8';assert raw.count(a)==1;raw=raw.replace(a,'    lda #9\nr260_fault_flags:\n    cmp #9\n; zeropage_loop_end id=8');asm=out/'instrumented.asm';asm.write_text(raw);prg=out/'instrumented.prg';lab=out/'instrumented.labels';q=subprocess.run(['../zeropage-tooling/bin/64tass','--m65xx','--cbm-prg','--vice-labels','-l',str(lab),'-o',str(prg),str(asm)],capture_output=True,text=True);(out/'assemble.log').write_text(q.stdout+q.stderr);q.check_returncode();assert prg.read_bytes()==after.read_bytes();labs=labels(lab);load=0x801;body=prg.read_bytes();rows=[]
for fault,label,opcode,old,new in [('pointer_high','r260_fault_high',0x69,4,5),('return_Z_only','r260_fault_flags',0xc9,9,8)]:
 pc=labs[label];at=pc-load+2;assert body[at:at+2]==bytes([opcode,old]);data=bytearray(body);data[at+1]=new;image=out/(fault+'.prg');image.write_bytes(data);q=subprocess.run([str(w/'native'),str(before),str(image),str(w/'prototype/original.plan'),'renderer',str(out/(fault+'.jsonl'))],capture_output=True,text=True);log=out/(fault+'.log');log.write_text(q.stdout+q.stderr);assert q.returncode==5 and 'failure mode=renderer pair=0'in q.stderr,(fault,q.returncode)
 if fault=='return_Z_only':assert 'CPU=1 ABI=0'in q.stderr and 'writes=1'in q.stderr and 'finalData=1'in q.stderr
 rows.append(dict(name=fault,pc=pc,opcode=opcode,old_operand=old,new_operand=new,return_code=q.returncode,image=str(image),log=str(log)))
# Fault a real old redundant publication's producer while leaving its dropped
# STA site intact. The checker must reject value!=actual memory, even though
# that actual write is excluded from the comparable journal after validation.
site=json.load(open(w/'prototype-images.json'))['rows'][0]['redundant_write_sites'][0]
oldbody=bytearray(before.read_bytes());at=site-load+2;assert oldbody[at:at+2]==bytes([0x85,0xfb]);assert oldbody[at-2:at]==bytes([0x69,0]);oldbody[at-1]=1
image=out/'nonredundant_old_publication.prg';image.write_bytes(oldbody)
q=subprocess.run([str(w/'native'),str(image),str(after),str(w/'prototype/original.plan'),'renderer',str(out/'nonredundant_old_publication.jsonl')],capture_output=True,text=True)
log=out/'nonredundant_old_publication.log';log.write_text(q.stdout+q.stderr);assert q.returncode==5 and 'failure mode=renderer pair=0'in q.stderr
rows.append(dict(name='nonredundant_old_publication',pc=site-2,opcode=0x69,old_operand=0,new_operand=1,return_code=q.returncode,image=str(image),log=str(log)))
files=[Path(__file__),asm,prg,lab,out/'assemble.log',*[Path(r[k])for r in rows for k in('image','log')]];(w/'adverse.json').write_text(json.dumps(dict(status='green',rows=rows,method='Three independent byte mutations in actual retained current normal CLI instructions. Wrong ADC pointer-high immediate changes a real pointee address and is rejected by the actual source/display/CPU checker. CMP9→CMP8 keeps A/N/C and all writes/finalRAM/outerCPU equal but flips only returnZ; raw actual inner source boundary rejects. A third fault changes the actual old low-ADC producer so the licensed dropped store no longer writes the existing byte: actual old equality audit rejects it. No trace-mask refresh, synthetic CPU/source substitution or downgraded failing positive.',sha256={str(p):sha(p)for p in files}),indent=2)+'\n');print('Actual wrong-address and Z-only native faults rejected',flush=True)
