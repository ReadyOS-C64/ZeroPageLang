"""Fresh full-hardware XOR oracles for matched static/stack and direct-static profiles."""
import json,re,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
sys.path.insert(0,str(Path(__file__).parent/'native'))
from support import pair,w,n
from readonly_alias import bind as bind_aliases
manifests=[json.loads((w/('xor-'+phase)/'xor-builds.json').read_text())+json.loads((w/('masked-'+phase)/'masked-builds.json').read_text())for phase in('before','after')];rows=[];files=[Path(__file__),n/'compare-loans.cpp',n/'compare-loans',n/'loan_audit.py']
for a,b in zip(*manifests,strict=True):
 assert(a['compiler'],a['workload'],a['source_sha256'])==(b['compiler'],b['workload'],b['source_sha256'])
 images=[Path(r['artifact'])for r in(a,b)];source=Path(a['source']);name=a['compiler'];bundle=pair(name,source,images);files+=bundle['files'];lab=bundle['labels'];m=bundle['metadata'][0];spans=bundle['spans'];frames=bundle['frames'];assignments=bundle['assignments']
 header=[*[l['benchmark']for l in lab],0,0,1 if a['workload']=='leaf'else 18,0,lab[0]['zeropage_stack_sp'],lab[0]['zeropage_stack_fp'],lab[1]['zeropage_stack_sp'],lab[1]['zeropage_stack_fp'],m['stack_base'],m['stack_capacity'],0,len(spans),len(frames)]
 text=' '.join(map(str,header))+'\n'+''.join(' '.join(map(str,s))+'\n'for s in spans)
 for f in frames:text+=' '.join(map(str,[*f[:-1],len(f[-1])]))+'\n'+''.join(' '.join(map(str,s))+'\n'for s in f[-1])
 text+=' '.join(map(str,(len(assignments['cells']),len(assignments['markers']),len(assignments['calls']),len(assignments['controls']))))+'\n'
 for c in assignments['cells']:text+=' '.join(map(str,(c['old'],c['new'],c['size'],c['kind'],c['fi'],c['si'],c['offset'],c['fp'],*map(int,c['virtual']),*map(int,c['allocated']),c['name'])))+'\n'
 for key in('markers','calls','controls'):
  for r in assignments[key]:text+=' '.join(map(str,r))+'\n'
 if assignments['reads']:text+='READS '+str(len(assignments['reads']))+'\n'+''.join(' '.join(map(str,r))+'\n'for r in assignments['reads'])
 # Static calls from an active software-stack frame allocate a two-byte
 # saved-FP link. Bind every such real call to independently parsed source
 # policies and its actual source frame; the unchanged strong engine checks
 # actual FP/SP, exact saved link value and bounds at the JSR before covering it.
 bridges=[];bridge_evidence=[]
 from parameter_inventory import record_parameters
 from legacy_shift_audit import scopes
 catalog,bridge_files=record_parameters(source,n/(name+'-bridge-types.json'));files+=bridge_files
 functions={r['name']:r for r in catalog['functions']}
 for phase,image in enumerate(images):
  lines=Path(str(image)+'.asm').read_text().splitlines();owners=scopes(lines)
  from assignments import symbols
  annotated=symbols(n/(name+f'-{phase}-annotated.prg'))
  sites=[(i,line)for i,line in enumerate(lines)if re.fullmatch(r'\s*(?:jmp|jsr|bcc|bcs|beq|bne|bmi|bpl|bvc|bvs) (\w+)\s*',line)]
  for ordinal,(order,line)in enumerate(sites):
   parts=line.strip().split()
   pc=annotated[f'zeropage_r179_control_{ordinal}']
   targets=[c[2]for c in assignments['controls']if c[0]==phase and c[1]==pc];assert len(targets)==1;target=targets[0]
   if len(parts)!=2 or parts[0]!='jsr' or parts[1]not in functions:continue
   caller=(owners[order]or'').removeprefix('function:')
   if caller not in functions or functions[caller]['policy']!='stack' or functions[parts[1]]['policy']!='static':continue
   fi=next(i for i,f in enumerate(frames)if f[0]==caller)
   assert target==lab[phase][parts[1]]and frames[fi][3+phase]>0
   bridges.append((phase,pc,fi));bridge_evidence.append(dict(phase=phase,pc=pc,caller=caller,callee=parts[1],frame_index=fi,frame_bytes=frames[fi][3+phase],exact_runtime_link_check=True))
 text+=str(len(bridges))+'\n'+''.join(' '.join(map(str,row))+'\n'for row in bridges)
 plan=n/(name+'.txt');plan.write_text(text)
 texts=[Path(str(p)+'.asm').read_text()for p in images];maps=[json.loads(Path(str(p)+'.zpmap.json').read_text())for p in images]
 from loan_audit import bind as bind_loans,graph
 certificate=bind_loans(texts,lab,maps,catalog)
 out=w/'loans';out.mkdir(exist_ok=True);labels_extra=[]
 from run_call_calibration import command_tool
 for ph in(0,1):
  raw=texts[ph].splitlines();owners=graph(texts[ph])[1];marks={}
  for k,r in enumerate(certificate['register_loans']):
   for field in (('push','pop')if ph==0 else('new_end',)):marks.setdefault(r[field],[]).append(f'r195_loan_{k}_{field}')
  return_rows=[i for i,line in enumerate(raw)if line.strip()=='rts'and owners[i]and owners[i].removeprefix('function:')in certificate['dead_y_returns']]
  for i in return_rows:marks.setdefault(i,[]).append('r195_dead_y_return_'+str(i))
  inserted=[]
  for i,line in enumerate(raw):inserted.extend(label+':'for label in marks.get(i,[]));inserted.append(line)
  asm=out/(name+f'-{ph}.asm');asm.write_text('\n'.join(inserted)+'\n');prg=asm.with_suffix('.prg');lpath=Path(str(prg)+'.labels');q=subprocess.run([str(command_tool('ZEROPAGE_64TASS','64tass','64tass')),'--m65xx','--cbm-prg','--vice-labels','-l',str(lpath),'-o',str(prg),str(asm)],capture_output=True,text=True);q.check_returncode();assert prg.read_bytes()==images[ph].read_bytes();labels_extra.append(symbols(prg));files.extend([asm,prg,lpath])
 assert lab[0]==lab[1],'Exact same byte layout required for these R195 register loans'
 sites=[(labels_extra[0][f'r195_loan_{k}_push'],labels_extra[0][f'r195_loan_{k}_pop'],labels_extra[1][f'r195_loan_{k}_new_end'])for k in range(len(certificate['register_loans']))]
 returns_old=sorted((key,value)for key,value in labels_extra[0].items()if key.startswith('r195_dead_y_return_'));returns_new=sorted((key,value)for key,value in labels_extra[1].items()if key.startswith('r195_dead_y_return_'));assert [k for k,v in returns_old]==[k for k,v in returns_new]
 complete=out/(name+'.txt');complete.write_text(text+'TEMPORARIES '+str(len(sites))+'\n'+''.join(' '.join(map(str,r))+'\n'for r in sites)+'DEAD_Y_RETURNS '+str(len(returns_old))+'\n'+''.join(str(a[1])+' '+str(b[1])+'\n'for a,b in zip(returns_old,returns_new,strict=True)))
 q=subprocess.run([str(n/'compare-loans'),*map(str,images),str(complete)],capture_output=True,text=True);log=out/(name+'.log');log.write_text(q.stdout+q.stderr);assert q.returncode==0,(name,q.returncode,q.stderr);observed=json.loads(q.stdout);assert observed['cases']==observed['binary_oracles']==69632
 rows.append(dict(profile=name,source=str(source),loans=sites,certificate=certificate,bridges=bridge_evidence,observed=observed));files.extend([plan,complete,log]);print(name,observed['cases'],observed['cycles'],'source/full hardware/register loan proof green',flush=True)
(w/'loans/proof.json').write_text(json.dumps(dict(status='green',paired_cases=sum(r['observed']['cases']for r in rows),rows=rows,method='Six actual retained/masked source profiles freshly execute every word seed/count1 plus16 edge seeds/all byte counts. Independent XOR/addition oracles, full logical parameters/source values/read points, raw A/X/P/SP and entry Y, ports, frames and hardware events/active bytes remain. Exact loan save/restore checks validate actual A/Y/SP. Only Y at independently proved all-caller-dead private RTS sites is normalized; root/final Y and all source Y consumers stay exact. Only exact certified old free hardware cells may differ after their matched pop. Ordinary writes revoke lifetime and stale reads reject. No general register or hardware-page mask.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n')
