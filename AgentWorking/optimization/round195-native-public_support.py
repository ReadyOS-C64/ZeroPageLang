import json,re,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts')
from optimization_report import digest
from protocol_identity import assert_identity
from public_frame_metadata import record_layout
from assignments import prepare
w=Path('build/opt-after/round195');n=w/'native'
def labels(p):
 result={m[2]:int(m[1],16)for line in Path(str(p)+'.labels').read_text().splitlines()if(m:=re.fullmatch(r'al ([0-9a-fA-F]+) \.(.+)',line))}
 for symbol in('zeropage_stack_sp','zeropage_stack_fp'):
  m=re.search(r'(?m)^'+symbol+r' = \$([0-9a-fA-F]+)$',Path(str(p)+'.asm').read_text());result[symbol]=int(m[1],16)if m else 0
 return result

def pair(name,source,images):
 pair_id=name
 lab=[labels(p)for p in images];metadata=[];files=[Path(source),Path(__file__),n/'public_frame_metadata.py',Path('src/codegen/tass64/frame_layout.zig'),w/'frame_layout-before.zig',Path('src/codegen/tass64/placement_domains.zig')]
 for phase in ('before','after'):
  path=n/(name+'-'+phase+'-layouts.json')
  if phase=='after' and (w/'frame_layout-before.zig').read_bytes()==Path('src/codegen/tass64/frame_layout.zig').read_bytes():
   # The only phase-specific dependency in this independent AST inventory is
   # FrameLayout. Equal planner source and identical common inputs/imports
   # make the already executed before inventory the same after fact. Record
   # this explicitly; do not fabricate an after generator execution/log.
   previous=n/(name+'-before-layouts.json');path.write_bytes(previous.read_bytes());metadata.append(json.loads(path.read_text()));equivalence=path.with_suffix('.equivalence.json')
   equivalence.write_text(json.dumps(dict(method='identical phase planner sources and identical source/common inventory inputs; one actual independent AST inventory execution',source=str(source),source_sha256=digest(source),planner=str(Path('src/codegen/tass64/frame_layout.zig')),planner_sha256=digest(Path('src/codegen/tass64/frame_layout.zig')),before_planner_sha256=digest(w/'frame_layout-before.zig'),before_json=str(previous),before_json_sha256=digest(previous),after_json_sha256=digest(path),executed_generator=str(previous.with_suffix('.generator.zig')),executed_generator_sha256=digest(previous.with_suffix('.generator.zig'))),indent=2)+'\n');files.extend((path,equivalence))
  else:
   metadata.append(record_layout(source,path,phase));files += [path,path.with_suffix('.generator.zig'),path.with_suffix('.generator.log')]
 for k in ('stack_base','stack_capacity','zp_sp','zp_fp'):assert metadata[0][k]==metadata[1][k]
 maps=[]
 for p in images:
  maps.append(json.loads(Path(str(p)+'.zpmap.json').read_text()));files.extend(Path(str(p)+s)for s in('','.asm','.labels','.zpmap.json'))
 frames=[];selected={}
 for a,b in zip(metadata[0]['frames'],metadata[1]['frames'],strict=True):
  name=a['name'];assert name==b['name']and a['return_width']==b['return_width']and b['size']<=a['size']
  if name not in lab[0]or name not in lab[1]:assert name not in lab[0]and name not in lab[1];continue
  slots=[];old={s['name']:s for s in a['slots']};new={s['name']:s for s in b['slots']}
  for slot in dict.fromkeys([*old,*new]):
   x,y=old.get(slot),new.get(slot)
   if x is None or y is None:assert slot=='zeropage_math_tmp'and x is not None and y is None
   if x and y:assert x['kind']==y['kind']and y['size']<=x['size']
   kind=(x or y)['kind'];source_cell=kind!='compiler_scratch'
   if source_cell:assert x and y and x['size']==y['size']
   slots.append((slot,1 if kind=='param'else 2 if source_cell else 0,x['offset']if x else 0,y['offset']if y else 0,x['size']if x else 0,y['size']if y else 0))
  if a['size']!=b['size']:
   assert metadata[1]['private_frames_and_image']and metadata[1]['physical_stack_unobserved'];selected[name]=[a['size'],b['size']]
  frames.append((name,lab[0][name],lab[1][name],a['size'],b['size'],a['return_width'],slots))
 for l in lab:assert l['zeropage_stack_sp']==metadata[0]['zp_sp']and l['zeropage_stack_fp']==metadata[0]['zp_fp']
 assignments=prepare(pair_id,images,lab,metadata,maps,n,frames,source=source);files+=assignments['files']
 def sections(m):return [x for x in m['sections'] if x['kind'] in('static_frame','scratch','data','bss','return_slot')]
 spans=[]
 for old,new in zip(sections(maps[0]),sections(maps[1]),strict=True):
  assert(old['kind'],old['owner'])==(new['kind'],new['owner'])
  removed=[c for c in assignments['cells'] if not c['kind'] and c['allocated']==[True,False] and old['kind']=='static_frame' and old['owner']=='function:'+c['owner']]
  expected_labels=[label for label in old['labels'] if label not in {c['name'] for c in removed}];assert new['labels']==expected_labels
  assert old['size']-new['size']==sum(c['size'] for c in removed)
  if not old['size']:assert not new['size'];continue
  cursor=old['start'];target=new['start'] or 0
  for c in sorted(removed,key=lambda c:c['old']):
   assert cursor<=c['old'] and c['old']+c['size']<=old['end'];length=c['old']-cursor
   if length:spans.append((cursor,target,length));target+=length
   cursor=c['old']+c['size']
  if cursor<old['end']:spans.append((cursor,target,old['end']-cursor));target+=old['end']-cursor
  if new['size']:assert target==new['end']

 # Only actual typed stack-to-static source calls with the full canonical
 # push/pop packet own a temporary two-byte saved-FP link.
 bridges=[]
 static={f['name']:f['return_width'] for f in metadata[0]['static_functions']};assert metadata[0]['static_functions']==metadata[1]['static_functions']
 owners={f[0]:i for i,f in enumerate(frames)}
 push=['ldy #$00','lda zeropage_stack_fp','sta (zeropage_stack_sp),y','iny','lda zeropage_stack_fp+1','sta (zeropage_stack_sp),y','clc','lda zeropage_stack_sp','adc #$02','sta zeropage_stack_sp','lda zeropage_stack_sp+1','adc #0','sta zeropage_stack_sp+1']
 pop=['sec','lda zeropage_stack_sp','sbc #$02','sta zeropage_stack_sp','lda zeropage_stack_sp+1','sbc #0','sta zeropage_stack_sp+1','ldy #$00','lda (zeropage_stack_sp),y','sta zeropage_stack_fp','iny','lda (zeropage_stack_sp),y','sta zeropage_stack_fp+1']
 for phase,image in enumerate(images):
  # Build per-owner instruction streams independently of optimizer comments.
  text=Path(str(image)+'.asm').read_text().splitlines();owner=None;streams={}
  controls={order:i for i,(order,line) in enumerate((o,l) for o,l in enumerate(text) if re.fullmatch(r'\s*(?:jmp|jsr|bcc|bcs|beq|bne|bmi|bpl|bvc|bvs) (\w+)\s*',l))}
  from assignments import symbols
  annotated_labels=symbols(n/(pair_id+f'-{phase}-annotated.prg'))
  for order,line in enumerate(text):
   if m:=re.fullmatch(r'; zeropage_section_begin owner=function:(\w+) kind=code(?: .*)?',line.strip()):owner=m[1];streams[owner]=[];continue
   if line.strip().startswith('; zeropage_section_end '):owner=None;continue
   if owner in owners and re.match(r'^[a-z]{3}(?:\s|$)',line.strip()):streams[owner].append((order,line.strip()))
  for owner,ops in streams.items():
   if owner not in owners:continue
   for j,(order,op) in enumerate(ops):
    if not(m:=re.fullmatch(r'jsr (\w+)',op)) or m[1] not in static:continue
    assert [v for _,v in ops[max(0,j-13):j]]==push
    width=static[m[1]];stores=['sta zeropage_stack_ret_lo']+(['stx zeropage_stack_ret_hi'] if width==2 else[]) if width else[]
    assert [v for _,v in ops[j+1:j+1+len(stores)+len(pop)]]==stores+pop
    assert not any(re.fullmatch(r'\w+:',l.strip()) for l in text[ops[j-13][0]:order])
    pc=annotated_labels[f'zeropage_r179_control_{controls[order]}']
    assert any(row[0]==phase and row[1]==pc and row[2]==lab[phase][m[1]] for row in assignments['controls'])
    bridges.append((phase,pc,owners[owner]))

 return dict(pair_id=pair_id,labels=lab,spans=spans,frames=frames,metadata=metadata,files=files,selected=selected,assignments=assignments,bridges=bridges)

