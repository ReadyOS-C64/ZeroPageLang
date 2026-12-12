"""Complete source fallback and actual inline CPU/read/HW fault witnesses."""
import json,os,re,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from call_calibration_measure import labels
w=Path('build/opt-after/round251');out=w/'adverse';out.mkdir(exist_ok=True);source=Path('sampleapps/tictactoe/tictactoe.zp64');raw=source.read_text();rows=[]
variants=[('public','fn drawCell(', 'export fn drawCell('),('hardware-observer','    lda @color','    lda $0100'),('code-observer','export fn main() void {','export fn main() void {\n const observe:*volatile u8=@ptrFromInt(0x081c);_=observe.*;'),('opaque-asm','    lda @color','    nop'),('zero-page-observer','export fn main() void {','export fn main() void {\n const observe:*volatile u8=@ptrFromInt(0x00fb);_=observe.*;')]
for name,old,new in variants:
 assert old in raw;folder=out/name;folder.mkdir(exist_ok=True);src=folder/'control.zp64';src.write_text(raw.replace(old,new));images=[]
 for phase in('before','after'):
  image=folder/(phase+'.prg');q=subprocess.run([str(w/('zp64c-'+phase)),'compile',str(src),'-o',str(image)],capture_output=True,text=True,env=dict(os.environ,ZEROPAGE_64TASS=str(Path('../zeropage-tooling/bin/64tass').resolve())));Path(str(image)+'.log').write_text(q.stdout+q.stderr);q.check_returncode();images.append(image)
 assert images[0].read_bytes()==images[1].read_bytes();rows.append(dict(name=name,source=str(src),before=str(images[0]),after=str(images[1]),exact=True));print(name,'full-app exact fallback',flush=True)
binding=json.load(open(w/'binding-proof.json'))['rows'][0];before=w/'applications/tictactoe_original-before.prg';normal=w/'applications/tictactoe_original-after.prg';base=Path(str(normal)+'.asm').read_text();prefix='zeropage_regional_inline_drawCell_glyphFilled_';entry=prefix+'entry:\n';done=prefix+'done:\n';start=base.index(entry);end=base.index(done,start);block=base[start:end];assert block.count('    sec\n')>=1;rejects=[]
for name,changed,extra in [('wrong-return-carry',block.replace('    sec\n','    clc\n',1),0),('extra-actual-formal-read',block.replace(entry,entry+'    lda glyphFilled_selected\n',1),3),('rogue-hardware-push-pop',block.replace(entry,entry+'    pha\n    pla\n',1),2)]:
 text=base[:start]+changed+base[end:]
 if extra:
  first=text.index('; zeropage_section_end owner=function:drawCell kind=code');last=text.index('; zeropage_section_begin owner=function:drawCell kind=static_frame',first);tail=text[first:last];assert tail.count('    .fill 21,0')==1;tail=tail.replace('    .fill 21,0',f'    .fill {21-extra},0');text=text[:first]+tail+text[last:]
 src=out/(name+'.asm');bad=out/(name+'.prg');src.write_text(text);q=subprocess.run(['../zeropage-tooling/bin/64tass','--m65xx','--cbm-prg','--vice-labels','-l',str(bad)+'.labels','-o',str(bad),str(src)],capture_output=True,text=True);Path(str(bad)+'.build.log').write_text(q.stdout+q.stderr);q.check_returncode();lab=labels(Path(str(bad)+'.labels'));assert bad.stat().st_size==normal.stat().st_size
 for f in binding['full_ABI']:
  assert lab[f['name']]==f['first']
  for p in f['full_parameters']:assert lab[f['name']+'_'+p['original']['name']]==p['address']
 lines=Path(binding['native_plan']).read_text().splitlines();fields=lines[-1].split();fields[-1]=str(lab[prefix+'done']);lines[-1]=' '.join(fields);plan=out/(name+'.plan');plan.write_text('\n'.join(lines)+'\n');q=subprocess.run([str(w/'native'),str(before),str(bad),str(plan),'renderer',str(out/(name+'.jsonl'))],capture_output=True,text=True);(out/(name+'.log')).write_text(q.stdout+q.stderr);assert q.returncode==5,(name,q.returncode,q.stderr)
 if name=='wrong-return-carry':assert 'CPU=1 ABI=0 preCalls=1 calls=1 writes=1 HWroles=1 typedReads=1 finalData=1'in q.stderr,q.stderr
 if name=='extra-actual-formal-read':assert 'CPU=1 ABI=1 preCalls=1 calls=1 writes=1 HWroles=1 typedReads=0 finalData=1'in q.stderr,q.stderr
 if name=='rogue-hardware-push-pop':assert 'CPU=1 ABI=1 preCalls=1 calls=1 writes=0 HWroles=1 typedReads=1 finalData=1'in q.stderr,q.stderr
 rejects.append(dict(name=name,image=str(bad),plan=str(plan),return_code=q.returncode,extra_bytes_compensated_from_existing_padding=extra));print(name,'actual native fault rejected:',q.stderr.strip(),flush=True)
files=[Path(__file__),source,w/'binding-proof.json',w/'native',w/'native.cpp',w/'native-original.plan',before,normal,*[p for p in out.rglob('*')if p.is_file()]]
(w/'adverse-proof.json').write_text(json.dumps(dict(status='green',source_controls=rows,native_faults=rejects,method='Five actual complete source public/HW/code/opaque/ZP fallbacks byte-exact. Separate altered-native controls prove raw return C, actual typed formal read stream and actual extra hardware PHA write cannot be excused by inline SP/return correspondence. Flag/read/stack faults leave final CPU/full RAM/call inputs and other indicated relations exact; only the named strict obligations fail. Rogue PHA is later overwritten, so final HW agrees while the ordered raw-write journal correctly rejects it. Fault-only inserted2/3bytes consume existing padding and use actual newly assembled inlineDone PC, preserving every real function entry/formal address. No fault image is timing evidence, no CPU/state/read value substitution.',sha256={str(p):sha(p)for p in files}),indent=2)+'\n')
