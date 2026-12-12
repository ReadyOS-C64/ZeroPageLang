"""Exact same-line store/declaration elision with real typed register publications."""
import re,sys
from pathlib import Path
import importlib.util
spec=importlib.util.spec_from_file_location('r203_alias_shape',Path('build/opt-after/round203/proof/alias_shape.py'));shared=importlib.util.module_from_spec(spec);spec.loader.exec_module(shared)
logical,Purity,PARAM,ELIDED,records=shared.logical,shared.Purity,shared.PARAM,shared.ELIDED,shared.records

def shape(before,after):
 old,new=before.splitlines(),after.splitlines();assert len(old)==len(new);fresh={}
 for i,line in enumerate(new):
  m=ELIDED.fullmatch(line)
  if not m or old[i].strip()==line.strip():continue
  owner,binding,label,width=m.groups();width=int(width);assert label==owner+'_'+binding and label not in fresh and old[i].strip()==label+':'and old[i+1].strip()==('.byte 0'if width==1 else'.word 0')and new[i+1].strip()=='; zeropage_elided_static_allocation';fresh[label]=dict(owner=owner,binding=binding,label=label,width=width,allocation=[i,i+1],stores=[],caller=None)
 assert fresh
 for i,(a,b)in enumerate(zip(old,new,strict=True)):
  if a.strip()==b.strip():continue
  if any(i in r['allocation']for r in fresh.values()):continue
  m=PARAM.fullmatch(b);assert m and m[4]in fresh,('uncertified edit',i,a,b);r=fresh[m[4]];caller,owner,binding,label,byte,reg=m.groups();byte=int(byte);assert(owner,binding)==(r['owner'],r['binding'])and byte<r['width']and reg=='ax'[byte]and a.strip()=='st'+reg+' '+label+('+1'if byte else'');assert r['caller']in(None,caller);r['caller']=caller;r['stores'].append((i,i,byte))
 for r in fresh.values():assert len(r['stores'])==r['width']and [x[2]for x in r['stores']]==list(range(r['width']))and(r['width']==1 or r['stores'][1][0]==r['stores'][0][0]+1)
 aliases=[records(t)for t in(before,after)];assert aliases[0]==aliases[1]
 for graph in aliases:
  for r in graph.values():assert r['label']not in fresh and r['actual']not in fresh
 return dict(fresh=fresh,all=aliases[1],mapping={i:i for i in range(len(old))})
