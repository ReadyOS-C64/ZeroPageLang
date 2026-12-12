"""Independent closed real-entry byte publication/address proof and negatives."""
import copy,json,re,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
from assignments import symbols
from parameter_proof import audit
from arena_addresses import Proof,State
from legacy_shift_audit import KNOWN,BRANCH
w=Path('build/opt-after/round191');n=w/'native';out=n/'real-parameter-tests';out.mkdir(exist_ok=True)
name='primary-zeropage-static-branch';images=[Path('build/opt-after/round190/calls/artifacts/zeropage-static/branch/workload.prg'),w/'calls/artifacts/zeropage-static/branch/workload.prg'];texts=[Path(str(p)+'.asm').read_text()for p in images];labs=[symbols(p)for p in images];maps=[json.loads(Path(str(p)+'.zpmap.json').read_text())for p in images];catalog_path=n/(name+'-parameters.json');catalog=json.loads(catalog_path.read_text());files=[Path(__file__),n/'parameter_proof.py',n/'readonly_alias.py',n/'arena_addresses.py',catalog_path];rows=[];positive=[]
def certificate(ts,ls,ms,cat):
 result=audit(ts,ls,ms,cat);assert result['proof']['real_call_parameters']>=1

 for label in dict.fromkeys(site['label']for site in result['real_sites']):
  root=result['roots'][label];parser=Proof(ts[0],ls[0]);target=ls[0][label];indirect_ready=False;section=next(s for s in ms[0]['sections']if label in s['labels']);allowed=[]
  for i,raw in enumerate(ts[0].splitlines()):
   line=raw.strip();parts=line.split(None,1)
   if not line or line.startswith(';')or parts[0]not in KNOWN:continue
   op=parts[0];arg=parts[1]if len(parts)==2 else''
   if not arg or arg=='a'or arg.startswith('#')or op in BRANCH or op in('jsr','jmp'):continue
   addr=parser.direct(arg)
   if addr is not None:
    if addr==target:
     assert op in('sta','stx','sty')and arg in(label,'@w '+label);allowed.append(i)
   elif arg.startswith('('):
    if not indirect_ready:parser.function('main',State());indirect_ready=True
    address=parser.addresses.get(i);assert address is not None,('unbounded indirect alias',line)
    # An8-bit index can issue a wrong-page read within the effective page
    # or the preceding one. Bound both independently of production facts.
    lower=max(0,address-255)&0xff00;upper=(address&0xff00)+256
    assert upper<=section['start']or lower>=section['end'],('indirect bus interval',line,address)
   else:
    indexed=re.fullmatch(r'(.+),[xy]',arg)
    assert indexed,('unbounded alias',line)
    base=parser.direct(indexed[1]);assert base is not None and 0<=base and base+256<=65536,('unbounded indexed/indirect alias',line)
    assert base+256<=section['start']or(base&0xff00)>=section['end'],('indexed alias interval',line)
  assert len(allowed)==1 and allowed[0]+1==next(site['line']for site in result['real_sites']if site['phase']==0 and site['label']==label)
 return result
