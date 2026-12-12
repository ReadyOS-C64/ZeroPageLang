"""Reject broken source publications; preserve snapshot lifetimes and read checks."""
import copy,json,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
from assignments import symbols
from readonly_alias import bind
w=Path('build/opt-after/round190');n=w/'native';out=n/'publication-tests';out.mkdir(exist_ok=True);name='primary-zeropage-static-nested';images=[Path('build/opt-after/round189/calls/artifacts/zeropage-static/nested/workload.prg'),w/'calls/artifacts/zeropage-static/nested/workload.prg'];texts=[Path(str(p)+'.asm').read_text()for p in images];labs=[symbols(p)for p in images];maps=[json.loads(Path(str(p)+'.zpmap.json').read_text())for p in images];catalog_path=n/(name+'-parameters.json');catalog=json.loads(catalog_path.read_text());baseline=bind(texts,labs,maps,catalog);r=next(row for row in baseline['aliases']if not row['existing']);assert r['snapshot']['kind']=='publication';actual,formal=r['actual'],r['label'];rows=[];positive=[];files=[Path(__file__),n/'readonly_alias.py',n/'compare',n/'compare.cpp',n/'compare-public',n/'compare-public.cpp',catalog_path]
for mutation in('public','image-observer','hardware-observer','configured-callee','wrong-source-type','wrong-parameter-type','wrong-source-owner','high-register','high-offset','low-offset','reversed-publication','interleaved-register','interleaved-label','interleaved-stack','interleaved-call','caller-low-clobber','caller-high-clobber','body-call','body-entry','wrong-formal-register','missing-parameter-byte','wrong-read-byte','numeric-formal-read','address-escape','formal-alias','actual-alias'):
 c=copy.deepcopy(catalog);l=copy.deepcopy(labs);m=copy.deepcopy(maps);ls=[t.splitlines()for t in texts]
 if mutation=='public':c['closed_program']=False
 elif mutation=='image-observer':c['image_unobserved']=False
 elif mutation=='hardware-observer':c['stack_unobserved']=False
 elif mutation=='configured-callee':next(f for f in c['functions']if f['name']==r['owner'])['root_reason']='explicit_abi_policy'
 elif mutation=='wrong-source-type':next(v for v in c['cells']if v['label']==actual)['type_kind']='i16'
 elif mutation=='wrong-parameter-type':next(v for v in c['parameters']if v['label']==formal)['type_kind']='i16'
 elif mutation=='wrong-source-owner':next(v for v in c['cells']if v['label']==actual)['owner']='other'
 elif mutation in('high-register','high-offset','low-offset','reversed-publication'):
  for phase in(0,1):
   first=r['stores'][0][phase]
   if mutation=='high-register':ls[phase][first-1]='    sty '+actual+'+1'
   elif mutation=='high-offset':ls[phase][first-1]='    stx '+actual+'+2'
   elif mutation=='low-offset':ls[phase][first-2]='    sta '+actual+'+1'
   else:ls[phase][first-2:first]=list(reversed(ls[phase][first-2:first]))
 elif mutation.startswith('interleaved-'):
  body={'interleaved-register':['    inx'],'interleaved-label':['publication_entry:'],'interleaved-stack':['    pha','    pla'],'interleaved-call':['    jsr workload_run']}[mutation]
  for phase in(0,1):first=r['stores'][0][phase];ls[phase][first:first]=body
 elif mutation in('caller-low-clobber','caller-high-clobber','body-call','body-entry'):
  body={'caller-low-clobber':'    inc '+actual,'caller-high-clobber':'    inc '+actual+'+1','body-call':'    jsr workload_run','body-entry':'publication_body_entry:'}[mutation]
  for phase in(0,1):first=next(i for i,line in enumerate(ls[phase])if line.strip()=='; zeropage_inline_begin function='+r['owner']);ls[phase].insert(first+1,body)
 elif mutation=='wrong-formal-register':i=r['stores'][0][1];ls[1][i]=ls[1][i].replace('register=a','register=y')
 elif mutation=='missing-parameter-byte':del ls[1][r['stores'][1][1]]
 elif mutation=='wrong-read-byte':i=r['reads'][0][1];ls[1][i]='    adc '+actual+'+1'
 elif mutation=='numeric-formal-read':
  for phase in(0,1):ls[phase].append('    lda $'+format(labs[0][formal],'x'))
 elif mutation=='address-escape':
  for phase in(0,1):ls[phase].append('escaped = '+formal)
 elif mutation in('formal-alias','actual-alias'):
  label=formal if mutation=='formal-alias'else actual;l[0]['publication_alias']=l[0][label];next(s for s in m[0]['sections']if label in s['labels'])['labels'].append('publication_alias')
 changed=['\n'.join(lines)+'\n'for lines in ls]
 try:bind(changed,l,m,c)
 except(AssertionError,KeyError)as e:rows.append(dict(mutation=mutation,rejected=True,reason=str(e)))
 else:raise AssertionError(('broken publication certificate accepted',mutation))
