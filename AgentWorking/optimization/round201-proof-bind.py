"""Independent staged def/use and assembler-owned source/read certificates."""
import json,re,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
sys.path.insert(0,'build/opt-after/round198/native');import dead_audit,reload_audit
sys.path.insert(0,'build/opt-after/round200/bisim');from audit import contexts,instruction,labels,BEGIN,END
from source_inventory import record_parameters
w=Path('build/opt-after/round201');out=w/'proof'

def assemble(name,text,expected=None,folder=out):
 out=folder;out.mkdir(parents=True,exist_ok=True);lines=text.splitlines();current=None;sections=[];added=[]
 for i,line in enumerate(lines):
  added.append(f'zeropage_r201_line_{i}:\n');added.append(line+'\n')
  if m:=re.fullmatch(r'; zeropage_section_begin owner=(\S+) kind=(\S+)(?: .*)?',line.strip()):assert current is None;current=dict(owner=m[1],kind=m[2],first=i+1)
  elif line.strip().startswith('; zeropage_section_end '):
   assert current is not None;current['last']=i;sections.append(current);current=None
 assert current is None
 asm=out/(name+'.asm');asm.write_text(''.join(added));prg=asm.with_suffix('.prg');q=subprocess.run(['../zeropage-tooling/bin/64tass','--m65xx','--cbm-prg','--vice-labels','-l',str(prg)+'.labels','-o',str(prg),str(asm)],capture_output=True,text=True);log=asm.with_suffix('.log');log.write_text(q.stdout+q.stderr);q.check_returncode()
 if expected is not None:assert prg.read_bytes()==Path(expected).read_bytes()
 lab=labels(prg);pc=lambda i:lab['zeropage_r201_line_'+str(i)]
 inventory=dict(prg=dict(load=int.from_bytes(prg.read_bytes()[:2],'little'),bytes=prg.stat().st_size),sections=[dict(owner=s['owner'],kind=s['kind'],start=pc(s['first']),end=pc(s['last']),size=pc(s['last'])-pc(s['first']),labels=[line.strip()[:-1]for line in lines[s['first']:s['last']]if re.fullmatch(r'\w+:',line.strip())])for s in sections])
 path=out/(name+'-sections.json');path.write_text(json.dumps(dict(method='Independent real assembler section boundary anchors; not a compiler .zpmap',**inventory),indent=2)+'\n')
 return dict(lines=lines,labels=lab,pc=pc,inventory=inventory,files=[asm,prg,Path(str(prg)+'.labels'),log,path])

