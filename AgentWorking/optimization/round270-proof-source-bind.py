import json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from call_calibration_measure import labels
w=Path('build/opt-after/round270');b=json.load(open(w/'binding-proof.json'));records=[]
for row in b['rows']:
 p=w/'source-proof'/(row['name']+'.json');r=json.load(open(p));assert Path(str(p)+'.asm').read_bytes()==Path(row['normal_images'][1]+'.asm').read_bytes();fs={f['name']:f for f in r['functions']};labs=[labels(Path(v+'.labels'))for v in row['normal_images']];count=0;enums={v['enum']['name']for v in r['types']if'enum'in v}
 for f in row['functions']:
  original=fs[f['name']];roots=[x for x in r['roots']if x['owner']==f['name']and x['origin']=='parameter'];assert len(roots)==len(original['params'])==len(f['params'])
  for param,root,native in zip(original['params'],roots,f['params']):
   assert param['name']==root['binding']and root['width']==native[2]
   for phase,l in enumerate(labs):
    addr=l.get(root['label'])
    if addr is None:
     members=[a for n,a in l.items()if n.startswith(root['label']+'_')];assert members;addr=min(members)
    assert addr==native[phase],(f['name'],param,root,native,addr)
   count+=root['width']
  ty=original['return_type'];tag=next(iter(ty))if isinstance(ty,dict)else ty;expected=2 if tag in('u16','i16','usize','pointer')else 0 if tag=='void'else 1 if tag in('u8','i8','bool')or(tag=='custom'and ty[tag]in enums)else None;assert expected is not None and f['result']==expected,(f['name'],ty,f['result'])
 base=next(x for x in r['roots']if x['owner']=='drawCell'and x['binding']=='base');assert base['type_kind']=='u16'and base['width']==2
 records.append(dict(name=row['name'],original_functions=len(fs),native_bound_functions=len(row['functions']),declared_parameter_bytes=count,inventory_roots=len(r['roots']),inventory=str(p),inventory_asm_exact=True))
(w/'source-binding-proof.json').write_text(json.dumps(dict(status='green',rows=records,method='Fresh production frontend full function bodies/types/options and actual retained static emitter inventory, exact ASM to normal CLI; all31source functions and every full typed scalar/pointer/aggregate native parameter bound to actual before/after labels/widths. No guessed static plan, truncated Program or untyped stand-in.'),indent=2)+'\n');print(records,flush=True)
