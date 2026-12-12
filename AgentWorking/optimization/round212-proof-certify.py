"""Independent original AST ring analysis and exhaustive whole-text edit footprint.
No optimizer summary/eligibility is imported. Assembler anchors own byte identities.
"""
import json,re,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest,input_digest
sys.path.insert(0,'build/opt-after/round201/proof');from bind import assemble
w=Path('build/opt-after/round212');out=w/'proof';zero=(0,0,0)
def tag(x):
 assert isinstance(x,dict)and len(x)==1,x
 return next(iter(x.items()))
def add(x,y):return tuple((a+b)&65535 for a,b in zip(x,y))
def scale(x,n):return tuple(a*n&65535 for a in x)
def ident(e):k,v=tag(e);assert k=='value';k,v=tag(v);assert k=='ident';return v
def literal(e,n):assert e=={'value':{'int':n}}
def analyze(catalog,owner):
 assert catalog['closed']and catalog['image_unobserved']and catalog['hardware_unobserved']and catalog['stack']is None
 funcs={f['name']:f for f in catalog['functions']};layouts={l['name']:l for l in catalog['layouts']};assert all(l['policy']=='static'for l in layouts.values());helpers=set();steps=0
 def private(name):
  assert layouts[name]['root_reason']is None and not funcs[name]['exported'];assert funcs[name]['return_type']=={'u16':{}}
 def expression(e,env,chain):
  nonlocal steps
  steps+=1;assert steps<8192
  k,v=tag(e)
  if k=='value':
   k,v=tag(v)
   if k=='ident':return env[v][0]
   assert k=='int';return(0,0,v)
  if k in ('add','sub','mul','shl'):
   x=expression(v['lhs'],env,chain);y=expression(v['rhs'],env,chain)
   if k=='add':return add(x,y)
   if k=='sub':return add(x,scale(y,65535))
   if k=='shl':assert y[:2]==(0,0)and y[2]<16;return scale(x,1<<y[2])
   assert x[:2]==(0,0)or y[:2]==(0,0)
   return scale(y,x[2])if x[:2]==(0,0)else scale(x,y[2])
  if k=='as_cast':assert v['ty']=={'u16':{}};return expression(v['expr'],env,chain)
  assert k=='call';name=v['target'];assert name not in chain and len(chain)<32;private(name);helpers.add(name);f=funcs[name];assert len(f['params'])==len(v['args']);local={}
  for p,e in zip(f['params'],v['args']):assert p['ty']=={'u16':{}}and p['name']not in local;local[p['name']]=(expression(e,env,chain),False)
  for i,s in enumerate(f['body']):
   k,v=tag(s)
   if k=='var_decl':assert v['ty']=={'u16':{}}and v['name']not in local;local[v['name']]=(expression(v['init'],local,chain+(name,)),v['mutable'])
   elif k=='assign':assert local[v['name']][1];local[v['name']]=(expression(v['value'],local,chain+(name,)),True)
   else:assert k=='return_expr'and i+1==len(f['body']);return expression(v,local,chain+(name,))
  raise AssertionError('no return')
 private(owner);f=funcs[owner];assert len(f['params'])==2 and len(f['body'])==4
 k,state=tag(f['body'][0]);assert k=='var_decl'and state['mutable']and state['ty']=={'u16':{}};seed=ident(state['init'])
 k,index=tag(f['body'][1]);assert k=='var_decl'and index['mutable']and index['ty']=={'u16':{}};literal(index['init'],0)
 k,loop=tag(f['body'][2]);assert k=='while_stmt';k,condition=tag(loop['condition']);assert k=='lt'and ident(condition['lhs'])==index['name'];count=ident(condition['rhs']);assert {p['name']:p['ty']for p in f['params']}=={seed:{'u16':{}},count:{'u8':{}}}
 k,end=tag(f['body'][3]);assert k=='return_expr'and ident(end)==state['name'];assert len(loop['body'])==2
 k,update=tag(loop['body'][0]);assert k=='assign'and update['name']==state['name'];k,inc=tag(loop['body'][1]);assert k=='add_assign'and inc['name']==index['name'];literal(inc['value'],1)
 form=expression(update['value'],{state['name']:((1,0,0),True),index['name']:((0,1,0),True)},(owner,));assert form[0]==2 and form[1]in(3,5,9,17,33,65,129)
 cells={}
 for name in helpers|{owner}:
  l=layouts[name];offset=0
  for slot in l['slots']:
   assert slot['offset']==offset and slot['size']in(1,2)and slot['kind']in('param','local','compiler_scratch');assert slot['declared_type']in({'u16':{}},{'u8':{}});offset+=slot['size'];cells[name+'_'+slot['name']]={'owner':name,**slot}
  assert offset==l['size']
 return dict(owner=owner,helpers=sorted(helpers),form=form,state=owner+'_'+state['name'],index=owner+'_'+index['name'],count=owner+'_'+count,seed=owner+'_'+seed,cells=cells)
def sections(lines):
 current=None;result=[]
 for i,line in enumerate(lines):
  m=re.fullmatch(r'; zeropage_section_begin owner=(\S+) kind=(\S+)(?: .*)?',line.strip())
  if m:assert current is None;current=dict(owner=m[1],kind=m[2],first=i)
  elif line.strip().startswith('; zeropage_section_end '):assert current is not None;current['last']=i+1;result.append(current);current=None
 assert current is None;return result
