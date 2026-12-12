"""Actual typed AST + actual emitted field-layout joins; conditional certificates.
No guessed array-index narrowing. Mutable/indirect clobber and lowering-premise
checks remain explicit, so these records DO NOT authorize movement.
"""
import json,pathlib,collections,copy
from audit import tag,walk

def analyze(directory):
 d=pathlib.Path(directory);program=json.load(open(d/'retained-typed-program.json'));inv=json.load(open(d/'typed-static-facts.json'));audit=json.load(open(d/'alias-decisions.json'));model=json.load(open(d/'actual-canonical-model.json'));bindings={x['label']:x for x in model['bindings']};roots={str(r['metadata_id']):r for r in inv['roots']};byowner=collections.defaultdict(list)
 for r in roots.values():byowner[r['owner']].append(r)
 descriptors={r['label']:r for r in inv['roots']+inv.get('fields',[])};origins={(r['owner'],r['binding']):r for r in audit['pointer_origins']['domains']};tables={x['name']:x for x in program['array_constants']};table_roots={r['binding']:r for r in inv['roots']if r['origin']=='constant_array'};funcs={f['name']:f for f in program['functions']};results=[];loopfacts=[];guardfacts=[]
 def bound(lo,hi,*deps):return {'min':lo,'max':hi,'dependencies':list(deps)}
 def merge(a,b):
  if a is None or b is None:return None
  return {'min':min(a['min'],b['min']),'max':max(a['max'],b['max']),'dependencies':sorted(set(a['dependencies']+b['dependencies']))}
 def views(owner,name):
  if name in table_roots:return [{'root':str(table_roots[name]['metadata_id']),'alias':table_roots[name]['label'],'offset':0,'descriptor':table_roots[name]}],False
  actors=[r for r in byowner[owner]if name==r['binding']or name.startswith(r['binding']+'_')]
  if len(actors)!=1:return [],True
  actor=actors[0];suffix=name[len(actor['binding']):];pairs=[];unknown=False
  if actor['type_kind']=='pointer':
   domain=origins.get((owner,actor['binding']),{'finite':[],'unknown':True});unknown=domain['unknown']
   for o in domain['finite']:
    if o['root'].startswith('absolute:'):pairs.append((o['root'],o['alias'],None));continue
    pairs.append((o['root'],o['alias']+suffix,descriptors.get(o['alias']+suffix)))
  else:pairs=[(str(actor['metadata_id']),actor['label']+suffix,descriptors.get(actor['label']+suffix))]
  out=[]
  for root,alias,desc in pairs:
   if root not in roots or alias not in bindings or desc is None:unknown=True;continue
   a=bindings[alias];base=bindings.get(roots[root]['label'])
   if not base or a['frame']!=base['frame']:unknown=True;continue
   out.append({'root':root,'alias':alias,'offset':a['offset']-base['offset'],'descriptor':desc})
  return out,unknown
 def inferred(owner,expr,env):
  kind=tag(expr);v=expr[kind]if kind else None
  if kind=='value':
   k=tag(v)
   if k=='int':return bound(v[k],v[k])
   if k=='bool':return bound(int(v[k]),int(v[k]))
   if k=='ident':return env.get(v[k])
   if k=='field':
    vs,unknown=views(owner,v[k]['base']+'_'+v[k]['field'])
    if not unknown and vs and all(x['descriptor']['width']==1 and (x['descriptor']['type_kind']in ('u8','bool') or x['descriptor']['enum_name']is not None) for x in vs):return bound(0,255,'actual-one-byte-field-storage')
   return None
  if kind=='array_index'and v['name']in tables:
   index=inferred(owner,v['index'],env);table=tables[v['name']];values=table['values']
   if index is None or index['min']<0 or index['max']>=table['ty']['len']:return None
   if not all(tag(x)=='value'and tag(x['value'])=='int'for x in values):return None
   numbers=[x['value']['int']for x in values];return bound(min(numbers),max(numbers),*index['dependencies'],'immutable-table-no-write:'+v['name'])
  if kind=='call':
   f=funcs.get(v['target']);t=tag(f['return_type'])if f else None
   if t in ('u8','bool') or t=='custom'and any(x.get('enum',{}).get('name')==f['return_type']['custom'] for x in program['type_decls']):return bound(0,255,'actual-return-byte-width')
   if t in ('u16','usize'):return bound(0,65535,'actual-return-word-width')
  return None
 def add_access(owner,path,mode,name,index,env,loops,width=None):
  vs,unknown=views(owner,name);rng=inferred(owner,index,env)if index is not None else bound(0,0);spans=[]
  for v in vs:
   desc=v['descriptor'];element=desc['element_width']if index is not None else width or desc['width']
   if rng is None or element is None:continue
   low=v['offset']+rng['min']*element;end=v['offset']+rng['max']*element+element;root=roots[v['root']]
   spans.append({'root':v['root'],'alias':v['alias'],'byte_min':low,'byte_end_max':end,'whole_root_width':root['width'],'inside_whole_root':0<=low and end<=root['width'],'element_width':element})
  results.append({'owner':owner,'source_site':path,'mode':mode,'base':name,'loops':list(loops),'index_interval':rng,'unknown_origin_or_view':unknown,'spans':spans,'conditional_root_containment':not unknown and bool(spans)and all(s['inside_whole_root']for s in spans),'remaining_premises':['pointer/capture/field storage clobber closure','actual source-site-to-lowered-access mapping','documented D-clear source ABI preserved by admitted callees']})
 def expression(owner,expr,env,path,loops):
  k=tag(expr);v=expr[k]if k else None
  if k=='array_index':add_access(owner,path,'read',v['name'],v['index'],env,loops)
  elif k=='value'and tag(v)=='field':
   field=v['field'];vs,unknown=views(owner,field['base']+'_'+field['field'])
   if vs:add_access(owner,path,'field_read',field['base']+'_'+field['field'],None,env,loops)
  if isinstance(v,dict):
   for key,child in v.items():
    if isinstance(child,dict)and tag(child)in ('value','array_index','call','deref','address_of','add','sub','eq','ne','lt','gte','gt','lte','bool_and','bool_or','not','if_expr','switch_expr'):expression(owner,child,env,path+'.'+key,loops)
    elif isinstance(child,list):
     for i,x in enumerate(child):
      if isinstance(x,dict):expression(owner,x,env,path+'.'+key+str(i),loops)
 def restriction(cond,env):
  k=tag(cond)
  if k not in ('lt','lte','gt','gte','eq'):return {}
  v=cond[k];left=v['lhs'];right=inferred('',v['rhs'],{})
  if tag(left)!='value'or tag(left['value'])!='ident'or right is None or right['min']!=right['max']:return {}
  name=left['value']['ident'];b=copy.deepcopy(env.get(name));n=right['min']
  if b is None:return {}
  if k=='lt':b['max']=min(b['max'],n-1)
  elif k=='lte':b['max']=min(b['max'],n)
  elif k=='gt':b['min']=max(b['min'],n+1)
  elif k=='gte':b['min']=max(b['min'],n)
  else:b['min']=max(b['min'],n);b['max']=min(b['max'],n)
  b['dependencies']+=['actual-source-dominating-comparison'];return {name:b}
 def body(owner,stmts,env,path,loops,implications):
  for i,s in enumerate(stmts):
   site=path+'.'+str(i);k=tag(s);v=s[k]
   if k=='var_decl':expression(owner,v['init'],env,site+'.init',loops);env[v['name']]=inferred(owner,v['init'],env)
   elif k=='assign':
    expression(owner,v['value'],env,site+'.value',loops)
    if v['name']in env:env[v['name']]=inferred(owner,v['value'],env)
    else:
     vs,_=views(owner,v['name'])
     if vs:add_access(owner,site,'field_write',v['name'],None,env,loops)
   elif k.startswith('array_')and isinstance(v,dict)and'name'in v and'index'in v:
    add_access(owner,site,'write',v['name'],v['index'],env,loops);expression(owner,v['index'],env,site+'.index',loops);expression(owner,v['value'],env,site+'.value',loops)
   elif k=='for_stmt':
    count=None;src=v['source']
    if 'range'in src:
     end=src['range'];count=end.get('int')
     if 'array_len'in end and end['array_len']in tables:count=tables[end['array_len']]['ty']['len']
    if count is not None and count>0:
     local=copy.deepcopy(env);r=bound(0,count-1,'actual-ForStmt:'+str(v['id']),'capture-storage-not-clobbered')
     if v['item_name']:local[v['item_name']]=r
     if v['index_name']:local[v['index_name']]=r
     loopfacts.append({'owner':owner,'loop_id':v['id'],'count':count,'item':v['item_name'],'index':v['index_name'],'range':r});body(owner,v['body'],local,site+'.for',loops+[v['id']],copy.deepcopy(implications))
    else:body(owner,v['body'],copy.deepcopy(env),site+'.unproved_for',loops+[v['id']],copy.deepcopy(implications))
   elif k=='if_stmt':
    expression(owner,v['condition'],env,site+'.condition',loops);yes=copy.deepcopy(env);yes.update(restriction(v['condition'],env));cond=v['condition']
    if tag(cond)=='value'and tag(cond['value'])=='ident':yes.update(implications.get(cond['value']['ident'],{}))
    body(owner,v['then_body'],yes,site+'.then',loops,copy.deepcopy(implications));body(owner,v['else_body'],copy.deepcopy(env),site+'.else',loops,copy.deepcopy(implications))
    # One unconditional flag=false assignment and no else: flag true implies
    # the complement of this comparison. Only flags never reset true qualify.
    if len(v['then_body'])==1 and not v['else_body']and tag(v['then_body'][0])=='assign':
     assign=v['then_body'][0]['assign'];flag=assign['name'];false=assign['value']=={'value':{'bool':False}}
     reset_true=any(n.get('assign',{}).get('name')==flag and n.get('assign',{}).get('value')=={'value':{'bool':True}}for n in walk(funcs[owner]['body']))
     op=tag(cond);inverse={'gte':'lt','gt':'lte','lt':'gte','lte':'gt'}
     if false and not reset_true and op in inverse:
      limited=restriction({inverse[op]:cond[op]},env)
      if limited:
       for b in limited.values():b['dependencies']+=['monotonic-false-flag-storage:'+flag]
       implications.setdefault(flag,{}).update(limited);guardfacts.append({'owner':owner,'flag':flag,'source_site':site,'implies':limited})
   elif k in ('return_expr','discard'):expression(owner,v,env,site,loops)
   elif k=='call':expression(owner,s,env,site,loops)
   elif k=='test6502':
    for n in walk(v):
     if tag(n)in ('array_index','value'):expression(owner,n,env,site+'.hook',loops)
   elif k=='while_stmt':
    expression(owner,v['condition'],env,site+'.while',loops);body(owner,v['body'],copy.deepcopy(env),site+'.while_body',loops,copy.deepcopy(implications))
 for f in funcs.values():
  env={}
  for p in f['params']:
   k=tag(p['ty'])
   if k in ('u8','bool') or k=='custom'and any(x.get('enum',{}).get('name')==p['ty']['custom'] for x in program['type_decls']):env[p['name']]=bound(0,255,'actual-parameter-byte-width')
   elif k in ('u16','usize'):env[p['name']]=bound(0,65535,'actual-parameter-word-width')
  body(f['name'],f['body'],env,f['name'],[],{})
 # Explicitly retain source memory families not yet attached to source-site
 # producer records, even when a finite pointer value is known.
 for f in funcs.values():
  for node_id,n in enumerate(walk(f['body'])):
   k=tag(n)
   if k not in ('deref','deref_assign','array_field_index','array_field_assign'):continue
   expr=n[k].get('target')if k=='deref_assign'else n[k]
   name=expr.get('value',{}).get('ident')if isinstance(expr,dict)else None
   actor=next((r for r in byowner[f['name']]if r['binding']==name and r['type_kind']=='pointer'),None)
   width={'u8':1,'i8':1,'bool':1,'u16':2,'i16':2,'usize':2}.get(actor['child_kind'])if actor else None
   domain=origins.get((f['name'],name),{'finite':[],'unknown':True})
   absolute=[]
   for o in domain['finite']:
    if o['root'].startswith('absolute:'):
     address=int(o['root'].split(':')[1]);absolute.append({'address':address,'width_from_actual_pointer_descriptor':width,'wraps_16bit':width is not None and address+width>65536})
   results.append({'owner':f['name'],'source_site':f['name']+'.unmapped-memory-node.'+str(node_id),'mode':k,'base':name,'loops':[],'index_interval':None,'unknown_origin_or_view':domain['unknown'],'spans':[],'finite_absolute_targets':absolute,'conditional_root_containment':False,'remaining_premises':['actual source-memory-width/lowered-site metadata','unknown public/native pointer domains remain unknown','wrap must be preserved, not declared invalid input']})
 unresolved=[r for r in results if not r['conditional_root_containment']]
 counter_writes=[]
 for f in funcs.values():
  for n in walk(f['body']):
   if 'assign'not in n:continue
   v=n['assign'];x=v['value']
   if tag(x)=='add'and tag(x['add']['lhs'])=='value'and tag(x['add']['lhs']['value'])=='field'and x['add']['rhs']=={'value':{'int':1}}:
    field=x['add']['lhs']['value']['field'];counter_writes.append({'owner':f['name'],'target':v['name'],'field':field['field'],'delta_max':1,'status':'candidate-effect-only: alias writes and call-context transfer must be checked'})
 report={'status':'actual-source-layout-bound-joins-with-explicit-unproved-premises','source_ABI':'docs/abi.md D-clear source arithmetic/addressing; opaque ASM/unknown call closure must invalidate','roots':len(roots),'actual_field_layouts':len(inv.get('fields',[])),'source_access_records':len(results),'conditionally_contained_records':len(results)-len(unresolved),'unresolved_source_access_records':len(unresolved),'for_source_certificates':loopfacts,'guard_implications':guardfacts,'counter_increment_candidates':counter_writes,'accesses':results,'unresolved':unresolved,'eligibility_authorized':False}
 (d/'source-bound-joins.json').write_text(json.dumps(report,indent=2)+'\n');return report
if __name__=='__main__':
 B=pathlib.Path(__file__).resolve().parent
 for case in json.load(open(B/'case-manifest.json'))['rows']:
  r=analyze(case['directory']);print(case['name'],'source records',r['source_access_records'],'conditional containment',r['conditionally_contained_records'],'unresolved',r['unresolved_source_access_records'],'for',len(r['for_source_certificates']),'guards',len(r['guard_implications']))
