import pathlib,json,re,collections,dataclasses
from local_alias_proof import Object,Access,Origins,Origin,decide
B=pathlib.Path(__file__).resolve().parent

def walk(value):
 if isinstance(value,dict):
  yield value
  for v in value.values():yield from walk(v)
 elif isinstance(value,list):
  for v in value:yield from walk(v)

def tag(value):return next(iter(value))if isinstance(value,dict)and len(value)==1 else None

def pointer_origins(program,inventory,bindings,objects):
 """Typed flow-insensitive source constraints. Does NOT certify alias-clobber freedom."""
 funcs={f['name']:f for f in program['functions']};owner_reasons={o['owner']:o['reason']for o in program['owners']};roots=inventory['roots'];byowner=collections.defaultdict(list)
 for r in roots:byowner[r['owner']].append(r)
 env={};constraints=[];calls=[];escapes=set();notes=[]
 for f in funcs.values():
  owner=f['name']
  for p in f['params']:
   if tag(p['ty'])=='pointer':env[(owner,p['name'])]=Origins(unknown=f['exported']or owner_reasons.get(owner)in ('abi_root','module_abi','entry'))
  for r in byowner[owner]:
   if r['type_kind']=='pointer':env.setdefault((owner,r['binding']),Origins())
  if tag(f['return_type'])=='pointer':env[(owner,'$return')]=Origins()
  for n in walk(f['body']):
   if 'var_decl'in n:
    d=n['var_decl']
    if(owner,d['name'])in env:constraints.append(((owner,d['name']),owner,d['init']))
   if 'assign'in n:
    d=n['assign']
    if(owner,d['name'])in env:constraints.append(((owner,d['name']),owner,d['value']))
   if 'return_expr'in n and(owner,'$return')in env:constraints.append(((owner,'$return'),owner,n['return_expr']))
   if 'call'in n:
    c=n['call'];target=c['target']
    if target in funcs:
     calls.append({'caller':owner,'callee':target})
     for p,arg in zip(funcs[target]['params'],c['args']):
      if tag(p['ty'])=='pointer':constraints.append(((target,p['name']),owner,arg))
 def direct_root(r,alias):
  base=bindings.get(alias.lower());obj=objects[str(r['metadata_id'])]
  if base is None or base['frame']!=obj.frame or not(obj.offset<=base['offset']<=obj.offset+obj.size):return Origins(unknown=True)
  return Origins({Origin(obj.identity,alias)})
 def evaluate(owner,expr):
  kind=tag(expr);v=expr[kind]if kind else None
  if kind=='value'and tag(v)=='ident':return env.get((owner,v['ident']),Origins(unknown=True))
  if kind=='address_of':
   name=v['name'];actors=[r for r in byowner[owner]if name==r['binding']or name.startswith(r['binding']+'_')]
   if len(actors)!=1:return Origins(unknown=True)
   r=actors[0];suffix=name[len(r['binding']):]
   if not suffix:
    escapes.add(str(r['metadata_id']));result=direct_root(r,r['label']) # &p is the SLOT, not its pointee.
   elif r['type_kind']=='pointer':
    result=Origins();current=env.get((owner,r['binding']),Origins(unknown=True));result.unknown=current.unknown
    for origin in current.finite:
     alias=origin.alias+suffix;obj=objects.get(origin.root);bound=bindings.get(alias.lower())
     if obj and bound and bound['frame']==obj.frame and obj.offset<=bound['offset']<obj.offset+obj.size:result.finite.add(Origin(origin.root,alias))
     else:result.unknown=True
   else:result=direct_root(r,r['label']+suffix)
   if v.get('index')is not None:result.unknown=True # no invented element/index bounds
   return result
  if kind=='ptr_from_int':
   if tag(v)=='value'and tag(v['value'])=='int':
    number=v['value']['int'];return Origins({Origin('absolute:'+str(number),'absolute:'+str(number))})
   return Origins(unknown=True)
  if kind=='call':return env.get((v['target'],'$return'),Origins(unknown=True))
  if kind=='if_expr':
   r=Origins();r.merge(evaluate(owner,v['then_expr']));r.merge(evaluate(owner,v['else_expr']));return r
  if kind=='switch_expr':
   r=Origins()
   for p in v['prongs']:r.merge(evaluate(owner,p['value']))
   return r
  return Origins(unknown=True)
 changed=True;iterations=0
 while changed:
  changed=False;iterations+=1
  for dest,owner,expr in constraints:changed|=env[dest].merge(evaluate(owner,expr))
  if iterations>len(constraints)+len(env)+2:raise AssertionError('nonfinite source constraint iteration')
 # Scan all address-taking sites, not only pointer assignments/call arguments.
 for f in funcs.values():
  for n in walk(f['body']):
   if tag(n)=='address_of':evaluate(f['name'],n)
 return {'status':'syntactic-source-origin-closure-conditional-on-pointer-cell-clobber-proof','iterations':iterations,'domains':[{'owner':k[0],'binding':k[1],'unknown':v.unknown,'finite':[dataclasses.asdict(o)for o in sorted(v.finite,key=lambda o:(o.root,o.alias))]}for k,v in sorted(env.items())],'escaped_roots':sorted(escapes),'call_edges':calls,'constraints':len(constraints)}