def check(name,images,bundle,entries,parameters,mode,literal=0,prefix=0):
 lab=bundle['labels'];m=bundle['metadata'][0];spans=bundle['spans'];frames=bundle['frames'];plan=n/(name+'.txt')
 header=[*entries,*parameters,mode,literal,lab[0]['zeropage_stack_sp'],lab[0]['zeropage_stack_fp'],lab[1]['zeropage_stack_sp'],lab[1]['zeropage_stack_fp'],m['stack_base'],m['stack_capacity'],prefix,len(spans),len(frames)]
 text=' '.join(map(str,header))+'\n'+''.join(' '.join(map(str,s))+'\n'for s in spans)
 for f in frames:text+=' '.join(map(str,[*f[:-1],len(f[-1])]))+'\n'+''.join(' '.join(map(str,s))+'\n'for s in f[-1])
 assignments=bundle['assignments'];text+=' '.join(map(str,(len(assignments['cells']),len(assignments['markers']),len(assignments['calls']),len(assignments['controls']))))+'\n'
 for cell in assignments['cells']:text+=' '.join(map(str,(cell['old'],cell['new'],cell['size'],cell['kind'],cell['fi'],cell['si'],cell['offset'],cell['fp'],*map(int,cell['virtual']),*map(int,cell['allocated']),cell['name'])))+'\n'
 for marker in assignments['markers']:text+=' '.join(map(str,marker))+'\n'
 for target in assignments['calls']:text+=' '.join(map(str,target))+'\n'
 for control in assignments['controls']:text+=' '.join(map(str,control))+'\n'
 if assignments['reads']:text+='READS '+str(len(assignments['reads']))+'\n'+''.join(' '.join(map(str,row))+'\n'for row in assignments['reads'])
 text+=str(len(bundle['bridges']))+'\n'+''.join(' '.join(map(str,row))+'\n' for row in bundle['bridges'])
 plan.write_text(text)
 # Identical images, symbol maps, source plans and protocols are an exact
 # behavior proof. Transfer the already executed R173 oracle without claiming
 # fresh Peddle executions for an unchanged program.
 prior=Path('build/opt-after/round194/native');prior_plan=prior/(name+'.txt');prior_log=prior/(name+'.log')
 if images[0].read_bytes()==images[1].read_bytes() and lab[0]==lab[1] and Path(str(images[0])+'.asm').read_bytes()==Path(str(images[1])+'.asm').read_bytes() and bundle['metadata'][0]==bundle['metadata'][1] and prior_plan.exists() and prior_log.exists():
  archive=Path('AgentWorking/optimization/round194-dead-hardware-temporaries.json');saved=json.loads(archive.read_text());inventories=[saved['sha256'],*[p['sha256'] for p in saved['proofs'].values()]]
  def recorded(path):
   values={index[str(path)] for index in inventories if str(path) in index};assert values=={digest(path)},path
  recorded(prior_log);recorded(prior_plan);assert_identity(plan,prior_plan);metadata=prior/(bundle['pair_id']+'-after-layouts.json');recorded(metadata);assert json.loads(metadata.read_text())==bundle['metadata'][0]
  h=list(map(int,prior_plan.read_text().splitlines()[0].split()));assert(h[1],h[3],h[4],h[5],h[8],h[9],h[10],h[11],h[12])==(entries[0],parameters[0],mode,literal,header[6],header[7],header[10],header[11],prefix)
  image_sha=digest(images[0]);matches=[Path(path) for index in inventories for path,sha in index.items() if path.endswith('.prg') and sha==image_sha];assert matches;reference=matches[0];recorded(reference)
  previous=json.loads(prior_log.read_text());proof=dict(previous)
  for key in('cycles','peak','software_peak'):proof[key]=[previous[key][1]]*2
  proof.update(verification_kind='identical_image_and_protocol',freshly_executed_pairs=0,identity_proved_pairs=previous['cases'],binary_oracles=0,reused_binary_oracles=previous.get('reused_binary_oracles',previous['binary_oracles']),gain_range=[0,0],dead_frame_byte_differences=0,max_dead_frame_bytes=0,reference_image=str(reference),reference_log=str(prior_log))
  log=n/(name+'.log');log.write_text(json.dumps(proof,indent=2)+'\n');return proof,[plan,log,archive,prior_plan,prior_log,metadata,reference,n/'protocol_identity.py']
 r=subprocess.run([str(n/'compare-public'),*map(str,images),str(plan)],capture_output=True,text=True);log=n/(name+'.log');log.write_text(r.stdout+r.stderr)
 assert r.returncode==0,(name,r.returncode,r.stderr)
 proof=json.loads(r.stdout);proof.update(verification_kind='fresh_peddle',freshly_executed_pairs=proof['cases'],identity_proved_pairs=0);log.write_text(json.dumps(proof,indent=2)+'\n');assert proof['cases']==(65536 if parameters[0]else 69632)and proof['binary_oracles']==proof['cases']
 assert proof['peak'][1]<=proof['peak'][0]and proof['software_peak'][1]<=proof['software_peak'][0]
 return proof,[plan,log]
