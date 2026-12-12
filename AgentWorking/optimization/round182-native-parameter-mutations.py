"""Falsify new parameter certificates and their actual runtime publications."""
import copy,json,re,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts')
from optimization_report import digest
from parameter_proof import audit
def labels(p):return {m[2]:int(m[1],16)for line in Path(str(p)+'.labels').read_text().splitlines()if(m:=re.fullmatch(r'al ([0-9a-fA-F]+) \.(.+)',line))}
w=Path('build/opt-after/round182');n=w/'native';p=n/'parameter-mutations';p.mkdir(exist_ok=True)
name='primary-zeropage-static-leaf';manifest=n/(name+'-assignments.json');m=json.loads(manifest.read_text());plan=n/(name+'.txt')
images=[Path('build/opt-after/round181/calls/artifacts/zeropage-static/leaf/workload.prg'),w/'calls/artifacts/zeropage-static/leaf/workload.prg']
files=[Path(__file__),n/'parameter_proof.py',n/'compare.cpp',n/'compare',manifest,plan,*images];rows=[]
lines=plan.read_text().splitlines();head=list(map(int,lines[0].split()));countline=1+head[13]
for _ in range(head[14]):countline+=1+int(lines[countline].split()[-1])
counts=list(map(int,lines[countline].split()));start=countline+1+counts[0]
target=next(i for i,r in enumerate(m['markers'])if r[0]==1 and m['cells'][r[2]]['name']=='workload_step_input' and r[3]==0)
assert m['cells'][m['markers'][target][2]]['source_origin']=='parameter'
for kind in('wrong-register','missing-publication'):
 mutated=list(lines);numbers=list(counts)
 if kind=='wrong-register':v=mutated[start+target].split();assert v[4]=='0';v[4]='1';mutated[start+target]=' '.join(v)
 else:del mutated[start+target];numbers[1]-=1;mutated[countline]=' '.join(map(str,numbers))
 bad=p/(kind+'.txt');bad.write_text('\n'.join(mutated)+'\n');q=subprocess.run([str(n/'compare'),*map(str,images),str(bad)],capture_output=True,text=True);log=p/(kind+'.log');log.write_text(q.stdout+q.stderr)
 assert q.returncode==5 and 'assignments_equal=0 calls_equal=1 bus_equal=1'in q.stderr,q.stderr
 for reg in('A','X','Y','P'):
  a,b=map(int,re.search(reg+r'=(\d+)/(\d+)',q.stderr).groups());assert a==b
 a,b=map(int,re.search(r'result=(\d+) expected=(\d+)',q.stderr).groups());assert a==b
 files.extend((bad,log));rows.append(dict(name=kind,detected=True,final_result_registers_calls_and_io_equal=True))
texts=[Path(str(i)+'.asm').read_text()for i in images];labs=[labels(i)for i in images];maps=[json.loads(Path(str(i)+'.zpmap.json').read_text())for i in images]
catalog_path=n/(name+'-parameters.json');catalog=json.loads(catalog_path.read_text());files.append(catalog_path)
base=audit(texts,labs,maps,catalog);assert base['proof']['reclaimed_bytes']==2 and base['proof']['removed_stores']==2
negative=[]
for kind in('wrong-caller','public-root','width','missing-byte','read','address-escape','real-callee','allocation-width','duplicate-inline','unsupported-type'):
 t=list(texts);c=copy.deepcopy(catalog)
 if kind=='wrong-caller':t[1]=t[1].replace('caller=workload_run owner=workload_step','caller=benchmark owner=workload_step')
 elif kind=='public-root':next(f for f in c['functions']if f['name']=='workload_step')['root_reason']='source_export'
 elif kind=='width':next(f for f in c['parameters']if f['label']=='workload_step_input')['width']=1
 elif kind=='missing-byte':t[1]=re.sub(r'^.*zeropage_private_parameter_store .*byte=1.*\n','',t[1],flags=re.M)
 elif kind=='read':t[0]=t[0].replace('    sta workload_step_input\n','    sta workload_step_input\n    lda workload_step_input\n')
 elif kind=='address-escape':t[0]+='alias = workload_step_input\n'
 elif kind=='real-callee':t[0]+='    jsr workload_step\n'
 elif kind=='allocation-width':t[1]=t[1].replace('label=workload_step_input width=2','label=workload_step_input width=1')
 elif kind=='duplicate-inline':t[1]=t[1].replace('; zeropage_inline_begin function=workload_step','; zeropage_inline_begin function=workload_step\n; zeropage_inline_begin function=workload_step')
 elif kind=='unsupported-type':next(f for f in c['parameters']if f['label']=='workload_step_input').update(type_kind='custom',enum_scalar=False)
 try:audit(t,labs,maps,c)
 except(AssertionError,KeyError):negative.append(kind)
 else:raise AssertionError(('certificate accepted mutation',kind))
assert len(negative)==10
(p/'proof.json').write_text(json.dumps(dict(status='green',runtime_mutations=len(rows),certificate_mutations=len(negative),rows=rows,certificate_rejections=negative,method='Two corruptions of actual caller-side logical parameter events must fail native source verification while raw ABI, calls, IO and final result still agree. Ten independent typed declaration/ownership/read/interface/allocation certificate corruptions must be rejected before execution. Original production images are unchanged.',sha256={str(f):digest(f)for f in files}),indent=2)+'\n')
print('two runtime publication corruptions and ten parameter certificate corruptions rejected')
