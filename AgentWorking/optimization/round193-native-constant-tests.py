"""Independent staged-constant and source-read certificates reject unsafe edits."""
import copy,json,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
from assignments import symbols
from constant_audit import shape,bind
from readonly_alias import bind as aliases
w=Path('build/opt-after/round193');n=w/'native';out=n/'constant-tests';out.mkdir(exist_ok=True);rows=[];positive=[];files=[Path(__file__),n/'constant_audit.py',n/'source_liveness.py',n/'readonly_alias.py']
for name,variant in [('zeropage-masked-static','static'),('zeropage-masked-stack','stack')]:
 images=[w/('masked-'+phase)/variant/'workload.prg'for phase in('before','after')];texts=[Path(str(p)+'.asm').read_text()for p in images];labs=[symbols(p)for p in images];maps=[json.loads(Path(str(p)+'.zpmap.json').read_text())for p in images];catfile=n/(name+'-parameters.json');catalog=json.loads(catfile.read_text());plan=shape(*texts);base=bind(texts,labs,maps,catalog);assert base['constant_destinations']>=1 and base['removed_loads']>=2;fold=plan['folds'][0];ram=next(r for r in plan['drops']if r['op']=='ldx'and r['arg']=='workload_run_tagged+1');seed=next(r for r in plan['drops']if r['op']=='lda'and r['arg']=='workload_run_seed');files.append(catfile)
 for mutation in('wrong-constant','wrong-mask','wrong-target','interior-entry','virtual-x-consumer','unknown-source-consumer','flags-consumer','volatile-read','numeric-ram-read','indirect-read','indexed-read','hardware-observer','image-observer','public-module','source-address'):
  ts=[t.splitlines()for t in texts];ls=copy.deepcopy(labs);ms=copy.deepcopy(maps);cat=copy.deepcopy(catalog)
  if mutation=='wrong-constant':ts[1][fold['new_line']]='    ldx #1'
  elif mutation=='wrong-mask':ts[0][fold['old_line']]='    and #1'
  elif mutation=='wrong-target':ts[1][fold['new_line']]='    ldy #0'
  elif mutation=='interior-entry':ts[0].insert(fold['old_line']+1,'interior:');ts[1].insert(fold['new_line']+1,'interior:')
  elif mutation in('virtual-x-consumer','unknown-source-consumer','flags-consumer'):
   line={'virtual-x-consumer':'    ; zeropage_private_local_store owner=workload_run binding=tagged label=workload_run_tagged byte=1 register=x','unknown-source-consumer':'    ; zeropage_future_observer register=x','flags-consumer':'    php'}[mutation]
   # This insertion is after the old removed high load and before its low
   # load, in both phases. It must close the old X/NZ def-use proof.
   ts[0].insert(ram['old_line']+1,line)
   after_low=next(i for i,line2 in enumerate(ts[1])if i>40 and line2.strip()=='lda workload_run_tagged');ts[1].insert(after_low,line)
  elif mutation in('volatile-read','numeric-ram-read','indirect-read','indexed-read'):
   arg={'volatile-read':'$d020','numeric-ram-read':'$c100','indirect-read':'(zeropage_ptr_tmp),y','indexed-read':'workload_run_seed,x'}[mutation];ts[0][seed['old_line']]='    lda '+arg
  elif mutation=='hardware-observer':cat['stack_unobserved']=False
  elif mutation=='image-observer':cat['image_unobserved']=False
  elif mutation=='public-module':cat['closed_program']=False
  else:ls[0]['workload_run_seed']=0xd020
  try:bind(['\n'.join(v)+'\n'for v in ts],ls,ms,cat)
  except(AssertionError,KeyError)as e:rows.append(dict(profile=name,mutation=mutation,rejected=True,reason=str(e)))
  else:raise AssertionError(('unsafe staged constant accepted',name,mutation))
 if variant=='static':
  cert=aliases(texts,labs,maps,catalog);partial=next(r for r in cert['aliases']if r['read_mask']==1);assert partial['existing']and partial['snapshot'][0]['kind']=='masked-high'and partial['snapshot'][1]['kind']=='folded-high'and not partial['raw_cpu_producers_retained']and partial['raw_cpu_state_at_snapshot_preserved'];positive.append(dict(profile=name,case='rebound-folded-producer-and-full-snapshot',accepted=True))
 files.extend(Path(str(p)+s)for p in images for s in('','.asm','.labels','.zpmap.json'))
# Preserve full snapshots and actual read guards after producer folding.
images=[w/'masked-before/static/workload.prg',w/'masked-after/static/workload.prg'];name='zeropage-masked-static';plan=n/(name+'.txt');lines=plan.read_text().splitlines();readpos=next(i for i,line in enumerate(lines)if line.startswith('READS '));size=int(lines[readpos].split()[1]);points=[list(map(int,line.split()))for line in lines[readpos+1:readpos+1+size]];assign=json.loads((n/(name+'-assignments.json')).read_text());ci=next(i for i,c in enumerate(assign['cells'])if c['name']=='workload_step_input');runtime=[]
for mutation in('missing-new-read','wrong-source-cell','wrong-full-high-snapshot'):
 bad=copy.deepcopy(points);body=lines.copy()
 if mutation=='missing-new-read':bad=[p for p in bad if not(p[0]==1 and p[2]==ci)]
 elif mutation=='wrong-source-cell':next(p for p in bad if p[0]==1 and p[2]==ci)[2]=next(i for i,c in enumerate(assign['cells'])if i!=ci and c['size']==2)
 else:
  header=list(map(int,body[0].split()));offset=1+header[-2]
  for _ in range(header[-1]):offset+=1+int(body[offset].split()[-1])
  counts=list(map(int,body[offset].split()));start=offset+1+counts[0];candidates=[i for i in range(start,start+counts[1])if(p:=list(map(int,body[i].split())))[0]==1 and p[2]==ci and p[3]==1];assert len(candidates)==1;index=candidates[0];point=list(map(int,body[index].split()));assert point[4]==1;point[4]=0;body[index]=' '.join(map(str,point))
 body=body[:readpos]+['READS '+str(len(bad))]+[' '.join(map(str,p))for p in bad]
 for engine in('compare','compare-public'):
  path=out/(mutation+'-'+engine+'.txt');path.write_text('\n'.join(body)+('\n0\n'if engine=='compare-public'else'\n'));q=subprocess.run([str(n/engine),*map(str,images),str(path)],capture_output=True,text=True);log=path.with_suffix('.log');log.write_text(q.stdout+q.stderr);assert q.returncode in(5,6),(mutation,engine,q.returncode,q.stderr);files.extend((path,log));runtime.append(dict(mutation=mutation,engine=engine,rejected=True,code=q.returncode))
files.extend((plan,n/(name+'-assignments.json'),n/'compare',n/'compare.cpp',n/'compare-public',n/'compare-public.cpp'))
(out/'proof.json').write_text(json.dumps(dict(status='green',negative_cases=len(rows),positive_cases=len(positive),runtime_negative_cases=len(runtime),runtime=runtime,rows=rows,positive=positive,method='Both conventions reject changed constants/masks/destinations, internal control entry, old X/NZ consumers, unknown source events, volatile/numeric/indirect/indexed reads, observer/privacy failures and false owned addresses. Actual ordinary addresses and staged independent source def-use proofs remain mandatory. Static retained low-read alias rebinds the original hardware packet and new folded high literal while preserving its complete A/X snapshot; physical producer spelling is allowed to change only under the independent constant certificate.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n');print(len(rows),'staged constant negatives;',len(positive),'folded-snapshot positive;',len(runtime),'runtime full-snapshot/read negatives')
