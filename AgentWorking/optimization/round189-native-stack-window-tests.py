"""Independent balanced-window, retained-read and static-bridge certificates."""
import copy,json,re,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
from readonly_alias import bind
from assignments import symbols
from protocol_identity import assert_identity
w=Path('build/opt-after/round189');n=w/'native';out=n/'stack-window-tests';out.mkdir(exist_ok=True);rows=[];positive=[];files=[Path(__file__),n/'readonly_alias.py',n/'protocol_identity.py',n/'compare-xor.cpp',n/'compare-xor']
for kind,images,catalog_path in [('new',[w/'xor-before/direct-static/workload.prg',w/'xor-after/direct-static/workload.prg'],n/'zeropage-xor-direct-static-parameters.json'),('retained',[Path('build/opt-after/round188/calls/artifacts/zeropage-static/leaf/workload.prg'),w/'calls/artifacts/zeropage-static/leaf/workload.prg'],n/'primary-zeropage-static-leaf-parameters.json')]:
 texts=[Path(str(p)+'.asm').read_text()for p in images];labs=[symbols(p)for p in images];maps=[json.loads(Path(str(p)+'.zpmap.json').read_text())for p in images];catalog=json.loads(catalog_path.read_text());baseline=bind(texts,labs,maps,catalog);alias=baseline['aliases'][0];assert alias['existing']==(kind=='retained')
 marker='; zeropage_inline_begin function='+alias['owner']+'\n'
 for mutation,body in [('underflow','    pla\n    pha\n'),('leak','    pha\n'),('full-page','    pha\n'*256+'    pla\n'*256),('read-SP','    tsx\n'),('write-SP','    txs\n'),('flags','    php\n    plp\n'),('caller-low','    inc '+alias['actual']+'\n'),('caller-high','    inc '+alias['actual']+'+1\n'),('interior','stack_interior:\n'),('call','    jsr workload_run\n')]:
  changed=[t.replace(marker,marker+body)for t in texts]
  try:bind(changed,labs,maps,catalog)
  except(AssertionError,KeyError)as e:rows.append(dict(family=kind,mutation=mutation,rejected=True,reason=str(e)))
  else:raise AssertionError(('broken stack/snapshot window accepted',kind,mutation))
 for label,body in [('one','    pha\n    pla\n'),('nested','    pha\n    pha\n    pla\n    pla\n')]:
  changed=[t.replace(marker,marker+body)for t in texts];r=bind(changed,labs,maps,catalog);assert len(r['aliases'])==1;positive.append(dict(family=kind,case=label,accepted=True))
 if kind=='retained':
  for mutation in('snapshot-byte','snapshot-register','snapshot-load','actual-type'):
   c=copy.deepcopy(catalog);changed=list(texts)
   if mutation=='snapshot-byte':changed=[t.replace('label='+alias['label']+' byte=1 register=x','label='+alias['label']+' byte=0 register=x')for t in texts]
   elif mutation=='snapshot-register':changed=[t.replace('label='+alias['label']+' byte=0 register=a','label='+alias['label']+' byte=0 register=y')for t in texts]
   elif mutation=='snapshot-load':changed=[t.replace('    ldx '+alias['actual']+'+1\n    lda '+alias['actual']+'\n','    ldx '+alias['actual']+'\n    lda '+alias['actual']+'\n')for t in texts]
   else:next(v for v in c['cells']if v['label']==alias['actual'])['type_kind']='i16'
   try:bind(changed,labs,maps,c)
   except(AssertionError,KeyError)as e:rows.append(dict(family=kind,mutation=mutation,rejected=True,reason=str(e)))
   else:raise AssertionError(('bad retained snapshot accepted',mutation))
 files.extend([catalog_path,*[Path(str(p)+s)for p in images for s in('','.asm','.labels','.zpmap.json')]])
# Existing aliases must retain their complete read-point transfer protocol.
plan=n/'primary-zeropage-static-leaf.txt';prior=Path('build/opt-after/round188/native/primary-zeropage-static-leaf.txt');assert_identity(plan,prior);lines=plan.read_text().splitlines();pos=next(i for i,l in enumerate(lines)if l.startswith('READS '));count=int(lines[pos].split()[1]);assert count==4
for mutation in('omitted-read-point','wrong-source-cell'):
 bad=list(lines)
 if mutation=='omitted-read-point':bad[pos]='READS '+str(count-1);del bad[pos+1]
 else:parts=bad[pos+1].split();parts[2]=str((int(parts[2])+1)%3);bad[pos+1]=' '.join(parts)
 path=out/(mutation+'.txt');path.write_text('\n'.join(bad)+'\n');files.append(path)
 try:assert_identity(path,prior)
 except AssertionError as e:rows.append(dict(family='protocol',mutation=mutation,rejected=True,reason=str(e)))
 else:raise AssertionError(('lost retained read protocol',mutation))
# A real stack-to-static call owns exactly the existing dynamic saved-FP link.
stack_plan=n/'zeropage-xor-stack.txt';lines=stack_plan.read_text().splitlines();assert lines[-3]=='2';bad=out/'unregistered-bridge.txt';bad.write_text('\n'.join(lines[:-3]+['0'])+'\n');images=[w/('xor-'+phase)/'stack/workload.prg'for phase in('before','after')]
q=subprocess.run([str(n/'compare-xor'),*map(str,images),str(bad)],capture_output=True,text=True);log=out/'unregistered-bridge.log';log.write_text(q.stdout+q.stderr);assert q.returncode==5 and 'execution guard'in q.stderr;rows.append(dict(family='bridge',mutation='unregistered-link',rejected=True,reason=q.stderr.strip()));files.extend([bad,log,stack_plan,*images])
report=dict(status='green',negative_cases=len(rows),positive_cases=len(positive),rows=rows,positive=positive,method='Actual new and retained alias records must reject hardware underflow/leaks/full-page depth, SP/flag observers, calls/entries and caller mutation. Balanced physical temporaries are accepted. Existing source snapshots/read protocols remain complete; incidental cell IDs are normalized by source identity. Removing the real static-call saved-FP bridge point rejects software-arena writes with the unchanged strong runtime guard.',sha256={str(p):digest(p)for p in files})
(out/'proof.json').write_text(json.dumps(report,indent=2)+'\n');print(len(rows),'negative certificates rejected;',len(positive),'balanced positive controls accepted')
