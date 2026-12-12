"""Actual typed byte/source/hardware proof for two changed prototype profiles."""
import json,re,subprocess,sys
from pathlib import Path
from certify import certify
from alias_shape import PARAM
sys.path.insert(0,'scripts');from optimization_report import digest
sys.path.insert(0,'build/opt-after/round201/proof');from bind import assemble,instruction,BEGIN,END
sys.path.insert(0,'build/opt-after/round200/bisim');from source_inventory import record_parameters
w=Path('build/opt-after/round203');out=w/'proof';rows=[];files=[Path(__file__),out/'certify.py',out/'alias_shape.py',out/'compare.cpp',out/'compare',out/'build.log',out/'ast-evidence.json'];asts=json.loads((out/'ast-evidence.json').read_text());base=w/'byte-baseline'
for group in('byte-builds.json','comparison-builds.json'):
 old=json.loads((base/group).read_text());new=json.loads((w/'byte-canonical'/group).read_text())
 for a,b in zip(old,new,strict=True):
  images=[Path(d['artifact'])for d in(a,b)]
  if images[0].read_bytes()==images[1].read_bytes():continue
  name=a['workload'];folder=out/name;folder.mkdir(exist_ok=True);texts=[Path(str(p)+'.asm').read_text()for p in images];asm=[assemble('phase-'+str(ph),text,images[ph],folder)for ph,text in enumerate(texts)];labs=[s['labels']for s in asm];maps=[json.loads(Path(str(p)+'.zpmap.json').read_text())for p in images];bounds=(min(m['prg']['load']for m in maps),max(m['prg']['load']+m['prg']['bytes']-2 for m in maps));catalog,extra=record_parameters(Path(a['source']),folder/'types.json',compiler=w/'zp64c-prototype',bounds=bounds);files+=extra;raw=json.loads(Path(next(r['ast']for r in asts['rows']if r['profile']==name)).read_text());cert=certify(texts,labs,maps,catalog,raw);edit=cert['edit'];fresh=edit['fresh'];roots={c['label']:c for c in catalog['cells']};pubs=[{re.search(r'\blabel=(\w+)',line)[1]for line in s['lines']if line.strip().startswith('; zeropage_private_')}for s in asm];cells=[];indices={}
  for c in catalog['cells']:
   if c['width']not in(1,2)or(c['label']not in pubs[0]|pubs[1]and not any(c['label']in lab for lab in labs)):continue
   addresses=[lab.get(c['label'],0)for lab in labs];allocated=list(map(bool,addresses));virtual=[c['label']in p for p in pubs]
   if allocated[0]!=allocated[1]:assert allocated==[True,False]and c['label']in fresh and c['width']==fresh[c['label']]['width']
   indices[c['label']]=len(cells);cells.append(dict(name=c['label'],addresses=addresses,width=c['width'],allocated=allocated,virtual=virtual))
  spans=[]
  for x,y in zip(maps[0]['sections'],maps[1]['sections'],strict=True):
   if x['kind']=='code':continue
   assert(x['kind'],x['owner'])==(y['kind'],y['owner']);removed=sorted([(labs[0][label],label)for label in fresh if label in x['labels']]);assert y['size']==x['size']-sum(fresh[label]['width']for address,label in removed)and y['labels']==[n for n in x['labels']if n not in fresh]
   if not x['size']:continue
   cursor=x['start'];target=y['start']or 0
   for address,label in removed:
    width=fresh[label]['width']
    assert cursor<=address and address+width<=x['end'];length=address-cursor
    if length:assert y['size'];spans.append((cursor,target,length));target+=length
    cursor=address+width
   if cursor<x['end']:assert y['size'];length=x['end']-cursor;spans.append((cursor,target,length));target+=length
   if y['size']:assert target==y['end']
  overrides=[{},{}]
  for label,r in fresh.items():
   for oi,ni,byte in r['reads']:overrides[0][oi]=overrides[1][ni]=(indices[label],byte)
  markers=[];logical=[];controls=[];reads=[]
  for ph,s in enumerate(asm):
   ls,lab,pc=s['lines'],s['labels'],s['pc'];addresses={c['addresses'][ph]+byte:(ci,byte)for ci,c in enumerate(cells)if c['allocated'][ph]for byte in range(c['width'])};assert len(addresses)==sum(c['width']for c in cells if c['allocated'][ph]);targets={line.strip()[:-1]:i for i,line in enumerate(ls)if re.fullmatch(r'\w+:',line.strip())};lid=0
   for i,line in enumerate(ls):
    text=line.strip()
    if text.startswith('; zeropage_private_'):
     fields=dict(t.split('=')for t in text.split()[2:]);c=roots[fields['label']];assert(c['owner'],c['binding'])==(fields['owner'],fields['binding']);assert int(fields['byte'])<c['width'];markers.append((ph,pc(i),indices[fields['label']],int(fields['byte']),'axy'.index(fields['register']),i))
    if BEGIN.fullmatch(text)or END.fullmatch(text):logical.append((ph,pc(i),i,lid));lid+=1
    inst=instruction(line)
    if not inst:continue
    op,arg=inst
    if op in('jsr','jmp','bcc','bcs','beq','bne','bmi','bpl','bvc','bvs'):assert arg in targets;controls.append((ph,pc(i),lab[arg],targets[arg]))
    if op not in('lda','ldx','ldy','adc','sbc','and','ora','eor','cmp','cpx','cpy','bit','inc','dec','asl','lsr','rol','ror'):continue
    m=re.fullmatch(r'(\w+)(?:\+(\d+))?',arg)
    if not m or m[1]not in lab:continue
    address=lab[m[1]]+int(m[2]or 0)
    if i in overrides[ph]:ci,byte=overrides[ph][i]
    elif address in addresses:ci,byte=addresses[address]
    else:continue
    reads.append((ph,pc(i),ci,byte,address))
  calls=sorted(set(re.findall(r'^\s*jsr (\w+)\s*$',texts[0],re.M)));assert calls==sorted(set(re.findall(r'^\s*jsr (\w+)\s*$',texts[1],re.M)));targets=[(labs[0][n],labs[1][n],n)for n in calls];mode={'byte_branch':20,'byte_nested':21,'byte_compare':22}[a['workload']]
  text=' '.join(map(str,[labs[0]['benchmark'],labs[1]['benchmark'],0,0,mode,0,0,0,0,0,0,0,0,len(spans),0]))+'\n'+''.join(' '.join(map(str,r))+'\n'for r in spans);text+=' '.join(map(str,[len(cells),len(markers),len(targets),len(controls)]))+'\n'
  for c in cells:text+=' '.join(map(str,[*c['addresses'],c['width'],0,0,0,0,0,*map(int,c['virtual']),*map(int,c['allocated']),c['name']]))+'\n'
  for data in(markers,targets,controls):text+=''.join(' '.join(map(str,r))+'\n'for r in data)
  text+='READS '+str(len(reads))+'\n'+''.join(' '.join(map(str,r))+'\n'for r in reads)+'0\nGREADS 0\nLBOUND '+str(len(logical))+'\n'+''.join(' '.join(map(str,r))+'\n'for r in logical);plan=folder/'plan.txt';plan.write_text(text);q=subprocess.run([str(out/'compare'),*map(str,images),str(plan)],capture_output=True,text=True);log=folder/'run.log';log.write_text(q.stdout+q.stderr);q.check_returncode();observed=json.loads(q.stdout);assert observed['cases']==69632;cert.update(cells=cells,markers=markers,logical_boundaries=logical,reads=reads,images=list(map(str,images)),source=a['source']);report=folder/'certificate.json';report.write_text(json.dumps(cert,indent=2)+'\n');rows.append(dict(profile=name,compiler_before_sha256=a['compiler_sha256'],compiler_after_sha256=b['compiler_sha256'],observed=observed,new_aliases=list(fresh),reclaimed_bytes=sum(r['width']for r in fresh.values()),certificate=str(report)));files.extend([plan,log,report,Path(a['source']),*[Path(str(p)+ext)for p in images for ext in('','.asm','.labels','.zpmap.json')]])
  for s in asm:files+=s['files']
  print(name,observed,'aliases',list(fresh),flush=True)
assert len(rows)==3
(out/'source-proof.json').write_text(json.dumps(dict(status='green',fresh_source_pairs=sum(r['observed']['cases']for r in rows),rows=rows,method='Independent raw-AST scalar effect closure, exact alias edits, object/byte reference closure, closed CFG/immutable caller words and typed acyclic alias chains. Actual old formal reads and new physical root reads bind the same complete logical formal; full allocated/virtual masks and ordered actual source publications/logical word snapshots retain complete declared byte/word values. Raw physical call/return/root CPU/SP, all hardware events, mapped ordinary RAM and separate byte branch/nested and unsigned/signed/boolean comparison-mask integer oracles remain. Every seed/selector byte pair at count1 plus16 packed edges/all counts (comparison mode ignores count but varies CPU contexts), D-clear, four rotating SPs. No CPU supplied from shadows or register/hardware masks.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n')