baseline=certificate(texts,labs,maps,catalog);label=baseline['removed'][0]['label'];owner=baseline['removed'][0]['owner'];caller=baseline['roots'][label]['caller'];site_lines=[next(s['line']for s in baseline['real_sites']if s['phase']==ph)for ph in(0,1)]
for mutation in('public','image-observer','hardware-observer','configured','stack-policy','wrong-type','wrong-width','wrong-owner','extra-call','tail-entry','address-escape','inline-site','user-call','missing-entry','wrong-entry-owner','wrong-call-owner','intervening-label','intervening-instruction','wrong-register','missing-store','extra-store','direct-read','numeric-read','indexed-alias','indirect-alias','known-indirect-alias','wrong-page-alias','storage-alias'):
 c=copy.deepcopy(catalog);l=copy.deepcopy(labs);m=copy.deepcopy(maps);lines=[t.splitlines()for t in texts]
 if mutation in('public','image-observer','hardware-observer'):c[{'public':'closed_program','image-observer':'image_unobserved','hardware-observer':'stack_unobserved'}[mutation]]=False
 elif mutation in('configured','stack-policy'):next(f for f in c['functions']if f['name']==owner)['root_reason'if mutation=='configured'else'policy']='explicit_abi_policy'if mutation=='configured'else'stack'
 elif mutation in('wrong-type','wrong-width','wrong-owner'):
  root=next(p for p in c['parameters']if p['label']==label);root[{'wrong-type':'type_kind','wrong-width':'width','wrong-owner':'owner'}[mutation]]={'wrong-type':'pointer','wrong-width':2,'wrong-owner':'other'}[mutation]
 elif mutation=='storage-alias':l[0]['alias']=l[0][label];next(s for s in m[0]['sections']if label in s['labels'])['labels'].append('alias')
 else:
  for ph in(0,1):
   call=site_lines[ph];entry=next(i for i,line in enumerate(lines[ph])if line.strip()==owner+':')
   if mutation=='extra-call':lines[ph].insert(call+1,'    jsr '+owner)
   elif mutation=='tail-entry':lines[ph][call]='    jmp '+owner
   elif mutation=='address-escape':lines[ph].append('escaped = '+owner)
   elif mutation=='inline-site':lines[ph].insert(call+1,'; zeropage_inline_begin function='+owner)
   elif mutation=='user-call':lines[ph][call:call+1]=['; inline asm','    jsr '+owner,'; end inline asm']
   elif mutation=='missing-entry':del lines[ph][entry]
   elif mutation=='wrong-entry-owner':lines[ph][entry-1]='; zeropage_section_begin owner=function:'+caller+' kind=code'
   elif mutation=='wrong-call-owner':lines[ph].insert(call-1,'; zeropage_section_begin owner=function:'+owner+' kind=code')
   elif mutation=='intervening-label':lines[ph].insert(call,'argument_entry:')
   elif mutation=='intervening-instruction':lines[ph].insert(call,'    nop')
   elif mutation=='wrong-register':
    if ph==1:lines[ph][call-1]=lines[ph][call-1].replace('register=a','register=x')
   elif mutation=='missing-store':del lines[ph][call-1]
   elif mutation=='extra-store':lines[ph].insert(call-1,'    sta '+label)
   elif mutation in('known-indirect-alias','wrong-page-alias'):
    target=labs[0][label];base=target if mutation=='known-indirect-alias'else(target&0xff00)|255;index=0 if mutation=='known-indirect-alias'else(target&255)+1;assert index<256
    lines[ph][entry+1:entry+1]=['    lda #'+str(base&255),'    sta zeropage_ptr_tmp','    lda #'+str(base>>8),'    sta zeropage_ptr_tmp+1','    ldy #'+str(index),'    lda (zeropage_ptr_tmp),y']
   else:
    extra={'direct-read':'    lda '+label,'numeric-read':'    lda $'+format(labs[0][label],'x'),'indexed-alias':'    lda $'+format(labs[0][label]-1,'x')+',x','indirect-alias':'    lda ($f0),y'}[mutation];lines[ph].insert(entry+1,extra)
 try:certificate(['\n'.join(ls)+'\n'for ls in lines],l,m,c)
 except(AssertionError,KeyError)as e:rows.append(dict(mutation=mutation,rejected=True,reason=str(e)))
 else:raise AssertionError(('bad real argument accepted',mutation))
for case,extra in [('arbitrary-register-flags',['    lda #37','    ldx #143','    sec']),('disjoint-indexed',['    lda $c400,x'])]:
 lines=[t.splitlines()for t in texts]
 for ph in(0,1):lines[ph][site_lines[ph]-1:site_lines[ph]-1]=extra
 certificate(['\n'.join(ls)+'\n'for ls in lines],labs,maps,catalog);positive.append(dict(case=case,accepted=True))
# Corrupt only the after-phase virtual source publication protocol. Both engines
# must reject it even though the machine result/ABI is unchanged.
plan=n/(name+'.txt');base=plan.read_text().splitlines();header=list(map(int,base[0].split()));offset=1+header[-2]
for _ in range(header[-1]):count=int(base[offset].split()[-1]);offset+=1+count
counts=list(map(int,base[offset].split()));cell_count,mark_count=counts[:2];start=offset+1+cell_count;markers=[list(map(int,line.split()))for line in base[start:start+mark_count]];assert len(markers)==1 and markers[0][0]==1;runtime=[]
for mutation in('wrong-register','missing-publication'):
 lines=base.copy()
 if mutation=='wrong-register':bad=markers[0].copy();bad[4]=1;lines[start]=' '.join(map(str,bad))
 else:counts2=counts.copy();counts2[1]-=1;lines[offset]=' '.join(map(str,counts2));del lines[start]
 for engine in('compare','compare-public'):
  path=out/(mutation+'-'+engine+'.txt');path.write_text('\n'.join(lines)+ ('\n0\n'if engine=='compare-public'else'\n'));log=path.with_suffix('.log');q=subprocess.run([str(n/engine),*map(str,images),str(path)],capture_output=True,text=True);log.write_text(q.stdout+q.stderr);assert q.returncode in(5,6),(mutation,engine,q.returncode,q.stderr);files.extend((path,log));runtime.append(dict(mutation=mutation,engine=engine,rejected=True,code=q.returncode))
files.extend([plan,*[Path(str(p)+s)for p in images for s in('','.asm','.labels','.zpmap.json')],n/'compare',n/'compare.cpp',n/'compare-public',n/'compare-public.cpp'])
(out/'proof.json').write_text(json.dumps(dict(status='green',negative_cases=len(rows),positive_cases=len(positive),runtime_negative_cases=len(runtime),rows=rows,positive=positive,runtime=runtime,method='Independent typed byte parameter, complete adjacent publication, unique owned real entry/JSR and function/address/reference closure. Actual assembler addresses bound every direct access; possible indexed intervals must miss the entire frame, and literal pointer addresses are independently interpreted from actual main/calls, include possible wrong-page reads, and unbounded indirect aliases reject. Every producer and actual call/return remains. Corrupted virtual snapshot protocols must fail unchanged core and full-hardware engines.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n');print(len(rows),'premise negatives;',len(runtime),'runtime negatives;',len(positive),'positive controls')
