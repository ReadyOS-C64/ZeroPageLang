"""Context-sensitive tracked-field interval trace. Source footprint certificate only.
Uses frozen actual AST, root/field/canonical facts, and conditional source spans.
Never modifies source/program state or authorizes placement.
"""
from pathlib import Path
import sys,json,copy,collections
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'alias-proof'))
from audit import tag,walk

class Trace:
 def __init__(self,directory,program=None):
  self.d=Path(directory);self.p=copy.deepcopy(program if program is not None else json.loads((self.d/'retained-typed-program.json').read_text()));self.inv=json.loads((self.d/'typed-static-facts.json').read_text());self.bounds=json.loads((self.d/'source-bound-joins.json').read_text());self.front=json.loads((self.d/'counter-frontier.json').read_text());self.alias=json.loads((self.d/'alias-decisions.json').read_text());self.model=json.loads((self.d/'actual-canonical-model.json').read_text());self.fn={f['name']:f for f in self.p['functions']};self.events=[];self.failures=[];self.stack=[];self.seq=0
  if len(self.front['rows'])!=1:raise ValueError('requires one discovered tracked owned counter root')
  self.spec=self.front['rows'][0];self.root=next(r for r in self.inv['roots']if r['label']==self.spec['root']);self.rid=str(self.root['metadata_id']);self.width=next(f['width']for f in self.inv['fields']if f['label']==self.root['label']+'_'+self.spec['counter_field']);self.maxvalue=(1<<(8*self.width))-1;self.coff=self.spec['counter_offset'];self.fields={f['label']:f for f in self.inv['fields']};self.bindings={b['label']:b for b in self.model['bindings']};self.records=collections.defaultdict(list)
  for r in self.bounds['accesses']:self.records[r['source_site']].append(r)
  if self.p['layout_observer']:raise ValueError('layout observer barrier')
  if any(d['unknown']for d in self.alias['pointer_origins']['domains']):raise ValueError('unknown/public/native pointer domain')
  if any(a['kind']=='unmodeled_control_effect'for a in self.alias['accesses']):raise ValueError('unmodeled foreign/control memory effect')
  for d in self.alias['pointer_origins']['domains']:
   param=next((p for p in self.fn[d['owner']]['params']if p['name']==d['binding']),None)
   if param and param['ty'].get('pointer',{}).get('child',{}).get('custom')==self.spec['struct_type']:
    if any(o['root']!=self.rid for o in d['finite']):raise ValueError('multiple/external mutable counter roots need per-argument origin contexts')
  # Every non-counter unresolved source family is a barrier, not an assumed no-op.
  for r in self.bounds['unresolved']:
   if r['mode']!='write'or not self.counter_expr(r['owner'],self.index_at_site(r['owner'],r['source_site'])):raise ValueError('unmodeled source memory effect outside tracked index')
  self.resetters=self.checked_resetters();self.relevant=self.relevant_functions()
 def record(self,kind,**values):
  self.seq+=1;e={'event':self.seq,'kind':kind,'call_context':list(self.stack),**values};self.events.append(e);return e
 def fail(self,reason,**values):self.failures.append(self.record('unproved',reason=reason,**values))
 def index_at_site(self,owner,site):
  # Source-site paths come from the actual frozen SourceBounds traversal.
  for stmt,path in self.statement_paths(self.fn[owner]['body'],owner):
   if path==site and tag(stmt)=='array_assign':return stmt['array_assign']['index']
  return None
 def statement_paths(self,body,path):
  for i,s in enumerate(body):
   site=path+'.'+str(i);yield s,site;k=tag(s);v=s[k]
   if k=='if_stmt':
    yield from self.statement_paths(v['then_body'],site+'.then');yield from self.statement_paths(v['else_body'],site+'.else')
   elif k=='for_stmt':yield from self.statement_paths(v['body'],site+'.for')
   elif k=='while_stmt':yield from self.statement_paths(v['body'],site+'.while_body')
 def counter_expr(self,owner,expr):
  if tag(expr)!='value'or tag(expr['value'])!='field':return False
  f=expr['value']['field'];return f['field']==self.spec['counter_field']and self.counter_receiver(owner,f['base'])
 def counter_receiver(self,owner,base):
  if owner==self.root['owner']and base==self.root['binding']:return True
  p=next((p for p in self.fn[owner]['params']if p['name']==base),None)
  return bool(p and p['ty'].get('pointer',{}).get('child',{}).get('custom')==self.spec['struct_type'])
 def counter_target(self,owner,name):
  suffix='_'+self.spec['counter_field']
  return name.endswith(suffix)and self.counter_receiver(owner,name[:-len(suffix)])
 def checked_resetters(self):
  good=set()
  for name in self.spec['constructor_resets']:
   f=self.fn[name];returns=[n['return_expr']for n in walk(f['body'])if 'return_expr'in n]
   if not f['body']or tag(f['body'][-1])!='return_expr':continue
   valid=True
   for e in returns:
    if tag(e)!='struct_literal':valid=False;break
    v=e['struct_literal'];field=next((x for x in v['fields']if x['name']==self.spec['counter_field']),None)
    valid &= v['type_name']==self.spec['struct_type']and field is not None and field['value']=={'value':{'int':0}}
   if valid:good.add(name)
  return good
 def relevant_functions(self):
  direct=set()
  for f in self.fn.values():
   for n in walk(f['body']):
    if 'assign'in n and self.counter_target(f['name'],n['assign']['name']):direct.add(f['name'])
    if 'array_assign'in n and self.counter_expr(f['name'],n['array_assign']['index']):direct.add(f['name'])
  # Actual conditional spans must also rule out other-root/out-of-object writes.
  for r in self.bounds['accesses']:
   if r['mode']in ('write','field_write'):
    for span in r['spans']:
     if not span['inside_whole_root']or span['root']==self.rid and span['byte_min']<self.coff+self.width and self.coff<span['byte_end_max']:direct.add(r['owner'])
  edges=[(f['name'],n['call']['target'])for f in self.fn.values()for n in walk(f['body'])if 'call'in n]
  change=True
  while change:
   change=False
   for owner,target in edges:
    if target in direct and owner not in direct:direct.add(owner);change=True
  return direct
 @staticmethod
 def merge(a,b):
  if a is None or b is None:return None
  return (min(a[0],b[0]),max(a[1],b[1]))
 def eval_calls(self,owner,expr,state,site):
  if isinstance(expr,list):
   for i,e in enumerate(expr):state=self.eval_calls(owner,e,state,site+'.'+str(i))
   return state
  if not isinstance(expr,dict):return state
  if tag(expr)=='call':
   c=expr['call']
   for i,arg in enumerate(c['args']):state=self.eval_calls(owner,arg,state,site+'.arg'+str(i))
   return self.call(c['target'],state,site)
  if tag(expr)=='if_expr':
   x=expr['if_expr'];state=self.eval_calls(owner,x['condition'],state,site+'.condition');return self.merge(self.eval_calls(owner,x['then_expr'],state,site+'.yes'),self.eval_calls(owner,x['else_expr'],state,site+'.no'))
  for k,v in expr.items():state=self.eval_calls(owner,v,state,site+'.'+k)
  return state
 def call(self,name,state,site):
  if name not in self.fn:self.fail('unknown source call',site=site,target=name);return None
  if name not in self.relevant:return state
  if name in self.stack:self.fail('recursive effect closure',site=site,target=name);return None
  self.record('call_enter',site=site,target=name,counter=state);self.stack.append(name);state,_=self.body(name,self.fn[name]['body'],state,name);self.stack.pop();self.record('call_leave',site=site,target=name,counter=state);return state
 def value(self,owner,e,state):
  if self.counter_expr(owner,e):return state
  if tag(e)=='value'and tag(e['value'])=='int':
   n=e['value']['int'];return (n,n)if 0<=n<=self.maxvalue else None
  if tag(e)=='add':
   x=e['add'];a=self.value(owner,x['lhs'],state);b=self.value(owner,x['rhs'],state)
   if a is not None and b is not None and a[1]+b[1]<=self.maxvalue:return (a[0]+b[0],a[1]+b[1])
  return None
 def source_array(self,owner,s,state,site):
  v=s['array_assign'];index=v['index'];expressions=[v['index'],v['value']]
  # Actual source cases' index/RHS callees are read-only for the tracked field,
  # so assignment evaluation order cannot change the index snapshot.
  if any(n.get('call',{}).get('target')in self.relevant for e in expressions for n in walk(e)):
   self.fail('needs actual assignment evaluation-order metadata',site=site);return None
  rows=[r for r in self.records.get(site,[])if r['mode']=='write']
  if len(rows)!=1:self.fail('missing/ambiguous typed source-write record',site=site);return None
  row=rows[0];uses_counter=self.counter_expr(owner,index)
  if row['unknown_origin_or_view']or not row['spans']:
   self.fail('incomplete source-write origin domain',site=site);return None
  if uses_counter and (len(row['spans'])!=1 or row['spans'][0]['root']!=self.rid):
   self.fail('counter index needs one exact tracked-root context',site=site);return None
  if uses_counter and state is None:
   self.fail('counter index after overlap-kill before reset',site=site);return None
  for span in row['spans']:
   lo,hi=span['byte_min'],span['byte_end_max']
   if uses_counter:
    alias=span['alias'];offset=self.bindings[alias]['offset']-self.bindings[self.root['label']]['offset'];elem=span['element_width'];lo=offset+state[0]*elem;hi=offset+state[1]*elem+elem
   inside=0<=lo and hi<=span['whole_root_width'];self.record('array_access',site=site,root=span['root'],alias=span['alias'],counter_index=uses_counter,index_interval=state if uses_counter else row['index_interval'],byte_span=[lo,hi],whole_root_width=span['whole_root_width'],contained=inside)
   if not inside:self.fail('out-of-object array footprint',site=site,byte_span=[lo,hi]);return None
   if span['root']==self.rid and lo<self.coff+self.width and self.coff<hi:
    self.record('overlap_kill',site=site,byte_span=[lo,hi],counter_before=state,counter_after=None);state=None
  return state
 def body(self,owner,stmts,state,path):
  returned=False
  for i,s in enumerate(stmts):
   site=path+'.'+str(i);k=tag(s);v=s[k]
   if k in ('var_decl','assign'):
    value=v.get('init',v.get('value'));reset=(owner==self.root['owner']and v['name']==self.root['binding']and tag(value)=='call'and value['call']['target']in self.resetters)
    if reset:
     state=self.eval_calls(owner,value,state,site+'.rhs');self.record('constructor_reset',site=site,counter_before=state,counter_after=[0,0]);state=(0,0)
    elif k=='assign'and self.counter_target(owner,v['name']):
     state=self.eval_calls(owner,value,state,site+'.rhs');new=self.value(owner,value,state);self.record('counter_assign',site=site,counter_before=state,counter_after=new);state=new
    elif owner==self.root['owner']and v['name']==self.root['binding']:
     self.fail('unproved whole tracked-root assignment',site=site);state=None
    else:
     state=self.eval_calls(owner,value,state,site+'.rhs')
     for row in self.records.get(site,[]):
      if row['mode']!='field_write':continue
      if row['unknown_origin_or_view']or not row['spans']:self.fail('incomplete fixed-write origins',site=site);state=None;continue
      for span in row['spans']:
       if not span['inside_whole_root']:self.fail('out-of-object fixed-write footprint',site=site);state=None
       if span['root']==self.rid and span['byte_min']<self.coff+self.width and self.coff<span['byte_end_max']:
        self.record('overlap_kill',site=site,byte_span=[span['byte_min'],span['byte_end_max']],counter_before=state,counter_after=None);state=None
   elif k=='array_assign':state=self.source_array(owner,s,state,site)
   elif k=='if_stmt':
    state=self.eval_calls(owner,v['condition'],state,site+'.condition');yes,ry=self.body(owner,v['then_body'],state,site+'.then');no,rn=self.body(owner,v['else_body'],state,site+'.else');state=self.merge(yes,no)
    if ry or rn:
     # Returning paths with counter effects need a path-state set, not merging
     # them into later statements. Existing relevant core routines are void.
     self.fail('effectful early return requires explicit path-state set',site=site);return None,True
   elif k=='for_stmt':
    source=v['source'];count=source.get('range',{}).get('int')
    if count is None:self.fail('unproved loop trip count in effectful closure',site=site);state=None
    elif count>255:self.fail('bounded-loop prototype limit',site=site);state=None
    else:
     for _ in range(count):state,returned=self.body(owner,v['body'],state,site+'.for')
   elif k=='while_stmt':
    self.fail('unbounded loop in effectful closure',site=site);state=None
   elif k=='call':state=self.eval_calls(owner,s,state,site)
   elif k in ('return_expr','discard','test6502','builtin'):state=self.eval_calls(owner,v,state,site)
   elif k in ('deref_assign','array_field_assign','inline_asm','module_unload','reu'):
    self.fail('unmodeled counter alias effect',site=site);state=None
   else:self.fail('unsupported statement effect',site=site,statement_kind=k);state=None
   if k=='return_expr':return state,True
  return state,returned
 def run(self,entry='main'):
  if entry not in self.fn:raise ValueError('missing source entry')
  self.stack=[entry];state,_=self.body(entry,self.fn[entry]['body'],None,entry);self.stack=[]
  access=[e for e in self.events if e['kind']=='array_access'and e['counter_index']];kills=[e for e in self.events if e['kind']=='overlap_kill'];sites=sorted({e['site']for e in access});maxima={site:max(e['index_interval'][1]for e in access if e['site']==site)for site in sites}
  return {'status':'counter-source-footprints-closed-with-existing-source-premises'if not self.failures else 'not-proven','allocation_authorized':False,'root':self.root['label'],'counter_field':self.spec['counter_field'],'abstract_counter_array_evaluations':len(access),'closed_source_index_sites':sites,'maximum_index_by_site':maxima,'overlap_kills':len(kills),'constructor_resets':sum(e['kind']=='constructor_reset'for e in self.events),'final_counter_interval':state,'failures':self.failures,'remaining_premises':['Frozen source-root/capture/table/guard and D-clear ABI premises must be proved inductively','Actual optimized machine accesses still need source-site/root/span correspondence','No production classification/allocation follows from this source-effect trace'],'events':self.events}

def main():
 base=Path(__file__).resolve().parents[1]/'alias-proof';out=Path(__file__).resolve().parent;rows=[]
 for name in ['core_default','core_scalars','core_scratch']:
  r=Trace(base/'cases'/name).run();(out/(name+'.json')).write_text(json.dumps(r,indent=2)+'\n');rows.append({'case':name,**{k:r[k]for k in ['status','abstract_counter_array_evaluations','closed_source_index_sites','maximum_index_by_site','overlap_kills','constructor_resets']}});print(name,r['status'],r['abstract_counter_array_evaluations'],r['maximum_index_by_site'],'kills',r['overlap_kills'],'failures',len(r['failures']))
 (out/'summary.json').write_text(json.dumps({'status':'read-only-context-sensitive-source-counter-proof','rows':rows},indent=2)+'\n')
if __name__=='__main__':main()
