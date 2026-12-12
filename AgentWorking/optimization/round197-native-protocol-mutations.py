"""Oracle transfers reject stale source protocols even for identical images."""
import json,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
from protocol_identity import assert_identity
w=Path('build/opt-after/round197');n=w/'native';name='placement-leaf-7-c8fd-e0';current=n/(name+'.txt');previous=Path('build/opt-after/round195/native')/(name+'.txt');assert_identity(current,previous)
lines=current.read_text().splitlines();h=list(map(int,lines[0].split()));pos=1+h[13];slots=[]
for _ in range(h[14]):
 count=int(lines[pos].split()[-1]);slots.extend(range(pos+1,pos+1+count));pos+=1+count
counts=list(map(int,lines[pos].split()));cell=pos+1;marker=cell+counts[0];calls=marker+counts[1];controls=calls+counts[2]
assert slots and all(counts)
after_marker=next(i for i in range(marker,calls)if lines[i].split()[0]=='1');after_control=next(i for i in range(controls,controls+counts[3])if lines[i].split()[0]=='1')
out=n/'protocol-mutations';out.mkdir(exist_ok=True);files=[Path(__file__),n/'protocol_identity.py',current,previous];rows=[]
for name,index,column,boolean in(('marker-register',after_marker,4,False),('control-order',after_control,3,False),('call-target',calls,1,False),('source-cell-width',cell,2,False),('frame-slot-offset',slots[0],3,False),('virtual-source-cell',cell,9,True)):
 bad=list(lines);tokens=bad[index].split();tokens[column]=str(1-int(tokens[column])if boolean else int(tokens[column])+1);bad[index]=' '.join(tokens);p=out/(name+'.txt');p.write_text('\n'.join(bad)+'\n')
 try:assert_identity(p,previous)
 except AssertionError as e:rows.append(dict(mutation=name,detected=True,reason=str(e)))
 else:raise AssertionError(('accepted stale source protocol',name))
 files.append(p)
read_current=n/'primary-zeropage-static-nested.txt';read_previous=Path('build/opt-after/round195/native/primary-zeropage-static-nested.txt');assert_identity(read_current,read_previous);read_lines=read_current.read_text().splitlines();pos=next(i for i,line in enumerate(read_lines)if line.startswith('READS '));size=int(read_lines[pos].split()[1]);points=[list(map(int,line.split()))for line in read_lines[pos+1:pos+1+size]];assert size==6
reordered=out/'read-table-reordered.txt';reordered.write_text('\n'.join(read_lines[:pos]+['READS '+str(size)]+[' '.join(map(str,p))for p in reversed(points)])+'\n');assert_identity(reordered,read_previous)
for mutation in('read-pc','read-cell','read-byte','read-address','read-missing','read-duplicate'):
 bad=[p.copy()for p in points]
 if mutation=='read-missing':bad.pop()
 elif mutation=='read-duplicate':bad.append(bad[0].copy())
 else:
  column={'read-pc':1,'read-cell':2,'read-byte':3,'read-address':4}[mutation];next(p for p in bad if p[0]==1)[column]+=1
 path=out/(mutation+'.txt');path.write_text('\n'.join(read_lines[:pos]+['READS '+str(len(bad))]+[' '.join(map(str,p))for p in bad])+'\n')
 try:assert_identity(path,read_previous)
 except(AssertionError,IndexError)as e:rows.append(dict(mutation=mutation,detected=True,reason=str(e)))
 else:raise AssertionError(('accepted changed read table',mutation))
 files.append(path)
strong=out/'read-table-reordered-strong.txt';strong.write_text(reordered.read_text()+'0\n');images=[Path('build/opt-after/round195/calls/artifacts/zeropage-static/nested/workload.prg'),w/'calls/artifacts/zeropage-static/nested/workload.prg'];q=subprocess.run([str(n/'compare-public'),*map(str,images),str(strong)],capture_output=True,text=True);log=out/'read-table-reordered.log';log.write_text(q.stdout+q.stderr);assert q.returncode==0,q.stderr;observed=json.loads(q.stdout);assert observed['cases']==observed['binary_oracles']==69632;files.extend((read_current,read_previous,reordered,strong,log,n/'compare-public',n/'compare-public.cpp',*images))
(out/'proof.json').write_text(json.dumps(dict(status='green',mutation_cases=len(rows),rows=rows,read_table_order_positive=True,additional_full_hardware_replay_pairs=69632,method='Twelve altered source/read protocols with the same real images and unchanged old header checks. Complete phase projection must reject changed logical source registers, control ordering, callee targets, source widths, frame offsets and virtualization before transferring any prior oracle. Every PC, source identity, byte and actual address stays exact; duplicates reject. Read table rows alone may reorder because the unchanged engine indexes them by unique PC. A fresh strong69632-pair replay confirms identical runtime source/read/hardware events after reversal; this is an additional unchanged-domain replay.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n')
print(len(rows),'stale protocols rejected; reordered read table accepted and69632 full-hardware pairs replayed')
