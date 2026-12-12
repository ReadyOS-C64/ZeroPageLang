"""Fresh full-hardware XOR oracles for matched static/stack and direct-static profiles."""
import json,re,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
from support import pair,w,n
from readonly_alias import bind as bind_aliases
manifests=[json.loads((w/('xor-'+phase)/'xor-builds.json').read_text())for phase in('before','after')];rows=[];files=[Path(__file__),n/'compare-xor.cpp',n/'compare-xor',n/'build-xor-provenance.json']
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
 plan=n/(name+'.txt');plan.write_text(text);q=subprocess.run([str(n/'compare-xor'),*map(str,images),str(plan)],capture_output=True,text=True);log=n/(name+'.log');log.write_text(q.stdout+q.stderr);assert q.returncode==0,(name,q.returncode,q.stderr);observed=json.loads(q.stdout);assert observed['cases']==69632 and observed['binary_oracles']==69632 and observed['gain_range'][0]>=0
 texts=[Path(str(p)+'.asm').read_text()for p in images];maps=[json.loads(Path(str(p)+'.zpmap.json').read_text())for p in images];catalog_path=n/(name+'-parameters.json');catalog=json.loads(catalog_path.read_text())if catalog_path.exists()else None;certificate=bind_aliases(texts,lab,maps,catalog)
 if name.endswith('stack'):assert images[0].read_bytes()==images[1].read_bytes()and not certificate['aliases']
 else:assert certificate['proof']['coalesced_parameters']==1 and certificate['proof']['redirected_reads']==(1 if name=='zeropage-xor-static'else 2) and max(r['stack']['relative_depth_peak']for r in certificate['aliases']if not r['existing'])>0
 rows.append(dict(profile=name,bridges=bridge_evidence,source=str(source),prg_bytes=[p.stat().st_size for p in images],certificate=certificate['proof'],stack_windows=[r['stack']for r in certificate['aliases']],observed=observed));files+=[plan,log];print(name,observed,flush=True)
files.extend(w/('xor-'+phase)/name for phase in('before','after')for name in('xor-builds.json','xor-measurements.json'))
(n/'xor-proof.json').write_text(json.dumps(dict(status='green',paired_cases=sum(r['observed']['cases']for r in rows),rows=rows,method='Each of three new source profiles exhausts every word seed at count1, plus16 edge seeds at every byte count. Independent native low/high-byte/carry recurrence checks the XOR computation. Exact raw CPU/call/source snapshot/read events, ordinary RAM and every hardware byte/ordered hardware-stack bus event checked by the R188 strong engine. Both calling conventions are freshly executed; the static shared-core and direct multi-argument profiles exercise actual LDA/LDX alias reads and unchanged balanced PHA/PLA operations. The new source baseline is R188, separate from older14 profiles.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n')
