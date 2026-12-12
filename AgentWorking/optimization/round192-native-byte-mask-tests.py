"""Reject false byte footprints, incomplete producers and corrupt full snapshots."""
import copy,json,re,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
from assignments import symbols
from readonly_alias import bind
w=Path('build/opt-after/round192');n=w/'native';out=n/'byte-mask-tests';out.mkdir(exist_ok=True);rows=[];runtime=[];positive=[];files=[Path(__file__),n/'readonly_alias.py',n/'compare',n/'compare.cpp',n/'compare-public',n/'compare-public.cpp']
for name,images,kind in [('primary-zeropage-static-nested',[Path('build/opt-after/round191/calls/artifacts/zeropage-static/nested/workload.prg'),w/'calls/artifacts/zeropage-static/nested/workload.prg'],'literal-high'),('zeropage-masked-static',[w/'masked-before/static/workload.prg',w/'masked-after/static/workload.prg'],'masked-high')]:
 texts=[Path(str(p)+'.asm').read_text()for p in images];labs=[symbols(p)for p in images];maps=[json.loads(Path(str(p)+'.zpmap.json').read_text())for p in images];catfile=n/(name+'-parameters.json');catalog=json.loads(catfile.read_text());baseline=bind(texts,labs,maps,catalog);r=next(a for a in baseline['aliases']if not a['existing']);assert r['read_mask']==1 and r['snapshot']['kind']==kind;formal,actual=r['label'],r['actual'];files.append(catfile)
 for mutation in('public','configured','image-observer','hardware-observer','source-type','formal-type','mask-three','full-word-tag','wrong-low-load','high-memory-read','wrong-new-byte','numeric-high-read','address-escape','caller-low-write','caller-high-write','body-entry','missing-low','missing-high','wrong-high-register','intervening-register','producer-entry','producer-flags'):
  c=copy.deepcopy(catalog);ls=[t.splitlines()for t in texts]
  if mutation in('public','image-observer','hardware-observer'):c[{'public':'closed_program','image-observer':'image_unobserved','hardware-observer':'stack_unobserved'}[mutation]]=False
  elif mutation=='configured':next(f for f in c['functions']if f['name']==r['owner'])['root_reason']='explicit_abi_policy'
  elif mutation in('source-type','formal-type'):next(p for p in c['cells'if mutation=='source-type'else'parameters']if p['label']==(actual if mutation=='source-type'else formal))['type_kind']='i16'
  elif mutation in('mask-three','full-word-tag'):
   index=r['line'];ls[1][index]=ls[1][index].replace('read_mask=1','read_mask=3')if mutation=='mask-three'else ls[1][index].replace('_byte_alias','_alias').replace(' read_mask=1','')
  elif mutation=='wrong-new-byte':index=r['reads'][0][1];ls[1][index]=ls[1][index].replace(actual,actual+'+1')
  elif mutation in('missing-low','missing-high','wrong-high-register'):
   index=r['stores'][0 if mutation=='missing-low'else 1][1]
   if mutation=='wrong-high-register':ls[1][index]=ls[1][index].replace('register=x','register=a')
   else:del ls[1][index]
  else:
   for phase in(0,1):
    first=r['stores'][0][phase];begin=next(i for i,line in enumerate(ls[phase])if line.strip()=='; zeropage_inline_begin function='+r['owner'])
    if mutation=='wrong-low-load':index=first-(1 if kind=='literal-high'else 6);ls[phase][index]='    lda '+actual+'+1'
    elif mutation=='high-memory-read':index=r['reads'][0][phase];ls[phase][index]=ls[phase][index].replace(formal if phase==0 else actual,(formal if phase==0 else actual)+'+1')
    elif mutation=='numeric-high-read':ls[phase].insert(begin+1,'    lda $'+format(labs[0][formal]+1,'x'))
    elif mutation=='address-escape':ls[phase].append('escaped = '+formal)
    elif mutation in('caller-low-write','caller-high-write'):ls[phase].insert(begin+1,'    inc '+actual+(''if mutation=='caller-low-write'else'+1'))
    elif mutation=='body-entry':ls[phase].insert(begin+1,'body_entry:')
    elif mutation=='intervening-register':ls[phase].insert(first,'    inx')
    elif mutation=='producer-entry':ls[phase].insert(first-1,'producer_entry:')
    elif mutation=='producer-flags':
     if kind=='literal-high':ls[phase][first-2]='    ldx #<'+actual
     else:ls[phase][first-5]='    php'
  try:bind(['\n'.join(v)+'\n'for v in ls],labs,maps,c)
  except(AssertionError,KeyError)as e:rows.append(dict(profile=name,mutation=mutation,rejected=True,reason=str(e)))
  else:raise AssertionError(('false byte proof accepted',name,mutation))
 # Retain arbitrary high-byte source state; full snapshot producers are still
 # real machine instructions. Subsequent caller writes are outside this window.
 ls=[t.splitlines()for t in texts]
 for phase in(0,1):end=next(i for i,line in enumerate(ls[phase])if line.strip()=='; zeropage_inline_end function='+r['owner']);ls[phase].insert(end+1,'    inc '+actual+'+1')
 assert bind(['\n'.join(v)+'\n'for v in ls],labs,maps,catalog)['proof']['coalesced_low_parameters']==1;positive.append(dict(profile=name,case='later-caller-high-publication',accepted=True))
 plan=n/(name+'.txt');base=plan.read_text().splitlines();readpos=next(i for i,line in enumerate(base)if line.startswith('READS '));readcount=int(base[readpos].split()[1]);points=[list(map(int,line.split()))for line in base[readpos+1:readpos+1+readcount]];assign=json.loads((n/(name+'-assignments.json')).read_text());ci=next(i for i,cell in enumerate(assign['cells'])if cell['name']==formal)
 for mutation in('missing-old-read','missing-new-read','wrong-shadow-byte','wrong-source-cell','wrong-full-high-snapshot'):
  bad=copy.deepcopy(points);lines=base.copy()
  if mutation.startswith('missing-'):phase=0 if mutation=='missing-old-read'else 1;bad=[p for p in bad if not(p[0]==phase and p[2]==ci)]
  elif mutation=='wrong-shadow-byte':next(p for p in bad if p[0]==1 and p[2]==ci)[3]=1
  elif mutation=='wrong-source-cell':next(p for p in bad if p[0]==1 and p[2]==ci)[2]=next(i for i,cell in enumerate(assign['cells'])if i!=ci and cell['size']==2)
  else:
   header=list(map(int,lines[0].split()));offset=1+header[-2]
   for _ in range(header[-1]):offset+=1+int(lines[offset].split()[-1])
   counts=list(map(int,lines[offset].split()));start=offset+1+counts[0]
   candidates=[i for i in range(start,start+counts[1])if (p:=list(map(int,lines[i].split())))[0]==1 and p[2]==ci and p[3]==1];assert len(candidates)==1;index=candidates[0];p=list(map(int,lines[index].split()));assert p[4]==1;p[4]=0;lines[index]=' '.join(map(str,p))
  lines=lines[:readpos]+['READS '+str(len(bad))]+[' '.join(map(str,p))for p in bad]
  for engine in('compare','compare-public'):
   path=out/(name+'-'+mutation+'-'+engine+'.txt');path.write_text('\n'.join(lines)+ ('\n0\n'if engine=='compare-public'else'\n'));q=subprocess.run([str(n/engine),*map(str,images),str(path)],capture_output=True,text=True);log=path.with_suffix('.log');log.write_text(q.stdout+q.stderr);assert q.returncode in(5,6),(name,mutation,engine,q.returncode,q.stderr);files.extend((path,log));runtime.append(dict(profile=name,mutation=mutation,engine=engine,rejected=True,code=q.returncode))
 files.extend([plan,n/(name+'-assignments.json'),*[Path(str(p)+s)for p in images for s in('','.asm','.labels','.zpmap.json')]])
(out/'proof.json').write_text(json.dumps(dict(status='green',negative_cases=len(rows),runtime_negative_cases=len(runtime),positive_cases=len(positive),rows=rows,runtime=runtime,positive=positive,method='Both literal-high and retained mask-packet source profiles independently reject high-byte reads, false full-word claims, wrong masks/types/privacy, incomplete or interleaved snapshots/producers, caller mutations and escapes. Unchanged core/strong engines reject missing/wrong actual read points and corruption of the complete high-byte virtual snapshot even though no physical high-byte read remains. Later caller publication is legal; snapshot values are not aliases of mutable caller storage.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n');print(len(rows),'false byte premises;',len(runtime),'runtime read/full-snapshot negatives;',len(positive),'positive controls')
