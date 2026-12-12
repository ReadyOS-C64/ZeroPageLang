"""Independent ordered native edit, complete data/frame and actual call binding."""
import collections,difflib,json,re,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from call_calibration_measure import labels
w=Path('build/opt-after/round239');binding=json.load(open(w/'binding-proof.json'));rows=[];files=[Path(__file__),w/'binding-proof.json']
for task in binding['rows']:
 if not task['changed']:continue
 name=task['name'];before,after=[Path(task[k])for k in('before_artifact','artifact')];assembly=[Path(str(p)+'.asm').read_text()for p in(before,after)];maps=[json.load(open(str(p)+'.zpmap.json'))for p in(before,after)];inventory=json.load(open(w/'inventory'/(name+'.json')))
 assert [(s['owner'],s['kind'],s['size']if s['kind']!='code'else None)for s in maps[0]['sections']]==[(s['owner'],s['kind'],s['size']if s['kind']!='code'else None)for s in maps[1]['sections']]
 parts=[[s.strip()for s in text.splitlines()if s.strip()and not s.strip().startswith(';')]for text in assembly];deleted=[];stores=0;loads=0
 for tag,lo,hi,alo,ahi in difflib.SequenceMatcher(a=parts[0],b=parts[1],autojunk=False).get_opcodes():
  if tag=='equal':continue
  assert tag=='delete',(name,tag)
  for instruction in parts[0][lo:hi]:
   if re.fullmatch(r'(sta|stx|sty) zeropage_stack_(sp|fp)(?:\+1)?',instruction):stores+=1
   else:assert re.fullmatch(r'ld[axy] #\$[0-9a-f]{2}',instruction),(name,instruction);loads+=1
   deleted.append(instruction)
 assert stores==loads and 2*len(deleted)==before.stat().st_size-after.stat().st_size
 calls=[]
 for phase,image,text in zip(('before','after'),(before,after),assembly):
  lines=[];targets=[]
  for raw in text.splitlines():
   if raw.strip().startswith('jsr '):lines.append('zeropage_r239_call_'+str(len(targets))+':');targets.append(raw.strip()[4:])
   lines.append(raw)
  folder=w/'call-bindings';folder.mkdir(exist_ok=True);source=folder/(name+'-'+phase+'.asm');source.write_text('\n'.join(lines)+'\n');target=folder/(name+'-'+phase+'.prg');labs=Path(str(target)+'.labels');q=subprocess.run(['../zeropage-tooling/bin/64tass','--m65xx','--cbm-prg','--vice-labels','-l',str(labs),'-o',str(target),str(source)],capture_output=True,text=True);log=Path(str(target)+'.log');log.write_text(q.stdout+q.stderr);q.check_returncode();assert target.read_bytes()==image.read_bytes();marked=labels(labs);original=labels(Path(str(image)+'.labels'));raw=image.read_bytes();current=[]
  for i,callee in enumerate(targets):
   pc=marked['zeropage_r239_call_'+str(i)];at=pc-0x801+2;assert raw[at]==0x20;address=int.from_bytes(raw[at+1:at+3],'little');assert address==(int(callee[1:],16)if callee.startswith('$')else original[callee]);current.append(dict(target=callee,pc=pc,address=address))
  calls.append(current);files.extend([source,target,labs,log])
 assert [r['target']for r in calls[0]]==[r['target']for r in calls[1]]
 rows.append(dict(name=name,source=task['source'],source_sha256=sha(task['source']),before=str(before),after=str(after),bytes_saved=before.stat().st_size-after.stat().st_size,deleted_instructions=deleted,configured_pointer_stores_removed=stores,dead_immediate_loads_removed=loads,complete_function_source_frame_plans=inventory['plans'],original_source_context_offsets=inventory['offsets'],all_data_frame_extents_exact=True,all_other_native_instructions_and_labels_ordered_exact=True,actual_calls=calls))
 files.extend([w/'inventory'/(name+'.json'),*[Path(str(p)+s)for p in(before,after)for s in('','.asm','.labels','.zpmap.json')]])
assert len(rows)==6 and [r['bytes_saved']for r in rows]==[4,4,4,4,40,24]
(w/'emission-proof.json').write_text(json.dumps(dict(status='green',rows=rows,method='Actual full CLI source/types/options/frame/context plans shared final pass bound to ordinary normal compiler. Before stage byte-exact saved R238. Independent complete ordered assembly diff permits ONLY configured SP/FP byte stores plus immediate A/X/Y loads; every other instruction, branch/label, parameter/source/HW store and data/frame extent remains. PRG shrink equals exact2B per removed NMOS ZP store and immediate load; no padding. Each actual JSR independently annotated with zero-byte labels and reassembled to byte-identical normal image; source call target sequence identical while code/data/call PCs may relocate under whole-image observer guards.',sha256={str(p):sha(p)for p in files}),indent=2)+'\n');print('six original complete native images bound:20pointer stores/20dead immediate loads,80bytes total including duplicate profiles',sum(r['configured_pointer_stores_removed']for r in rows),flush=True)
