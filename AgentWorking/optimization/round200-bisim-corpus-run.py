import json,re,subprocess,sys
from pathlib import Path
from audit import labels
sys.path.insert(0,'scripts');from optimization_report import digest
w=Path('build/opt-after/round200');out=w/'bisim';audit=json.loads((out/'corpus-audit.json').read_text());rows=[];errors=[];files=[Path(__file__),out/'corpus.cpp',out/'corpus-compare']
for row in audit['rows']:
 r=json.loads(Path(row['certificate']).read_text());images=list(map(Path,r['images']));labs=[labels(p)for p in images];hooks=[]
 for name,address in labs[0].items():
  if not name.startswith('zeropage_test6502_'):continue
  if name=='zeropage_test6502_pass':v=[0,0,0,0]
  elif m:=re.fullmatch(r'zeropage_test6502_expect_equal_(u8|i8|bool|u16)_[0-9a-fA-F]+_([0-9a-fA-F]+)',name):v=[2 if m[1]=='u16'else 1,int(m[2],16),0,0]
  elif m:=re.fullmatch(r'zeropage_test6502_hit_([0-9a-fA-F]+)',name):v=[3,0,0,int(m[1],16)]
  elif m:=re.fullmatch(r'zeropage_test6502_expect_hit_count_([0-9a-fA-F]+)_([0-9a-fA-F]+)',name):v=[4,int(m[2],16),0,int(m[1],16)]
  elif m:=re.fullmatch(r'zeropage_test6502_expect_mem_u16_([0-9a-fA-F]+)_([0-9a-fA-F]+)_([0-9a-fA-F]+)',name):v=[5,int(m[3],16),int(m[2],16),0]
  elif re.fullmatch(r'zeropage_test6502_fail_[0-9a-fA-F]+',name):v=[6,0,0,0]
  else:raise AssertionError(('unsupported hook',name))
  hooks.append([address,labs[1][name],*v])
 text=' '.join(map(str,[*r['entry'],90,len(r['spans']),len(r['pairs']),len(r['erased']),len(r['events']),len(r['typed_cells']),len(hooks)]))+'\n'
 for data in(hooks,*[r[k]for k in('spans','pairs','erased','events')],[[*c['addresses'],c['width'],int(c['virtual'])]for c in r['typed_cells']]):text+=''.join(' '.join(map(str,line))+'\n'for line in data)
 plan=out/(r['name']+'.txt');plan.write_text(text);q=subprocess.run([str(out/'corpus-compare'),*map(str,images),str(plan)],capture_output=True,text=True);log=plan.with_suffix('.run.log');log.write_text(q.stdout+q.stderr);files.extend([plan,log,Path(row['certificate'])]);print(row['source'],q.returncode,q.stdout or q.stderr,flush=True)
 if q.returncode:errors.append(dict(source=row['source'],returncode=q.returncode,log=str(log)))
 else:rows.append(dict(source=row['source'],observed=json.loads(q.stdout)))
(out/'corpus-proof.json').write_text(json.dumps(dict(status='green'if not errors else'incomplete',rows=rows,pending=errors,sha256={str(p):digest(p)for p in files}),indent=2)+'\n')
