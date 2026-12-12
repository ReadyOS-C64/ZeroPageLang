"""Invalidate actual source-aware dead-copy certificates without production IDs."""
import copy,json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
from entry_audit import audit,bind
from assignments import symbols
w=Path('build/opt-after/round198');n=w/'native';prototype='--prototype'in sys.argv
old=Path('build/opt-after/round195/calls/artifacts/zeropage-static/leaf/workload.prg');new=w/'prototype/1.prg'if prototype else w/'calls/artifacts/zeropage-static/leaf/workload.prg';images=[old,new];texts=[Path(str(p)+'.asm').read_text()for p in images];labels=list(map(symbols,images));maps=[json.loads(Path(str(p)+'.zpmap.json').read_text())for p in images];catalog_path=w/'prototype/primary-zeropage-static-leaf-parameters.json'if prototype else n/'primary-zeropage-static-leaf-parameters.json';catalog=json.loads(catalog_path.read_text());good=bind(texts,labels,maps,catalog);assert good['register_transfers']==2 and good['dead_output_transfers']==2
plans=audit(*texts)['entry_plans'];first,second=[p['old_line']for p in plans];assert [p['op']for p in plans]==['txa','tya']
# A common insertion immediately after the first deleted copy is located at
# first in the new stream because only that earlier copy has disappeared.
def insert_common(lines,body):
 lines[0][first+1:first+1]=body;lines[1][first:first]=body
rows=[];positive=[]
for kind in ('public','foreign-root','image-observer','physical-observer','source-A','source-unknown','source-malformed','physical-A-store','physical-flags','compare-and-flags','one-edge-source','one-edge-flags','wrong-X-destination','wrong-Y-destination','restored-reader','non-transfer-edit','removed-source-marker'):
 c=copy.deepcopy(catalog);lines=[t.splitlines()for t in texts]
 if kind=='public':c['closed_program']=False
 elif kind=='foreign-root':c['functions'][0]['root_reason']='module_export'
 elif kind=='image-observer':c['image_unobserved']=False
 elif kind=='physical-observer':c['stack_unobserved']=False
 elif kind=='source-A':insert_common(lines,['    ; zeropage_private_local_store owner=workload_run binding=i label=workload_run_i byte=0 register=a'])
 elif kind=='source-unknown':insert_common(lines,['    ; zeropage_future_source_event register=a'])
 elif kind=='source-malformed':insert_common(lines,['    ; zeropage_private_local_store register=a'])
 elif kind=='physical-A-store':insert_common(lines,['    sta workload_step_state'])
 elif kind=='physical-flags':insert_common(lines,['    php','    plp'])
 elif kind=='compare-and-flags':insert_common(lines,['    cmp #1','    php','    plp'])
 elif kind in ('one-edge-source','one-edge-flags'):
  consumer=['    ; zeropage_private_local_store owner=workload_run binding=i label=workload_run_i byte=0 register=a']if kind=='one-edge-source'else['    php','    plp']
  insert_common(lines,['    bcc zeropage_mut_observe','    jmp zeropage_mut_join','zeropage_mut_observe:',*consumer,'zeropage_mut_join:'])
 elif kind=='wrong-X-destination':lines[0][first]='    tax'
 elif kind=='wrong-Y-destination':lines[0][second]='    tay'
 elif kind=='restored-reader':
  before=['    tax','    txa','    sta workload_step_state','    ldx #0'];after=before[1:];lines[0][first:first]=before;lines[1][first:first]=after
 elif kind=='non-transfer-edit':lines[1]=[('    sec'if line=='    clc'and i>=first else line)for i,line in enumerate(lines[1])]
 elif kind=='removed-source-marker':
  at=max(i for i,line in enumerate(lines[1][:first])if'; zeropage_private_parameter_store'in line);del lines[1][at]
 changed=['\n'.join(l)+'\n'for l in lines]
 try:bind(changed,labels,maps,c)
 except(AssertionError,KeyError)as error:rows.append(dict(mutation=kind,detected=True,reason=str(error)))
 else:raise AssertionError(('invalid dead-copy premise accepted',kind))
# These source events do not consume A/NZ and must not falsely prohibit a
# genuinely dead copy. This checks the new proof is def-use based, not a pattern.
for reg in ('x','y'):
 lines=[t.splitlines()for t in texts];insert_common(lines,[f'    ; zeropage_private_local_store owner=workload_run binding=i label=workload_run_i byte=0 register={reg}']);proof=bind(['\n'.join(l)+'\n'for l in lines],labels,maps,catalog);assert proof['register_transfers']==2;positive.append(dict(source_register=reg,accepted=True))
files=[Path(__file__),n/'entry_audit.py',n/'source_liveness.py',n/'arena_addresses.py',n/'legacy_shift_audit.py',catalog_path,*[Path(str(p)+s)for p in images for s in('','.asm','.labels','.zpmap.json')]];out=w/'prototype-negative'if prototype else n/'transfer-mutations';out.mkdir(exist_ok=True)
(out/'proof.json').write_text(json.dumps(dict(status='green',prototype=prototype,mutation_cases=len(rows),positive_controls=len(positive),rows=rows,positive=positive,method='Actual original static leaf TXA/TYA dead-copy edits. Introduce virtual/physical register or flag consumers, including one-edge observations, change destinations to live X/Y, and delete a producer while restoring a reader. Exact raw grammar rejects unrelated instructions and dropped source events. Public/foreign/image/hardware roots stay guarded. Positive X/Y source events do not consume A/NZ. Every phase is independently reconstructed from retained assembly, without production value IDs.',sha256={str(f):digest(f)for f in files}),indent=2)+'\n');print(len(rows),'false dead-copy certificates rejected;',len(positive),'nonconsuming source controls accepted')
