"""Recheck all changed byte formals and actual JSR bytes, independently."""
import json,os,runpy,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
sys.path.insert(0,'build/opt-after/round191/native');from assignments import symbols
w=Path('build/opt-after/round191');out=w/'real-closure';out.mkdir(exist_ok=True);driver=w/'native/real-parameter-tests.py';namespace=runpy.run_path(str(driver.resolve()));certificate=namespace['certificate'];rows=[];files=[Path(__file__),driver,w/'native/real-parameter-tests/proof.json'];jobs=[]
for profile,manifests in [('primary',[Path('build/opt-after/round190/calls/zeropage-builds.json'),w/'calls/zeropage-builds.json']),('default',[w/'controls-before-builds.json',w/'controls-after-builds.json'])]:
 builds=[json.loads(p.read_text())for p in manifests];files+=manifests
 pair=[next(r for r in b if r['compiler'].endswith('static')and r['workload']=='branch')for b in builds]
 jobs.append((profile,[Path(r['artifact'])for r in pair],w/'native'/(profile+'-'+pair[0]['compiler']+'-branch-parameters.json')))
before=json.loads((w/'corpus-before.json').read_text());after=json.loads((w/'corpus-after.json').read_text());contracts=json.loads((w/'corpus-contracts.json').read_text());changes=json.loads((w/'corpus-changes.json').read_text())
for source in changes:
 catalogs=[]
 for file in contracts[source]['parameter_evidence']:
  p=Path(file)
  if p.suffix=='.json':
   r=json.loads(p.read_text())
   if 'functions'in r and 'parameters'in r:catalogs.append(p)
 assert len(catalogs)==1;jobs.append((Path(source).stem,[Path(r[source]['artifact'])for r in(before,after)],catalogs[0]))
for name,images,catfile in jobs:
 print('checking',name,flush=True)
 texts=[Path(str(p)+'.asm').read_text()for p in images];labs=[symbols(p)for p in images];maps=[json.loads(Path(str(p)+'.zpmap.json').read_text())for p in images];catalog=json.loads(catfile.read_text());cert=certificate(texts,labs,maps,catalog);bindings=[];files.append(catfile)
 for phase in(0,1):
  points={s['line']:s for s in cert['real_sites']if s['phase']==phase};lines=[]
  for i,line in enumerate(texts[phase].splitlines()):
   if i in points:lines.append(f'zeropage_r191_actual_jsr_{i}:')
   lines.append(line)
  asm=out/(name+'-'+str(phase)+'.asm');asm.write_text('\n'.join(lines)+'\n');prg=asm.with_suffix('.prg');log=asm.with_suffix('.log');q=subprocess.run([str(Path('../zeropage-tooling/bin/64tass').resolve()),'--m65xx','--cbm-prg','--vice-labels','-l',str(prg)+'.labels','-o',str(prg),str(asm)],capture_output=True,text=True);log.write_text(q.stdout+q.stderr);q.check_returncode();data=prg.read_bytes();assert data==images[phase].read_bytes();labels=symbols(prg);origin=int.from_bytes(data[:2],'little')
  for index,site in points.items():
   pc=labels[f'zeropage_r191_actual_jsr_{index}'];offset=pc-origin+2;assert data[offset]==0x20 and int.from_bytes(data[offset+1:offset+3],'little')==labs[phase][site['owner']]
   bindings.append(dict(**site,pc=pc,opcode=0x20,operand=labs[phase][site['owner']],byte_identical_assembly=True))
  files.extend([asm,prg,Path(str(prg)+'.labels'),log,*[Path(str(images[phase])+s)for s in('','.asm','.labels','.zpmap.json')]])
 rows.append(dict(name=name,parameters=cert['proof']['real_call_parameters'],bindings=bindings,global_reference_closure=True,all_indexed_intervals_disjoint_from_entire_formal_frame=True,indirect_literal_addresses_and_possible_wrong_pages_disjoint=True))
(out/'proof.json').write_text(json.dumps(dict(status='green',paired_programs=len(rows),paired_parameters=sum(r['parameters']for r in rows),rows=rows,method='Supplemental full address/reference closure and actual JSR opcode/target binding on every changed primary/default/corpus program. Independent complete-source declaration and privacy/type certificates precede exact numeric/symbolic direct audit and full8-bit indexed interval disjointness; indirect literals are interpreted from actual main/calls and possible wrong-page reads are included; unbounded aliases reject. Test labels reassemble byte-identically in both phases.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n');print(len(rows),'programs;',sum(r['parameters']for r in rows),'real byte parameters; address closure and actual JSR bytes verified')