def bind(source,images,middle,*,folder=out,entry="benchmark",mode=2):
 out=folder;out.mkdir(parents=True,exist_ok=True);texts=[Path(str(p)+'.asm').read_text()for p in images];mid=Path(middle).read_text();contexts(texts[0].splitlines());contexts(mid.splitlines());contexts(texts[1].splitlines());assembled=[assemble('old',texts[0],images[0],out),assemble('middle',mid,folder=out),assemble('new',texts[1],images[1],out)];maps=[json.loads(Path(str(p)+'.zpmap.json').read_text())for p in images];labs=[a['labels']for a in(assembled[0],assembled[2])]
 bounds=(min(m['prg']['load']for m in maps),max(m['prg']['load']+m['prg']['bytes']-2 for m in maps));catalog,files=record_parameters(source,out/'source-types.json',compiler=w/'zp64c-after',bounds=bounds);assert catalog['closed_program']and catalog['image_unobserved']and catalog['stack_unobserved']and all(f['policy']=='static'for f in catalog['functions'])
 dead=dead_audit.bind((texts[0],mid),(assembled[0]['labels'],assembled[1]['labels']),(maps[0],assembled[1]['inventory']),catalog);d=dead_audit.shape(texts[0],mid);reload=reload_audit.bind((mid,texts[1]),(assembled[1]['labels'],labs[1]),(assembled[1]['inventory'],maps[1]),catalog);rr=reload_audit.shape(mid,texts[1]);inverse={j:i for i,j in d['mapping'].items()};mapping={i:rr['mapping'][j]for i,j in d['mapping'].items()if j in rr['mapping']};deleted={r['old_line']for r in d['drops']}|{inverse[r['old_line']]for r in rr['drops']}
 assert set(mapping)|deleted==set(range(len(texts[0].splitlines())))
 for oi,ni in mapping.items():assert texts[0].splitlines()[oi].strip()==texts[1].splitlines()[ni].strip()
 cells=[];roots={c['label']:c for c in catalog['cells']};pubs={re.search(r'\blabel=(\w+)',line)[1]for line in assembled[0]['lines']if line.strip().startswith('; zeropage_private_')};indices={}
 for c in catalog['cells']:
  if c['width']not in(1,2)or(c['label']not in pubs and not any(c['label']in lab for lab in labs)):continue
  addrs=[lab.get(c['label'],0)for lab in labs];assert bool(addrs[0])==bool(addrs[1]);indices[c['label']]=len(cells);cells.append(dict(name=c['label'],oldAddress=addrs[0],newAddress=addrs[1],size=c['width'],virtual=c['label']in pubs,allocated=bool(addrs[0])))
 markers=[];logical=[];controls=[];reads=[]
 for phase,asm in enumerate((assembled[0],assembled[2])):
  lines,lab,pc=asm['lines'],asm['labels'],asm['pc'];label_lines={line.strip()[:-1]:i for i,line in enumerate(lines)if re.fullmatch(r'\w+:',line.strip())};logical_id=0
  addresses={c['oldAddress'if phase==0 else'newAddress']+b:(ci,b)for ci,c in enumerate(cells)if c['allocated']for b in range(c['size'])};assert len(addresses)==sum(c['size']for c in cells if c['allocated'])
  for i,line in enumerate(lines):
   text=line.strip()
   if text.startswith('; zeropage_private_'):
    fields=dict(token.split('=')for token in text.split()[2:]);c=roots[fields['label']];assert(c['owner'],c['binding'])==(fields['owner'],fields['binding']);assert int(fields['byte'])<c['width'];markers.append((phase,pc(i),indices[fields['label']],int(fields['byte']),'axy'.index(fields['register']),i))
   if BEGIN.fullmatch(text)or END.fullmatch(text):logical.append((phase,pc(i),i,logical_id));logical_id+=1
   inst=instruction(line)
   if not inst:continue
   op,arg=inst
   if op in('jsr','jmp','bcc','bcs','beq','bne','bmi','bpl','bvc','bvs'):assert arg in label_lines;controls.append((phase,pc(i),lab[arg],label_lines[arg]))
   if op not in('lda','ldx','ldy','adc','sbc','and','ora','eor','cmp','cpx','cpy','bit','inc','dec','asl','lsr','rol','ror'):continue
   if m:=re.fullmatch(r'(\w+)(?:\+(\d+))?',arg):
    if m[1]in lab:
     address=lab[m[1]]+int(m[2]or 0)
     if address in addresses:ci,b=addresses[address];reads.append((phase,pc(i),ci,b,address))
 spans=[]
 for a,b in zip(maps[0]['sections'],maps[1]['sections'],strict=True):
  if a['kind']=='code':continue
  assert(a['owner'],a['kind'],a['size'],a['labels'])==(b['owner'],b['kind'],b['size'],b['labels'])
  if a['size']:spans.append((a['start'],b['start'],a['size']))
 # The removed old read is represented by a real new CPU register checked
 # against the real owned byte and its complete typed source binding.
 register_reads=[]
 for r in reload['reloads']:
  address=r['addresses'][1];matches=[(ci,b)for ci,c in enumerate(cells)if c['allocated']for b in range(c['size'])if c['newAddress']+b==address];assert len(matches)==1;ci,b=matches[0];register_reads.append((assembled[2]['pc'](r['new_line']),address,r['register'],ci,b))
 calls=sorted(set(re.findall(r'^\s*jsr (\w+)\s*$',texts[0],re.M)));assert calls==sorted(set(re.findall(r'^\s*jsr (\w+)\s*$',texts[1],re.M)));targets=[(labs[0][name],labs[1][name],name)for name in calls]
 text=' '.join(map(str,[labs[0][entry],labs[1][entry],0,0,mode,0,0,0,0,0,0,0,0,len(spans),0]))+'\n'+''.join(' '.join(map(str,s))+'\n'for s in spans)
 text+=' '.join(map(str,[len(cells),len(markers),len(targets),len(controls)]))+'\n'
 for c in cells:text+=' '.join(map(str,[c['oldAddress'],c['newAddress'],c['size'],0,0,0,0,0,int(c['virtual']),int(c['virtual']),int(c['allocated']),int(c['allocated']),c['name']]))+'\n'
 for rows in(markers,targets,controls):text+=''.join(' '.join(map(str,row))+'\n'for row in rows)
 text+='READS '+str(len(reads))+'\n'+''.join(' '.join(map(str,row))+'\n'for row in reads)+'0\nGREADS '+str(len(register_reads))+'\n'+''.join(' '.join(map(str,row))+'\n'for row in register_reads)+'LBOUND '+str(len(logical))+'\n'+''.join(' '.join(map(str,row))+'\n'for row in logical)
 plan=out/'nested.txt';plan.write_text(text);report=out/'certificate.json';report.write_text(json.dumps(dict(source=str(source),images=list(map(str,images)),middle=str(middle),pure_deletions=d['drops'],owned_reloads=reload['reloads'],cells=cells,markers=markers,logical_boundaries=logical,actual_register_reads=register_reads,source_allocation_unchanged=True,whole_text_except_certified_deletions=True,independent_staged_flags_and_value_facts=True),indent=2)+'\n');files.extend([Path(__file__),Path(middle),plan,report,Path(dead_audit.__file__),Path(reload_audit.__file__),*map(Path,images)])
 for a in assembled:files+=a['files']
 return files
