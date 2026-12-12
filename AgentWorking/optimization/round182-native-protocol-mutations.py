"""Oracle transfers reject stale source protocols even for identical images."""
import json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
from protocol_identity import assert_identity
w=Path('build/opt-after/round182');n=w/'native';name='primary-zeropage-stack-leaf';current=n/(name+'.txt');previous=Path('build/opt-after/round181/native')/(name+'.txt');assert_identity(current,previous)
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
(out/'proof.json').write_text(json.dumps(dict(status='green',mutation_cases=len(rows),rows=rows,method='Six altered source protocols with the same real images and unchanged old header checks. Complete phase projection must reject changed logical source registers, control ordering, callee targets, source widths, frame offsets and virtualization before transferring any prior oracle. Baseline actual current two-phase plan matches the saved after plan.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n')
print('six stale source-protocol transfers rejected')
