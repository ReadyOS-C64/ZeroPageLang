import copy,json,subprocess,sys
from pathlib import Path
from certify import certify
sys.path.insert(0,'scripts');from optimization_report import digest
sys.path.insert(0,'build/opt-after/round201/proof');from bind import assemble
w=Path('build/opt-after/round213');out=w/'proof/adverse';out.mkdir(exist_ok=True);task=next(r for r in json.loads((w/'stage-combined/profile-builds.json').read_text())if r['compiler']=='zeropage-stack'and r['workload']=='leaf');images=list(map(Path,(task['reference_artifact'],task['artifact'])));texts=[Path(str(p)+'.asm').read_text()for p in images];a=[assemble(str(ph),text,images[ph],out)for ph,text in enumerate(texts)];catalog=json.loads((w/'proof/zeropage-stack-leaf-source.json').read_text());cert=certify(texts,a,catalog);rows=[];files=[Path(__file__),w/'proof/certify.py',w/'proof/compare',*[p for em in a for p in em['files']]]
def reject(name,f):
 try:f()
 except(AssertionError,KeyError,ValueError,TypeError):rows.append(dict(name=name,status='rejected'));return
 raise AssertionError(('adverse accepted',name))
for name,change in[
 ('hardware_observed',lambda c:c.update(hardware_unobserved=False)),
 ('image_observed',lambda c:c.update(image_unobserved=False)),
 ('module_open',lambda c:c.update(closed=False)),
 ('public_helper',lambda c:c['functions'][0].update(exported=True)),
 ('wrong_frame_region',lambda c:c['stack'].update(base=0xc900)),
]:
 c=copy.deepcopy(catalog);change(c);reject(name,lambda:certify(texts,a,c))
for name,old,new in[
 ('wrong_high_byte','    ldx #0\n    bcc zeropage_stack_bias','    ldx #1\n    bcc zeropage_stack_bias'),
 ('missing_C_restore','    clc\n    clv\n    ora #0','    clv\n    ora #0'),
 ('wrong_source_publication','register=x','register=y'),
 ('retained_call_removed','    jsr workload_step','    nop'),
 ('extra_memory_effect','    ora #0','    sta $c810\n    ora #0'),
]:
 changed=texts[1].replace(old,new);assert changed!=texts[1];reject(name,lambda:certify([texts[0],changed],a,catalog))
# Actual binary mutants bypass the static/hash checker to exercise event guards.
original=images[1].read_bytes();origin=int.from_bytes(original[:2],'little');group=next(g for g in cert['groups']if g['kind']=='byte_bias');lines=a[1]['lines'];ora=next(i for i in range(group['new_first'],group['new_end'])if lines[i].strip()=='ora #0');low=a[1]['pc'](group['new_first']);code=bytearray(original);offset=low-origin+2;assert code[offset]==0xad;address=int.from_bytes(code[offset+1:offset+3],'little')
mutants=[('balanced_extra_hardware',a[1]['pc'](ora),bytes([0x48,0x68])),('equal_value_wrong_source_byte',low,bytes([0xad,(address+1)&255,(address+1)>>8]))]
for name,pc,patch in mutants:
 data=bytearray(original);offset=pc-origin+2;data[offset:offset+len(patch)]=patch;p=out/(name+'.prg');p.write_bytes(data);q=subprocess.run([str(w/'proof/compare'),str(images[0]),str(p),str(w/'proof/zeropage-stack-leaf/plan.txt')],capture_output=True,text=True);log=out/(name+'.log');log.write_text(q.stdout+q.stderr);assert q.returncode!=0 and'rawCPU=1'in q.stderr,(name,q.returncode,q.stderr);rows.append(dict(name=name,status='rejected',returncode=q.returncode,raw_endpoint_equal=True));files.extend([p,log])
(out/'proof.json').write_text(json.dumps(dict(status='green',negative_checks=len(rows),rows=rows,method='Ten independent source/whole-edit/domain corruptions and two actual native binary mutants. Both runtime mutants preserve raw endpoint CPU/output on the first case: balanced extra PHA/PLA and an equal-valued wrong source-byte read still fail ordered actual-event checks. Separate original-AST/typed-slot audit adds seven more adverse cases.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n');print(len(rows),'source/native adverse rejections')
