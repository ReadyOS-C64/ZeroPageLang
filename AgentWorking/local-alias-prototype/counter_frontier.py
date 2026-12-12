"""Read-only candidate counter-effect joins, NOT a completed effect certificate.
Discover affine field increments and constructor resets from typed AST. Summaries
remain conditional on all alias effects; terminal counter-field havoc is exposed.
"""
import json,pathlib,collections
from audit import walk,tag

def analyze(directory):
 d=pathlib.Path(directory);p=json.load(open(d/'retained-typed-program.json'));inv=json.load(open(d/'typed-static-facts.json'));model=json.load(open(d/'actual-canonical-model.json'));fn={f['name']:f for f in p['functions']};bindings={x['label']:x for x in model['bindings']};discoveries=[]
 for f in fn.values():
  ptrs={x['name']:x['ty']['pointer']['child'].get('custom')for x in f['params']if tag(x['ty'])=='pointer'and tag(x['ty']['pointer']['child'])=='custom'}
  for n in walk(f['body']):
   v=n.get('assign');rhs=v.get('value')if v else None
   if tag(rhs)!='add':continue
   op=rhs['add'];lhs=op['lhs']
   if tag(lhs)!='value'or tag(lhs['value'])!='field'or op['rhs']!={'value':{'int':1}}:continue
   field=lhs['value']['field'];base=field['base'];name=field['field']
   if base in ptrs and v['name']==base+'_'+name:discoveries.append({'owner':f['name'],'parameter':base,'struct_type':ptrs[base],'field':name,'delta':1})
 reports=[]
 for counter in discoveries:
  candidates=[r for r in inv['roots']if r['type_name']==counter['struct_type']and r['origin']=='local']
  for root in candidates:
   counter_label=root['label']+'_'+counter['field'];field=next((f for f in inv.get('fields',[])if f['label']==counter_label),None)
   if not field or field['width']!=1:continue
   offset=bindings[counter_label]['offset']-bindings[root['label']]['offset'];resetters=[]
   for f in fn.values():
    returns=[n['return_expr']for n in walk(f['body'])if 'return_expr'in n]
    found=[]
    for r in returns:
     if tag(r)!='struct_literal':continue
     literal=r['struct_literal']
     if literal['type_name']!=counter['struct_type']:continue
     x=next((x for x in literal['fields']if x['name']==counter['field']),None)
     if x and x['value']=={'value':{'int':0}}:found.append(x)
    if found and len(found)==len(returns):resetters.append(f['name'])
   cache={};active=set()
   def expr_delta(expr):
    if not isinstance(expr,dict):return 0
    if tag(expr)=='call':
     c=expr['call'];return delta(c['target'])+sum(expr_delta(a)for a in c['args'])
    return sum(expr_delta(v)for v in expr.values())if isinstance(expr,dict)else 0
   def statement_delta(s,owner):
    k=tag(s);v=s[k]
    if k=='assign':
     rhs=v['value'];lhs=rhs.get('add',{}).get('lhs',{})
     fieldref=lhs.get('value',{}).get('field',{})
     params={p['name']:p['ty']['pointer']['child'].get('custom')for p in fn[owner]['params']if tag(p['ty'])=='pointer'and tag(p['ty']['pointer']['child'])=='custom'}
     base=fieldref.get('base')
     if base in params and params[base]==counter['struct_type']and fieldref.get('field')==counter['field']and v['name']==base+'_'+counter['field']and rhs['add']['rhs']=={'value':{'int':1}}:return 1
     if any(v['name']==p+'_'+counter['field']for p,t in params.items()if t==counter['struct_type']):raise ValueError('unmodelled direct counter write')
    if k=='if_stmt':return expr_delta(v['condition'])+max(sum(statement_delta(x,owner)for x in v['then_body']),sum(statement_delta(x,owner)for x in v['else_body']))
    if k=='for_stmt':
     body=sum(statement_delta(x,owner)for x in v['body']);source=v['source'];count=source.get('range',{}).get('int')
     if body and count is None:raise ValueError('unbounded counted counter effect')
     return body*(count or 0)
    if k=='while_stmt':
     if any(statement_delta(x,owner)for x in v['body']):raise ValueError('unbounded while counter effect')
     return expr_delta(v['condition'])
    if k in ('var_decl','assign'):return expr_delta(v.get('init',v.get('value')))
    if k=='array_assign':return expr_delta(v['index'])+expr_delta(v['value'])
    if k in ('return_expr','discard'):return expr_delta(v)
    if k=='call':return expr_delta(s)
    return 0
   def delta(name):
    if name in cache:return cache[name]
    if name in active:raise ValueError('recursive counter effects')
    if name not in fn:raise ValueError('unknown counter callee')
    active.add(name);n=sum(statement_delta(s,name)for s in fn[name]['body']);active.remove(name);cache[name]=n;return n
   for name in fn:delta(name)
   segments=[];current=None
   for s in fn[root['owner']]['body']:
    k=tag(s);v=s[k]
    reset=k in ('var_decl','assign')and v['name']==root['binding']and tag(v.get('init',v.get('value')))=='call'and v.get('init',v.get('value'))['call']['target']in resetters
    if reset:
     if current:segments.append(current)
     current={'reset_upper':0,'max_increment_prefix':0,'calls':[]};continue
    if current and k=='call'and cache.get(v['target'],0):
     before=current['max_increment_prefix'];current['max_increment_prefix']+=cache[v['target']];current['calls'].append({'callee':v['target'],'before_max_if_counter_not_clobbered':before,'increment_max':cache[v['target']],'after_max_if_counter_not_clobbered':current['max_increment_prefix']})
   if current:segments.append(current)
   overlaps=[]
   for f in inv.get('fields',[]):
    if f['owner']!=root['owner']or not f['label'].startswith(root['label']+'_')or f['shape']!='array':continue
    a=bindings[f['label']]['offset']-bindings[root['label']]['offset'];width=f['element_width']
    if width:
     first=(offset-a)//width
     if first>=0 and a+first*width<offset+field['width']and a+first*width+width>offset:overlaps.append({'array':f['label'],'element_width':width,'first_index_overlapping_counter':first,'byte_offset':a+first*width,'inside_complete_root':a+first*width+width<=root['width']})
   reports.append({'root':root['label'],'struct_type':counter['struct_type'],'counter_field':counter['field'],'counter_offset':offset,'root_width':root['width'],'discovered_increment':counter,'constructor_resets':resetters,'function_delta_upper_candidates':cache,'main_segments':segments,'maximum_prefix_if_no_alias_clobber':max((s['max_increment_prefix']for s in segments),default=0),'cross_field_counter_overlaps':overlaps,'authorization':False,'remaining_proof':'Delta-only summary is not inductive across an array store that overlaps counter. Context transfer must havoc the counter at that store; prove no subsequent counter-index access before reset, or refine the path. Also discharge all other source memory/capture/pointer-clobber and actual lowering premises.'})
 report={'status':'actual-typed-counter-effect-frontier-not-certified','rows':reports};(d/'counter-frontier.json').write_text(json.dumps(report,indent=2)+'\n');return report
if __name__=='__main__':
 b=pathlib.Path(__file__).resolve().parent
 for c in json.load(open(b/'case-manifest.json'))['rows']:
  r=analyze(c['directory']);print(c['name'],[(x['counter_field'],x['maximum_prefix_if_no_alias_clobber'])for x in r['rows']])
