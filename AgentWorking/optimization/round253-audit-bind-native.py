"""Independent full-assembly/PRG edit and actual source call-site binding."""
import json,re,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from call_calibration_measure import labels
from run_call_calibration import sha
w=Path('build/opt-after/round253');inv=json.loads((w/'source-inventory.json').read_text());rows=[];files=[Path(__file__),w/'source-inventory.json']
for task in inv['rows']:
 texts=[Path(task[p]+'.asm').read_text()for p in ('before','after')];packet='    lda $c806\n    sta $c80d\n    lda $c807\n    sta $c80e\n';reduced='    sta $c80d\n    txa\n    sta $c80e\n';assert texts[0].count(packet)==1 and texts[0].replace(packet,reduced)==texts[1]
 name=task['name'];folder=w/'call-bindings';folder.mkdir(exist_ok=True);expected=folder/(name+'-expected.asm');expected.write_text(texts[0].replace(packet,reduced));image=folder/(name+'-expected.prg');q=subprocess.run(['../zeropage-tooling/bin/64tass','--m65xx','--cbm-prg','-o',str(image),str(expected)],capture_output=True,text=True);Path(str(image)+'.log').write_text(q.stdout+q.stderr);q.check_returncode();assert image.read_bytes()==Path(task['after']).read_bytes()and Path(task['before']).stat().st_size-Path(task['after']).stat().st_size==5
 calls=[]
 for phase,text in zip(('before','after'),texts,strict=True):
  lines=[];targets=[]
  for raw in text.splitlines():
   m=re.fullmatch(r'    jsr (\w+)',raw)
   if m:lines.append('zeropage_r253_call_'+str(len(targets))+':');targets.append(m[1])
   lines.append(raw)
  src=folder/(name+'-'+phase+'.asm');src.write_text('\n'.join(lines)+'\n');marked=folder/(name+'-'+phase+'.prg');labs=Path(str(marked)+'.labels');q=subprocess.run(['../zeropage-tooling/bin/64tass','--m65xx','--cbm-prg','--vice-labels','-l',str(labs),'-o',str(marked),str(src)],capture_output=True,text=True);Path(str(marked)+'.log').write_text(q.stdout+q.stderr);q.check_returncode();assert marked.read_bytes()==Path(task[phase]).read_bytes();addresses=labels(labs);original=labels(Path(task[phase]+'.labels'));raw=marked.read_bytes();bound=[]
  for i,target in enumerate(targets):
   pc=addresses['zeropage_r253_call_'+str(i)];at=pc-0x801+2;assert raw[at]==0x20 and int.from_bytes(raw[at+1:at+3],'little')==original[target];bound.append(dict(pc=pc,id=i+1,address=original[target],target=target))
  calls.append(bound);files.extend([src,marked,labs,Path(str(marked)+'.log')])
 assert [r['target']for r in calls[0]]==[r['target']for r in calls[1]]
 maps=[json.loads(Path(task[p]+'.zpmap.json').read_text())for p in ('before','after')];assert [(s['owner'],s['kind'])for s in maps[0]['sections']]==[(s['owner'],s['kind'])for s in maps[1]['sections']]
 for a,b in zip(maps[0]['sections'],maps[1]['sections'],strict=True):
  if a['kind']!='code':assert a['size']==b['size']and a['labels']==b['labels']
 rows.append(dict(task,actual_calls=calls,owner='workload_run',helper='workload_update',count='workload_run_count',loaded_bytes_saved=5,entire_final_PRG_reconstructed=True,all_source_data_object_sizes_and_labels_preserved=True));files.extend([expected,image,Path(str(image)+'.log'),*[Path(task[p]+s)for p in ('before','after')for s in ('','.asm','.labels','.zpmap.json')]])
(w/'emission-proof.json').write_text(json.dumps(dict(status='green',rows=rows,method='Complete original actual CLI inventory/source types and final emission. Exact independent two-load edit on full old assembly equals full new assembly; reassembly independently reconstructs entire final PRG, five loaded bytes saved. Every actual real JSR is separately annotated and reassembled byte-identically, then PC/opcode/target and identical static source-call order bound per phase. Data object sizes/labels retained; actual native execution/calling state checked separately.',sha256={str(p):sha(p)for p in files}),indent=2)+'\n');print('Full actual source/PRG edit and JSR bindings green',len(rows),flush=True)
