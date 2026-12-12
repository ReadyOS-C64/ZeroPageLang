import json,re,subprocess,sys
from pathlib import Path
sys.path.insert(0,'build/opt-after/round201/proof');from bind import assemble
sys.path.insert(0,'scripts');from optimization_report import digest
w=Path('build/opt-after/round211/primitive');rows=[];files=[Path(__file__),w/'generate.py',w/'generator.zig',w/'generator.log',w/'compare.cpp',w/'compare',w/'build.log']
for path in sorted(w.glob('*-0.asm')):
 name=path.name[:-6];kind={'a':0,'b':1,'c':2}[name[0]];texts=[(w/(name+'-'+str(ph)+'.asm')).read_text()for ph in(0,1)];asm=[assemble(name+'-anchor-'+str(ph),text,folder=w)for ph,text in enumerate(texts)];pubs=[];reads=[];saved=2 if kind==0 else 24 if kind==1 else 6 if name[2]=='1'else 4
 locs=[];drops=[]
 for ph,a in enumerate(asm):
  lab,pc=a['labels'],a['pc'];locs.append((lab.get('run_left',0)+1,lab.get('run_right',0)+1)if kind==0 else (lab.get('run_i',0),lab.get('run_rhs',0)));drops.append(lab.get('run_adjusted',0))
  for i,line in enumerate(a['lines']):
   if kind==0:
    if m:=re.fullmatch(r'\s*(lda|adc|and|ora|eor) run_(left|right)\+1',line):reads.append([ph,pc(i),lab['run_'+m[2]]+1,int(m[2]=='right')])
   elif kind==1 and ph==0:
    if m:=re.fullmatch(r'\s*(sta|stx) run_adjusted(\+1)?',line):pubs.append([ph,pc(i),int(bool(m[2])),int(m[1]=='stx')])
   if m:=re.fullmatch(r'\s*; zeropage_private_(?:local|parameter)_store .* byte=([01]) register=([axyc])',line):pubs.append([ph,pc(i),int(m[1]),'axyc'.index(m[2])])
 if kind==0:
  assert len(reads)==3 and not pubs
  old=[s.strip()for s in texts[0].splitlines()];new=[s.strip()for s in texts[1].splitlines()];changes=[(x,y)for x,y in zip(old,new,strict=True)if x!=y];assert changes==[('lda run_left+1','txa'),(name and next(x for x in old if re.fullmatch(r'(adc|and|ora|eor) run_right\+1',x)),next(x for x in new if re.fullmatch(r'(adc|and|ora|eor) run_left\+1',x)))],changes
 elif kind==1:assert len(pubs)==12 and texts[0].count('    sta run_adjusted\n')==3 and texts[1].count('register=a')==3
 else:assert len(pubs)==4 and [r[-1]for r in pubs]==[2,0,2,3]
 plan=w/(name+'.txt');header=[kind,asm[0]['labels']['run'],asm[1]['labels']['run'],saved,locs[0][0],locs[1][0],locs[0][1],locs[1][1],drops[0],drops[1]];plan.write_text(' '.join(map(str,header))+'\n'+str(len(pubs))+'\n'+''.join(' '.join(map(str,r))+'\n'for r in pubs)+str(len(reads))+'\n'+''.join(' '.join(map(str,r))+'\n'for r in reads))
 images=[a['files'][1]for a in asm];q=subprocess.run([str(w/'compare'),*map(str,images),str(plan)],capture_output=True,text=True);log=w/(name+'.log');log.write_text(q.stdout+q.stderr);q.check_returncode();observed=json.loads(q.stdout);assert observed['pairs']==1114112;rows.append(dict(kernel=name,kind=kind,observed=observed));files.extend([plan,log,*[w/(name+'-'+str(ph)+'.asm')for ph in(0,1)]])
 for a in asm:files+=a['files']
 print(name,observed,flush=True)
(w/'proof.json').write_text(json.dumps(dict(status='green',fresh_backend_pairs=sum(r['observed']['pairs']for r in rows),rows=rows,method='Actual candidate passes generate29 separately assembled kernels:12 cross-X ADC/AND/ORA/EOR preserve/clear/set carry shapes, one three-complete-assignment mutable local body,16 widening carry kernels covering zero-A/zero-X and constants0/1/9/121/127/128/153/255. Every input-byte pair times16 C/D/I/V incl invalid BCD, plus all status bytes/first byte with a deterministic second-byte permutation; derived remaining registers/four rotating SPs. Exact return CPU/status/SP, measured cycle delta and actual source publication/event journals. Cross-X groups only its three certified operand reads into role/value observations, with actual X required for removed RHS; all other effective reads retained. Backend packets are separate from source integer-domain tests. No all-state Cartesian claim. No full source-program/corpus claim.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n')