MEM=set('lda ldx ldy sta stx sty adc sbc and ora eor cmp cpx cpy inc dec asl lsr rol ror bit'.split())
def lines_and_copy_certificates(assembly):
 real=[];refs=collections.Counter();owner=None
 for no,raw in enumerate(assembly.splitlines(),1):
  s=raw.strip()
  if m:=re.match(r'; zeropage_section_begin owner=function:(\S+) kind=code',s):owner=m[1]
  elif s.startswith('; zeropage_section_end'):owner=None
  if not s or s.startswith(';'):continue
  real.append((no,s,owner))
  if m:=re.fullmatch(r'(?:bne|beq|bcc|bcs|bmi|bpl|bvc|bvs|jmp|jsr)\s+(\w+)',s):refs[m[1]]+=1
 cert={}
 for i,(no,s,owner)in enumerate(real):
  if s!='ldx #0'or i+6>=len(real):continue
  seq=[x[1]for x in real[i:i+7]]
  if not seq[1].endswith(':'):continue
  label=seq[1][:-1]
  m1=re.fullmatch(r'lda (\w+(?:\+\d+)?),x',seq[2]);m2=re.fullmatch(r'sta (\w+(?:\+\d+)?),x',seq[3]);m3=re.fullmatch(r'cpx #(\d+)',seq[5])
  if not m1 or not m2 or seq[4]!='inx'or not m3 or seq[6]!='bne '+label:continue
  count=int(m3[1])
  if not 1<=count<=255 or refs[label]!=1:continue
  # Refuse hidden alternate entries/address expressions. Recognizer metadata
  # is based on the complete exact generated loop, not its label spelling.
  mentions=[x for x in real if re.search(r'\b'+re.escape(label)+r'\b',x[1])]
  if len(mentions)!=2:continue
  for j in [2,3]:cert[real[i+j][0]]={'kind':'closed-copy-loop','count':count,'loop_label':label,'owner':owner,'index_min':0,'index_max':count-1,'direction':'ascending','source':m1[1],'destination':m2[1]}
 return real,cert