# The proof is independent of how A/X were calculated, and ends after the last
# inlined read. These common changes are valid alias-equivalence premises.
for case in('arbitrary-AX','later-caller-publication'):
 ls=[t.splitlines()for t in texts]
 for phase in(0,1):
  if case=='arbitrary-AX':first=r['stores'][0][phase]-2;ls[phase][first:first]=['    lda #37','    ldx #143','    sec']
  else:first=next(i for i,line in enumerate(ls[phase])if line.strip()=='; zeropage_inline_end function='+r['owner']);ls[phase].insert(first+1,'    inc '+actual)
 certificate=bind(['\n'.join(lines)+'\n'for lines in ls],labs,maps,catalog);assert certificate['proof']['coalesced_parameters']==1;positive.append(dict(case=case,accepted=True))
plan=n/(name+'.txt');lines=plan.read_text().splitlines();pos=next(i for i,line in enumerate(lines)if line.startswith('READS '));count=int(lines[pos].split()[1]);points=[list(map(int,line.split()))for line in lines[pos+1:pos+1+count]];assert len(points)==4;runtime=[]
for mutation in('missing-old-read','missing-new-read','wrong-snapshot-byte','wrong-source-cell'):
 bad=copy.deepcopy(points)
 if mutation=='missing-old-read':bad=[v for v in bad if not(v[0]==0 and v[3]==0)]
 elif mutation=='missing-new-read':bad=[v for v in bad if not(v[0]==1 and v[3]==0)]
 elif mutation=='wrong-snapshot-byte':next(v for v in bad if v[0]==1 and v[3]==0)[3]=1
 else:next(v for v in bad if v[0]==1 and v[3]==0)[2]=0
 path=out/(mutation+'.txt');path.write_text('\n'.join(lines[:pos]+['READS '+str(len(bad))]+[' '.join(map(str,row))for row in bad])+'\n');files.append(path)
 for engine in('compare','compare-public'):
  current=path
  if engine=='compare-public':current=out/(mutation+'-strong.txt');current.write_text(path.read_text()+'0\n');files.append(current)
  q=subprocess.run([str(n/engine),*map(str,images),str(current)],capture_output=True,text=True);log=out/(mutation+'-'+engine+'.log');log.write_text(q.stdout+q.stderr);files.append(log);assert q.returncode in(5,6),(mutation,engine,q.returncode,q.stderr);runtime.append(dict(mutation=mutation,engine=engine,rejected=True,code=q.returncode))
files.extend([plan,*[Path(str(p)+s)for p in images for s in('','.asm','.labels','.zpmap.json')]])
(out/'proof.json').write_text(json.dumps(dict(status='green',negative_cases=len(rows),positive_cases=len(positive),runtime_negative_cases=len(runtime),rows=rows,positive=positive,runtime=runtime,method='Actual new nested publication certificate rejects incomplete/mismatched/interleaved producers, raw register changes, lifetime mutations, entries/calls, type/privacy and address/alias failures. Arbitrary A/X producers and post-inline caller writes are accepted. Both unchanged native engines reject missing or corrupted actual snapshot-read points. The caller STA/STX remains; only complete formal stores/data disappear.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n');print(len(rows),'false publication premises and',len(runtime),'runtime read protocols rejected;',len(positive),'positive controls accepted')