def bind(catalog,shape,texts,images,folder):
 helperowners={'function:'+n for n in shape['helpers']};normalized=[];evidence=[]
 for phase,text in enumerate(texts):
  lines=text.splitlines();ss=sections(lines);begin=next(i for i,l in enumerate(lines)if l.strip()=='while_0_body:')+1;end=next(i for i,l in enumerate(lines)if l.strip()=='while_0_done:');assert begin<end
  closed=set(range(begin,end));dropped=[]
  for sec in ss:
   if sec['owner']in helperowners:
    assert sec['kind']in('code','static_frame');closed.update(range(sec['first'],sec['last']));dropped.append(sec)
  labels={l.strip()[:-1]:i for i,l in enumerate(lines)if re.fullmatch(r'\w+:',l.strip())};closedlabels={name for name,i in labels.items()if i in closed}
  allowedcells=set(shape['cells'])-{shape[k]for k in('state','index','count','seed')};allnames=closedlabels|allowedcells
  for i,line in enumerate(lines):
   t=line.strip()
   if i in closed or not t or t.startswith(';'):continue
   assert not (set(re.findall(r'\b\w+\b',t))&allnames),('external closed reference',t)
  for sec in dropped:
   if sec['kind']=='static_frame':
    for i in range(sec['first'],sec['last']):
     if m:=re.fullmatch(r'(\w+):',lines[i].strip()):
      c=shape['cells'][m[1]];assert 'function:'+c['owner']==sec['owner'];assert lines[i+1].strip()==('.word 0'if c['size']==2 else'.byte 0')
  for i in range(begin,end):
   t=lines[i].strip()
   if not t or t.startswith(';')or t.endswith(':'):continue
   m=re.fullmatch(r'(\w+)(?: (.*))?',t);assert m
   op,arg=m[1],m[2];assert op not in ('sed','cld','php','plp','tsx','txs','rti','brk','cli','sei')
   if arg is None or arg.isdecimal()or arg.startswith('#'):continue
   if op in ('bcc','bcs','beq','bne','bmi','bpl','bvc','bvs','jmp'):assert arg in closedlabels or arg=='while_0_top';continue
   if op=='jsr':assert arg in shape['helpers'];continue
   base=arg.split('+')[0];assert base in shape['cells'],('unowned operand',t)
  if phase:
   for i in range(begin,end):
    t=lines[i].strip()
    if t.startswith('; zeropage_private_'):raise AssertionError('fabricated source publication')
    if m:=re.fullmatch(r'(?:lda|ldx|ldy|adc|sbc|sta|stx|sty|asl|rol|inc|dec) (\w+)(?:\+(\d+))?',t):assert m[1]in [shape[k]for k in('state','index','count')]
  excluded=closed.copy()
  for i,line in enumerate(lines):
   if line.strip().startswith('; zeropage_recurrence_frame_elided '):
    m=re.fullmatch(r'; zeropage_recurrence_frame_elided owner=(\w+) reason=orphan_private_helper',line.strip());assert m and m[1]in shape['helpers'];excluded.add(i)
  # Empty lines carry no code or source event. Every other retained line is exact.
  normalized.append([l for i,l in enumerate(lines)if i not in excluded and l.strip()]);evidence.append(dict(begin=begin,end=end,deleted_private_sections=dropped))
 assert normalized[0]==normalized[1],'unexplained retained edit'
 # Byte identities and actual section sizes are owned by a fresh independent assembler.
 assembled=[assemble(phase,text,expected=images[j],folder=folder)for j,(phase,text)in enumerate(zip(('old','new'),texts))]
 for a in assembled:
  for s in a['inventory']['sections']:
   if s['owner']in helperowners and s['kind']=='static_frame':
    for name in s['labels']:assert name in shape['cells']
 return evidence,[str(p)for a in assembled for p in a['files']]
def main():
 inventory=json.loads((out/'inventory-proof.json').read_text());profiles={r['compiler']+'-'+r['workload']:r for r in json.loads((w/'stage-prototype/profile-builds.json').read_text())if r['changed']};families={r['name']+'-family':r for r in json.loads((w/'families/proof.json').read_text())['rows']};rows=[];files=[Path(__file__),out/'inventory-proof.json']
 for entry in inventory['rows']:
  name=entry['name'];catalog=json.loads(Path(entry['inventory']).read_text());owner='run'if name.endswith('-family')else'workload_run';shape=analyze(catalog,owner);r=profiles[name]if name in profiles else families[name];images=[r[k]for k in('reference_artifact','artifact')]if name in profiles else r['images'];texts=[Path(str(p)+'.asm').read_text()for p in images];edits,asmfiles=bind(catalog,shape,texts,images,out/'certificates'/name);assert input_digest(entry['source'])==entry['input_sha256'];rows.append(dict(name=name,source=entry['source'],shape=shape,edits=edits,images=images));files.extend([Path(entry['inventory']),Path(entry['source']),*map(Path,asmfiles)])
 (out/'source-edit-proof.json').write_text(json.dumps(dict(status='green',rows=rows,method='Independent ring interpretation of complete original CLI AST, typed frame inventories and source roots; exhaustive whole-emission footprint with exact retained lines; private helper CODE/FRAME only, ordinary owned operands, real metadata retained outside closed span; independent assembler byte/section identity. Complements actual source/ABI/events; no compiler summary facts imported.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n');print(len(rows),'source/whole-edit certificates')
if __name__=='__main__':main()
