"""Reject corrupted original types, retained edits, memory reads and stack activity."""
import copy,importlib.util,json,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
import certify
w=certify.w;out=w/'proof/adverse';out.mkdir(exist_ok=True);catalog=json.loads((w/'proof/zeropage-static-nested-source.json').read_text());shape=certify.analyze(catalog,'workload_run');task=next(r for r in json.loads((w/'stage-prototype/profile-builds.json').read_text())if r['compiler']=='zeropage-static'and r['workload']=='nested');images=[Path(task[k])for k in('reference_artifact','artifact')];texts=[Path(str(p)+'.asm').read_text()for p in images];rows=[]
def reject(name,f):
 try:f()
 except (AssertionError,KeyError,ValueError):rows.append(dict(name=name,status='rejected'));return
 raise AssertionError(('adverse accepted',name))
for label,mutate in [
 ('narrow_helper_local',lambda c:c['functions'][0]['body'][0]['var_decl'].update(ty={'u8':{}})),
 ('export_helper',lambda c:c['functions'][0].update(exported=True)),
 ('public_root',lambda c:c['layouts'][0].update(root_reason='export')),
 ('wrong_frame_width',lambda c:c['layouts'][0]['slots'][0].update(size=1)),
 ('hardware_observed',lambda c:c.update(hardware_unobserved=False)),
 ('module_open',lambda c:c.update(closed=False)),
]:
 c=copy.deepcopy(catalog);mutate(c);reject(label,lambda:certify.analyze(c,'workload_run'))
for name,old,new in [
 ('retained_instruction','    jsr benchmark','    nop'),
 ('unowned_replacement_read','    adc workload_run_count','    adc $c123'),
 ('fabricated_private_value','; zeropage_recurrence_values_available','; zeropage_private_bad_store\n; zeropage_recurrence_values_available'),
 ('outside_private_address','main:\n','main:\n    lda workload_update_left\n'),
]:
 changed=texts[1].replace(old,new);assert changed!=texts[1];reject(name,lambda:certify.bind(catalog,shape,[texts[0],changed],images,out/name))
# Binary corruption tests keep the independently anchored access plan unchanged.
# They exercise the actual emulator monitor, rather than just a hash checker.
lab=certify.assemble('adverse-reference',texts[1],images[1],out)['labels'];original=images[1].read_bytes();origin=int.from_bytes(original[:2],'little');top=lab['while_0_body'];plan=w/'abi/zeropage-static-nested/plan.txt';compare=w/'abi/compare';mutants=[('wrong_actual_data_address',top+1,bytes([0xad,0x23,0xc1])),('extra_hardware_push',top,bytes([0x48])),('wrong_actual_immediate',top+5,bytes([0x0f]))]
for name,pc,patch in mutants:
 data=bytearray(original);offset=pc-origin+2;data[offset:offset+len(patch)]=patch;path=out/(name+'.prg');path.write_bytes(data);q=subprocess.run([str(compare),str(images[0]),str(path),str(plan)],capture_output=True,text=True);(out/(name+'.log')).write_text(q.stdout+q.stderr);assert q.returncode!=0,(name,q.stdout);rows.append(dict(name=name,status='rejected',returncode=q.returncode))
(out/'proof.json').write_text(json.dumps(dict(status='green',negative_checks=len(rows),rows=rows,sha256={str(p):digest(p)for p in[Path(__file__),Path(certify.__file__),compare,*out.glob('*.prg'),*out.glob('*.log')]}),indent=2)+'\n');print(len(rows),'adverse certificates/actual machine rejections')
