"""Full actual-source hardware checks with exact certified temporary lifetimes."""
import json,os,re,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
from run_call_calibration import command_tool
sys.path.insert(0,'build/opt-after/round194/native');from hardware_audit import shape
w=Path('build/opt-after/round194');n=w/'native';out=w/'lifetime-sources';out.mkdir(exist_ok=True)
rows=[];files=[Path(__file__),n/'compare-lifetimes',n/'compare-lifetimes.cpp',n/'hardware_audit.py']
def labels(path):return {m[2]:int(m[1],16)for line in path.read_text().splitlines()if(m:=re.fullmatch(r'al ([0-9a-fA-F]+) \.(.+)',line))}
for variant in ('static','stack'):
 images=[w/'masked-before'/variant/'workload.prg',w/'masked-after'/variant/'workload.prg'];texts=[Path(str(p)+'.asm').read_text()for p in images];certificate=shape(*texts);lab=[];annotated=[]
 for ph in range(2):
  marks={}
  for k,t in enumerate(certificate['packets']):
   for field in (('push','pop')if ph==0 else('new_end',)):marks.setdefault(t[field],[]).append('r194_temporary_'+str(k)+'_'+field)
  lines=texts[ph].splitlines();inserted=[]
  for i,line in enumerate(lines):inserted.extend(name+':'for name in marks.get(i,[]));inserted.append(line)
  asm=out/(variant+f'-{ph}.asm');asm.write_text('\n'.join(inserted)+'\n');prg=asm.with_suffix('.prg');lpath=Path(str(prg)+'.labels')
  q=subprocess.run([str(command_tool('ZEROPAGE_64TASS','64tass','64tass')),'--m65xx','--cbm-prg','--vice-labels','-l',str(lpath),'-o',str(prg),str(asm)],capture_output=True,text=True);log=asm.with_suffix('.log');log.write_text(q.stdout+q.stderr);q.check_returncode();assert prg.read_bytes()==images[ph].read_bytes();lab.append(labels(lpath));files.extend([asm,prg,lpath,log,images[ph],Path(str(images[ph])+'.asm')])
  annotated.append(str(prg))
 sites=[dict(push=lab[0][f'r194_temporary_{k}_push'],pop=lab[0][f'r194_temporary_{k}_pop'],end=lab[1][f'r194_temporary_{k}_new_end'])for k in range(len(certificate['packets']))]
 sourceplan=n/('zeropage-masked-'+variant+'.txt');plan=out/(variant+'.txt');plan.write_text(sourceplan.read_text()+'0\nTEMPORARIES '+str(len(sites))+'\n'+''.join(f"{r['push']} {r['pop']} {r['end']}\n"for r in sites))
 q=subprocess.run([str(n/'compare-lifetimes'),*map(str,images),str(plan)],capture_output=True,text=True);log=out/(variant+'.log');log.write_text(q.stdout+q.stderr);assert q.returncode==0,(variant,q.returncode,q.stderr)
 proof=json.loads(q.stdout);assert proof['cases']==proof['binary_oracles']==69632;core=json.loads((n/('zeropage-masked-'+variant+'.log')).read_text())
 for key in ('cases','cycles','peak','software_peak','virtual_assignment_events','source_boundary_value_checks'):assert proof[key]==core[key],(variant,key)
 rows.append(dict(variant=variant,certified_sites=sites,observed=proof));files.extend([sourceplan,plan,log])
 print(variant,proof['cases'],'full hardware/source lifetime proof green',flush=True)
report=dict(status='green',paired_cases=sum(r['observed']['cases']for r in rows),rows=rows,method='Additional actual-source executions over every word seed/count1 plus16 edge seeds/all byte counts in four rotating SP contexts. Independently certified exact old PHA/PLA PCs and new logical end PCs bind through byte-identical assembler label annotation. Each old temporary must actually push/pop the saved A at the expected SP/address, with no nesting/extra operation. Every other hardware event and active byte stays exact modulo existing JSR return identities. Only the certified free cell after its matched pop may differ; next actual write clears its lifetime. Dummy JSR/RTS/PLP reads of current free SP normalize value only; actual reads of a dead cell reject. Full typed source, full-word snapshots, call/return CPU/flags, software frames, RAM and independent leaf oracle checks remain. Peddle PLA does not expose its hardware dummy read; this engine validates the actual pop and all callbacks the pinned engine exposes. No general hardware-page masking.',sha256={str(p):digest(p)for p in files})
(out/'proof.json').write_text(json.dumps(report,indent=2)+'\n')