def run_case(case):
 d=pathlib.Path(case['directory']);inventory=json.load(open(d/'typed-static-facts.json'));program=json.load(open(d/'retained-typed-program.json'));model=json.load(open(d/'actual-canonical-model.json'));assembly=(d/'actual-pre-zp.asm').read_text();bindings={b['label'].lower():b for b in model['bindings']};frames=model['frames'];labels={m[2].lower():int(m[1],16)for line in(d/'before-zp.prg.labels').read_text().splitlines()if(m:=re.fullmatch(r'al ([0-9a-fA-F]+) \.(\S+)',line))};objects={};rootfacts={};byframe=collections.defaultdict(list)
 for r in inventory['roots']:
  b=bindings.get(r['label'].lower())
  if b is None:continue
  frame=frames[b['frame']];identity=str(r['metadata_id']);obj=Object(identity,r['label'],b['frame'],b['offset'],r['width'],frame['domain'],frame['valid']and frame['ordinary_ram']and (frame['upper']<=0xa000 or 0xc000<=frame['lower']and frame['upper']<=0xd000),labels.get(r['label'].lower()));objects[identity]=obj;rootfacts[identity]=r;byframe[obj.frame].append(obj)
 # Compiler scratch/rodata whole-frame objects are never local candidates.
 for i,f in enumerate(frames):
  if f['owner'].startswith('compiler'):
   obj=Object('compiler:'+str(i),f['owner'],i,0,f['bytes'],f['domain'],f['valid']and f['ordinary_ram']);objects[obj.identity]=obj;byframe[i].append(obj)
 owners={o['owner']:o['reason']for o in program['owners']};local=[str(c['root_index'])for c in inventory['cells']if owners.get(c['owner'])is None];zp=json.load(open(d/'proof.prg.zpmap.json')).get('zero_page',{});claims=zp.get('claims',[]);allocated={c['label']for c in claims if c['kind']=='parameter'};params=[i for i,r in rootfacts.items()if r['label']in allocated]
 def resolve(base,offset):
  b=bindings.get(base.lower())
  if not b:return None,None
  candidates=[o for o in byframe[b['frame']]if o.offset<=b['offset']<o.offset+o.size]
  if len(candidates)!=1:return None,None
  root=candidates[0];return root,b['offset']-root.offset+offset
 real,certs=lines_and_copy_certificates(assembly);accesses=[];details=[];code_labels={s[:-1]for _,s,_ in real if s.endswith(':')}
 for no,s,owner in real:
  x=s.split(None,1);op=x[0].lower();operand=x[1]if len(x)>1 else ''
  if op in ('jsr','jmp')and (operand not in code_labels):
   accesses.append(Access(str(no)+':'+s,'unknown'));details.append({'line':no,'owner':owner,'instruction':s,'kind':'unmodeled_control_effect','certificate':None,'note':'Foreign/indirect target memory effects require an actual summary; no implicit runtime no-alias assumption.','access':dataclasses.asdict(accesses[-1])});continue
  if op not in MEM or not operand or operand.startswith('#')or operand=='a':continue
  normalized=re.sub(r'^@w\s+','',operand)
  site=str(no)+':'+s
  if '('in normalized:access=Access(site,'unknown');kind='indirect';note='No instruction/source-expression provenance and access-span certificate; scratch pointer name is not a final-pointee proof.'
  elif m:=re.fullmatch(r'(\w+)(?:\s*([+-])\s*(\d+))?(?:,([xy]))?',normalized):
   off=int(m[3])*(-1 if m[2]=='-'else 1)if m[3]else 0;obj,delta=resolve(m[1],off);indexed=m[4]is not None
   if obj is None:
    # These aliases are fixed policy pointer storage, NOT their pointees. Admit
    # only exact numeric declarations matching the actual fixed claim address.
    literal=re.search(r'^'+re.escape(m[1])+r' = \$([0-9a-fA-F]+)$',assembly,re.M)
    allowed={'zeropage_ptr_tmp','zeropage_string_ptr','zeropage_console_ptr','zeropage_string_dst_ptr','zeropage_string_src_ptr'}
    if m[1]in allowed and literal and not indexed:
     access=Access(site,'absolute',absolute_base=int(literal[1],16)+off);note='Fixed pointer STORAGE bytes, never a pointee-origin proof.'
    else:access=Access(site,'unknown');note='Unresolved canonical base/whole object.'
   else:
    proof=certs.get(no);maximum=proof['index_max']if proof else 255
    access=Access(site,'indexed'if indexed else 'direct',obj.identity,delta,delta+maximum if indexed else delta,1,certificate=proof['kind']if proof else None);note='Exact generated copy loop proves X range.'if proof else 'Indexed range remains 0..255; source/loop/dominance/capture-clobber proof needed.'if indexed else 'Canonical byte access; other-base overlap checked globally.'
   kind='indexed'if indexed else 'direct'
  elif re.fullmatch(r'\$[0-9a-fA-F]+|[0-9]+',normalized):access=Access(site,'absolute',absolute_base=int(normalized[1:],16)if normalized.startswith('$')else int(normalized));kind='absolute';note='Literal full byte footprint, before and possible-ZP-pool checks.'
  else:access=Access(site,'unknown');kind='unparsed';note='Unknown operand, never silently disjoint.'
  accesses.append(access);details.append({'line':no,'owner':owner,'instruction':s,'kind':kind,'certificate':certs.get(no),'note':note,'access':dataclasses.asdict(access)})
 pool=set()
 for r in zp.get('candidate_ranges',[{'addr':2,'size':142}]):pool.update(range(r['addr'],r['addr']+r['size']))
 for r in zp.get('reserved_ranges',[]):pool.difference_update(range(r['addr'],r['addr']+r['size']))
 for c in claims:
  if c['kind']not in ('scratch','parameter'):pool.difference_update(range(c['addr'],c['addr']+c['size']))
 origins=pointer_origins(program,inventory,bindings,objects);allcandidates=list(dict.fromkeys(local+params));decisions=decide(list(objects.values()),allcandidates,accesses,pool,program['layout_observer'],origins['escaped_roots']);result=[]
 for decision in decisions:
  r=rootfacts[decision.identity];reasons=decision.reasons;result.append({'label':r['label'],'owner':r['owner'],'metadata_id':r['metadata_id'],'origin':r['origin'],'width':r['width'],'current_allocated_parameter':r['label']in allocated,'status':'proved_conditional_on_unique_future_ownership'if decision.proved else 'not_proven','reason_counts':dict(collections.Counter(x['reason']for x in reasons)),'obligations':reasons})
 report={'source':case['source'],'status':'read-only-no-placement-authorization','scope':'Actual typed roots, actual canonical pre-ZP model, full byte effects and strict unknown pinning. Exact physical BEFORE labels are diagnostic/absolute-footprint checks only. No guessed after layout, unchecked index bound, native mask or already-safe parameter assumption.','local_candidates':len(local),'actual_parameter_claims':len(params),'proved_local_cells':sum(x['status'].startswith('proved')and x['origin']!='parameter'for x in result),'proved_existing_parameter_cells':sum(x['status'].startswith('proved')and x['current_allocated_parameter']for x in result),'machine_access_counts':dict(collections.Counter(x['kind']for x in details)),'copy_certified_indexed_accesses':len(certs),'pointer_origins':origins,'pointer_origin_certification':'NOT certified: any unresolved out-of-object/unknown write may clobber parameter/local pointer cells. Source root constraints alone are not a machine pointee proof.','decisions':result,'accesses':details}
 (d/'alias-decisions.json').write_text(json.dumps(report,indent=2)+'\n');print(case['name'],'locals',len(local),'allocatedparams',len(params),'proved',report['proved_local_cells'],report['proved_existing_parameter_cells'],'access',report['machine_access_counts'],'copycert',len(certs));return report
if __name__=='__main__':
 cases=json.load(open(B/'case-manifest.json'))['rows'];reports=[run_case(c)for c in cases];(B/'audit-summary.json').write_text(json.dumps({'status':'read-only-proof-frontier','rows':[{k:r[k]for k in ['source','local_candidates','actual_parameter_claims','proved_local_cells','proved_existing_parameter_cells','machine_access_counts','copy_certified_indexed_accesses']}for r in reports]},indent=2)+'\n')
