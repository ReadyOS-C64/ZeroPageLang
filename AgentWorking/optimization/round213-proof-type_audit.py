"""Cross-check original frontend AST declarations against complete ABI frame slots."""
def width(ty):
 assert isinstance(ty,dict)and len(ty)==1
 name=next(iter(ty))
 if name in('u8','i8','bool'):return 1
 assert name in('u16','i16','usize','pointer');return 2

def audit(catalog):
 functions={f['name']:f for f in catalog['functions']};layouts={f['name']:f for f in catalog['layouts']};assert functions.keys()==layouts.keys();result=[]
 def declarations(node,out):
  if isinstance(node,list):
   for x in node:declarations(x,out)
  elif isinstance(node,dict):
   if 'var_decl'in node:
    v=node['var_decl'];assert v['name']not in out;out[v['name']]=v
   for x in node.values():declarations(x,out)
 for name,f in functions.items():
  layout=layouts[name];params={p['name']:p for p in f['params']};locals={};declarations(f['body'],locals);offset=0
  assert layout['policy']in('static','stack')
  assert not f['exported']or name=='main'
  seen=set()
  for slot in layout['slots']:
   assert slot['name']not in seen;seen.add(slot['name']);assert slot['offset']==offset and slot['size']==width(slot['declared_type']);offset+=slot['size']
   if slot['kind']=='param':assert params[slot['name']]['ty']==slot['declared_type']
   elif slot['kind']=='local':
    original=locals[slot['name']]
    if original['ty']is not None:assert original['ty']==slot['declared_type']
   else:assert slot['kind']in('compiler_scratch','hidden')
  assert offset==layout['size']
  assert params.keys()<=seen and locals.keys()<=seen
  result.append(dict(name=name,policy=layout['policy'],full_frame_bytes=offset,slots=len(seen)))
 return result
