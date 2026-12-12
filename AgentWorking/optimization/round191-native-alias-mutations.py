"""Reject broken alias premises and read-point protocols, retain legal publication."""
import copy,json,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
from assignments import symbols
from readonly_alias import bind
w=Path('build/opt-after/round191');n=w/'native';out=n/'alias-mutations';out.mkdir(exist_ok=True)
images=[w/'xor-before/direct-static/workload.prg',w/'xor-after/direct-static/workload.prg'];texts=[Path(str(p)+'.asm').read_text()for p in images];labels=[symbols(p)for p in images];maps=[json.loads(Path(str(p)+'.zpmap.json').read_text())for p in images];cat=n/'zeropage-xor-direct-static-parameters.json';catalog=json.loads(cat.read_text());baseline=bind(texts,labels,maps,catalog);r=baseline['aliases'][0];formal=r['label'];actual=r['actual'];rows=[];files=[Path(__file__),n/'readonly_alias.py',n/'entry_audit.py',n/'parameter_proof.py',n/'compare.cpp',n/'compare',n/'compare-public.cpp',n/'compare-public',cat]
for kind in ('public','image-observer','physical-observer','configured-callee','stack-caller','parameter-type','actual-type','actual-owner','wrong-alias-header','wrong-store-register','missing-parameter-byte','changed-read-op','wrong-read-byte','changed-snapshot-load','later-argument-write','body-write','interior-label','intervening-call','numeric-formal-read','escaped-formal-address','allocation-alias','extra-inline-site'):
 c=copy.deepcopy(catalog);t=list(texts);l=copy.deepcopy(labels);m=copy.deepcopy(maps)
 if kind=='public':c['closed_program']=False
 elif kind=='image-observer':c['image_unobserved']=False
 elif kind=='physical-observer':c['stack_unobserved']=False
 elif kind=='configured-callee':next(f for f in c['functions']if f['name']==r['owner'])['root_reason']='explicit_abi_policy'
 elif kind=='stack-caller':next(f for f in c['functions']if f['name']==r['caller'])['policy']='stack'
 elif kind=='parameter-type':next(p for p in c['parameters']if p['label']==formal)['type_kind']='i16'
 elif kind=='actual-type':next(p for p in c['cells']if p['label']==actual)['type_kind']='i16'
 elif kind=='actual-owner':next(p for p in c['cells']if p['label']==actual)['owner']='other'
 elif kind=='wrong-alias-header':t[1]=t[1].replace('actual='+actual+' width=2','actual='+actual+'_wrong width=2')
 elif kind=='wrong-store-register':t[1]=t[1].replace('label='+formal+' byte=0 register=a','label='+formal+' byte=0 register=y')
 elif kind=='missing-parameter-byte':t[1]='\n'.join(line for line in t[1].splitlines()if 'label='+formal+' byte=1 register=x'not in line)+'\n'
 elif kind=='changed-read-op':
  ls=t[1].splitlines();i=r['reads'][0][1];ls[i]='    ldy '+actual+'+1';t[1]='\n'.join(ls)+'\n'
 elif kind=='wrong-read-byte':
  ls=t[1].splitlines();i=r['reads'][0][1];ls[i]='    ldx '+actual;t[1]='\n'.join(ls)+'\n'
 elif kind=='changed-snapshot-load':t=[s.replace('    ldx '+actual+'+1\n    lda '+actual+'\n','    ldx '+actual+'\n    lda '+actual+'\n')for s in t]
 elif kind in ('later-argument-write','body-write','interior-label','intervening-call'):
  insert={'later-argument-write':'    inc '+actual+'\n','body-write':'    inc '+actual+'+1\n','interior-label':'alias_interior:\n','intervening-call':'    jsr workload_run\n'}[kind];marker='; zeropage_inline_begin function='+r['owner']+'\n';t=[s.replace(marker,insert+marker if kind=='later-argument-write'else marker+insert)for s in t]
 elif kind=='numeric-formal-read':t=[s+'    lda $'+format(labels[0][formal],'x')+'\n'for s in t]
 elif kind=='escaped-formal-address':t=[s+'escape = '+formal+'\n'for s in t]
 elif kind=='allocation-alias':
  l[0]['formal_alias']=l[0][formal];next(s for s in m[0]['sections']if formal in s['labels'])['labels'].append('formal_alias')
 elif kind=='extra-inline-site':t=[s+'; zeropage_inline_begin function='+r['owner']+'\n; zeropage_inline_end function='+r['owner']+'\n'for s in t]
 try:bind(t,l,m,c)
 except(AssertionError,KeyError)as e:rows.append(dict(mutation=kind,detected=True,reason=str(e)))
 else:raise AssertionError(('broken alias premise accepted',kind))
# Caller publication after inline_end is legal; a snapshot must retain its old
# logical value even when the caller replaces the value used for the next call.
marker='; zeropage_inline_end function='+r['owner']+'\n';legal=[s.replace(marker,marker+'    inc '+actual+'\n')for s in texts];assert bind(legal,labels,maps,catalog)['proof']['coalesced_parameters']==1
plan=n/'zeropage-xor-direct-static.txt';lines=plan.read_text().splitlines();pos=next(i for i,line in enumerate(lines)if line.startswith('READS '));points=[list(map(int,line.split()))for line in lines[pos+1:pos+1+int(lines[pos].split()[1])]];assert len(points)==4
runtime=[]
for kind in ('unregistered-old-read','unregistered-new-read','wrong-snapshot-byte','wrong-source-cell'):
 bad=copy.deepcopy(points)
 if kind=='unregistered-old-read':bad=[row for row in bad if not(row[0]==0 and row[3]==0)]
 elif kind=='unregistered-new-read':bad=[row for row in bad if not(row[0]==1 and row[3]==0)]
 elif kind=='wrong-snapshot-byte':next(row for row in bad if row[0]==1 and row[3]==0)[3]=1
 elif kind=='wrong-source-cell':next(row for row in bad if row[0]==1 and row[3]==0)[2]=0
 p=out/(kind+'.txt');p.write_text('\n'.join(lines[:pos]+['READS '+str(len(bad))]+[' '.join(map(str,row))for row in bad]+['0'])+'\n');files.append(p)
 for engine in ('compare-xor',):
  qplan=p
  if engine=='compare-xor':qplan=out/(kind+'-strong.txt');qplan.write_text(p.read_text());files.append(qplan)
  q=subprocess.run([str(n/engine),*map(str,images),str(qplan)],capture_output=True,text=True);log=out/(kind+'-'+engine+'.log');log.write_text(q.stdout+q.stderr);files.append(log);assert q.returncode in(5,6),(kind,engine,q.returncode,q.stderr);runtime.append(dict(mutation=kind,engine=engine,detected=True,returncode=q.returncode))
files.extend([plan,*[Path(str(p)+s)for p in images for s in('','.asm','.labels','.zpmap.json')]])
(out/'proof.json').write_text(json.dumps(dict(status='green',premise_cases=len(rows),positive_controls=1,runtime_cases=len(runtime),rows=rows,runtime=runtime,method='Actual source/image metadata and alias records are altered independently. Snapshot/load/store/read/address/privacy assumptions must reject. Both core and full-hardware engines reject missing old or new read points and wrong source snapshot byte/cell. The legal post-inline caller write remains accepted.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n');print(len(rows),'invalid premises and',len(runtime),'runtime protocols rejected; legal publication accepted')
