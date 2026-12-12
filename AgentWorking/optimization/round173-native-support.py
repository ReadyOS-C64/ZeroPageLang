import json,re,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts')
from optimization_report import digest
from frame_metadata import record_layout
from assignments import prepare
w=Path('build/opt-after/round173');n=w/'native'
def labels(p):
 result={m[2]:int(m[1],16)for line in Path(str(p)+'.labels').read_text().splitlines()if(m:=re.fullmatch(r'al ([0-9a-fA-F]+) \.(.+)',line))}
 for symbol in('zeropage_stack_sp','zeropage_stack_fp'):
  m=re.search(r'(?m)^'+symbol+r' = \$([0-9a-fA-F]+)$',Path(str(p)+'.asm').read_text());result[symbol]=int(m[1],16)if m else 0
 return result

def pair(name,source,images):
 pair_id=name
 lab=[labels(p)for p in images];metadata=[];files=[Path(source),Path(__file__),n/'frame_metadata.py',Path('src/codegen/tass64/frame_layout.zig'),w/'frame_layout-before.zig',Path('src/codegen/tass64/placement_domains.zig')]
 for phase in ('before','after'):
  path=n/(name+'-'+phase+'-layouts.json');metadata.append(record_layout(source,path,phase));files += [path,path.with_suffix('.generator.zig'),path.with_suffix('.generator.log')]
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
 assignments=prepare(pair_id,images,lab,metadata,maps,n,frames);files+=assignments['files']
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

 return dict(labels=lab,spans=spans,frames=frames,metadata=metadata,files=files,selected=selected,assignments=assignments)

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
 plan.write_text(text);r=subprocess.run([str(n/'compare'),*map(str,images),str(plan)],capture_output=True,text=True);log=n/(name+'.log');log.write_text(r.stdout+r.stderr)
 assert r.returncode==0,(name,r.returncode,r.stderr)
 proof=json.loads(r.stdout);assert proof['cases']==(65536 if parameters[0]else 69632)and proof['binary_oracles']==proof['cases']
 assert proof['peak'][1]<=proof['peak'][0]and proof['software_peak'][1]<=proof['software_peak'][0]
 return proof,[plan,log]
