"""Require assignment-value failures while target results and raw ABI still match."""
import json,os,re,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts')
from optimization_report import digest
from assignments import STORE
w=Path('build/opt-after/round172');n=w/'native';p=n/'mutations';p.mkdir(exist_ok=True)
name='primary-zeropage-stack-nested';manifest=n/(name+'-assignments.json');m=json.loads(manifest.read_text());images=[Path('build/opt-after/round171/calls/artifacts/zeropage-stack/nested/workload.prg'),w/'calls/artifacts/zeropage-stack/nested/workload.prg'];plan=n/(name+'.txt');files=[Path(__file__),manifest,plan,n/'compare',n/'compare.cpp',*images];rows=[]
labels={r[2]:int(r[1],16)for line in Path(str(images[0])+'.labels').read_text().splitlines()if(r:=re.fullmatch(r'al ([0-9a-fA-F]+) \.(.+)',line))}
# Independently locate real old writes with zero-byte labels and prove identity.
lines=Path(str(images[0])+'.asm').read_text().splitlines(keepends=True);annotated=[];selected=[]
for line in lines:
 match=STORE.fullmatch(line.strip())
 if match and match[2] in('$c811','$c812'):
  byte=int(match[2][1:],16)-0xc811;label='zeropage_r171_mutation_'+str(len(selected));annotated.append(label+':\n');selected.append((label,byte,match[1]))
 annotated.append(line)
assert sorted(b for _,b,_ in selected)==[0,1]
asm=p/'original-annotated.asm';asm.write_text(''.join(annotated));image=p/'original-annotated.prg';tass=os.environ.get('ZEROPAGE_64TASS')or str(Path('../zeropage-tooling/bin/64tass').resolve());q=subprocess.run([tass,'--m65xx','--cbm-prg','--vice-labels','-l',str(image)+'.labels','-o',str(image),str(asm)],capture_output=True,text=True);(p/'assemble.log').write_text(q.stdout+q.stderr);q.check_returncode();assert image.read_bytes()==images[0].read_bytes();loc={r[2]:int(r[1],16)for line in Path(str(image)+'.labels').read_text().splitlines()if(r:=re.fullmatch(r'al ([0-9a-fA-F]+) \.(.+)',line))}
files.extend((asm,image,Path(str(image)+'.labels'),p/'assemble.log'))
def reject(name,old,new,contract):
 r=subprocess.run([str(n/'compare'),str(old),str(new),str(contract)],capture_output=True,text=True);log=p/(name+'.log');log.write_text(r.stdout+r.stderr);assert r.returncode==5,(name,r.returncode,r.stderr)
 for reg in ('A','X','Y','P'):
  a,b=map(int,re.search(reg+r'=(\d+)/(\d+)',r.stderr).groups());assert a==b,(name,reg,a,b)
 assert 'assignments_equal=0 calls_equal=1 bus_equal=1'in r.stderr,(name,r.stderr)
 actual,expected=map(int,re.search(r'result=(\d+) expected=(\d+)',r.stderr).groups());assert actual==expected
 files.extend((old,new,contract,log));rows.append(dict(name=name,detected=True,final_registers_and_call_states_equal=True,ordered_io_equal=True,result=actual,expected=expected,reason='logical active-frame source assignment value/sequence mismatch'));print(name,'detected with equal final result/ABI/IO',flush=True)
for label,byte,op in selected:
 data=bytearray(images[0].read_bytes());origin=data[0]|data[1]<<8;offset=loc[label]-origin+2;assert data[offset]==(0x8d if op=='sta'else 0x8e);data[offset]=0x8e if op=='sta'else 0x8d;mutant=p/f'wrong-{"low"if byte==0 else"high"}.prg';mutant.write_bytes(data);reject(mutant.stem,mutant,images[1],plan)
lines=plan.read_text().splitlines();head=list(map(int,lines[0].split()));i=1+head[13]
for _ in range(head[14]):i+=1+int(lines[i].split()[-1])
counts=list(map(int,lines[i].split()));start=i+1+counts[0];target=next(j for j,row in enumerate(m['markers'])if row[0]==1 and m['cells'][row[2]]['name']=='workload_mix.adjusted' and row[3]==0);mut=list(lines);values=mut[start+target].split();assert values[4]=='0';values[4]='1';mut[start+target]=' '.join(values);bad=p/'wrong-marker-register.txt';bad.write_text('\n'.join(mut)+'\n');reject('wrong-marker-register',images[0],images[1],bad)
mut=list(lines);del mut[start+target];counts[1]-=1;mut[i]=' '.join(map(str,counts));bad=p/'missing-marker.txt';bad.write_text('\n'.join(mut)+'\n');reject('missing-marker',images[0],images[1],bad)
# A wrong independent frame binding must trip ownership before accepting any
# assignment. This negative differs from data mutations: execution must decline.
mut=list(lines);ci=next(i for i,c in enumerate(m['cells']) if c['name']=='workload_mix.adjusted');values=mut[i+1+ci].split();values[4]=str(int(values[4])+1);mut[i+1+ci]=' '.join(values);bad=p/'wrong-active-owner.txt';bad.write_text('\n'.join(mut)+'\n');q=subprocess.run([str(n/'compare'),*map(str,images),str(bad)],capture_output=True,text=True);log=p/'wrong-active-owner.log';log.write_text(q.stdout+q.stderr);assert q.returncode==5 and 'execution guard' in q.stderr;files.extend((bad,log));rows.append(dict(name='wrong-active-owner',detected=True,reason='active source frame ownership guard'))
(p/'proof.json').write_text(json.dumps(dict(status='green',mutation_cases=len(rows),rows=rows,method='Mutate the original private arena local low/high physical store opcode, then separately corrupt/omit the new virtual assignment marker. Each run must reject on source assignment equality while final CPU registers, all call/return states, ordered IO and result oracle still match. Old test-only labels assemble byte-identically. No original source or benchmark profile changes.',sha256={str(x):digest(x)for x in sorted(set(files))}),indent=2)+'\n')
