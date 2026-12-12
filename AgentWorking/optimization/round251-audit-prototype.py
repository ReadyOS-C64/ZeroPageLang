"""Bounded explicit assembly profitability experiment, NOT compiler evidence."""
import json,re,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from call_calibration_measure import labels
w=Path('build/opt-after/round251');out=w/'prototype';out.mkdir(exist_ok=True);rows=[]
for name in('original','idiomatic'):
 old=Path('build/opt-after/round250/applications')/('tictactoe_'+name+'-after.prg');text=Path(str(old)+'.asm').read_text();raw=text.split('; zeropage_section_begin owner=function:glyphFilled kind=code',1)[1].split('\n',1)[1].split('; zeropage_section_end owner=function:glyphFilled kind=code',1)[0]
 assert '; zeropage_'not in raw
 ns=[r.strip()for r in raw.splitlines()if r.strip()and not r.strip().startswith(';')];names={r[:-1]:i for i,r in enumerate(ns)if r.endswith(':')};todo=[0];live=set()
 while todo:
  i=todo.pop();assert 0<=i<len(ns)
  if i in live:continue
  live.add(i);r=ns[i];op=r.split()[0]
  if r=='rts':continue
  if op=='jmp':todo.append(names[r.split()[1]]);continue
  if op in('bcc','bcs','beq','bne','bmi','bpl','bvc','bvs'):todo.append(names[r.split()[1]])
  todo.append(i+1)
 body=[r for i,r in enumerate(ns)if i in live];assert body[0]=='glyphFilled:'and body[-1]=='rts';prefix='zeropage_inline_leaf_glyphFilled_';emitted=[prefix+'entry:'];exits=[]
 for i,r in enumerate(body[1:]):
  if r.endswith(':'):emitted.append(prefix+r);continue
  op=r.split()[0]
  if op=='rts':
   lab=prefix+'exit_'+str(len(exits));exits.append(lab);emitted.append(lab+':')
   if i+2<len(body):emitted.append('    jmp '+prefix+'done')
  elif op in('bcc','bcs','beq','bne','bmi','bpl','bvc','bvs','jmp'):emitted.append('    '+op+' '+prefix+r.split()[1])
  else:
   assert op in('lda','cmp','and','eor','sec','clc','ldx','ldy'),r;emitted.append('    '+r)
 emitted.append(prefix+'done:');replacement='\n'.join(emitted)+'\n'
 size=lambda r:0 if r.endswith(':')else 1 if r in('rts','sec','clc','nop')else 2 if '#'in r or r.split()[0]in('bcc','bcs','beq','bne','bmi','bpl','bvc','bvs')else 3
 width=sum(size(r.strip())for r in emitted);growth=width-3;assert width==61 and growth==58
 begin=text.index('; zeropage_section_begin owner=function:drawCell kind=code');end=text.index('; zeropage_section_end owner=function:drawCell kind=code',begin);part=text[begin:end];needle='    jsr glyphFilled\n';assert part.count(needle)==1;part=part.replace(needle,replacement);text=text[:begin]+part+text[end:];end=text.index('; zeropage_section_end owner=function:drawCell kind=code',begin);frame=text.index('; zeropage_section_begin owner=function:drawCell kind=static_frame',end);tail=text[end:frame];remaining=growth
 def consume(m):
  global remaining
  n=int(m[1]);take=min(n,remaining);remaining-=take;return '    .fill '+str(n-take)+',0'
 tail=re.sub(r'(?m)^    \.fill (\d+),0$',consume,tail);assert remaining==0;text=text[:end]+tail+text[frame:]
 src=out/(name+'.asm');image=out/(name+'.prg');src.write_text(text);cmd=['../zeropage-tooling/bin/64tass','--m65xx','--cbm-prg','--vice-labels','-l',str(image)+'.labels','-o',str(image),str(src)];q=subprocess.run(cmd,capture_output=True,text=True);Path(str(image)+'.log').write_text(q.stdout+q.stderr);q.check_returncode();a,b=[labels(Path(str(p)+'.labels'))for p in(old,image)]
 assert image.stat().st_size==old.stat().st_size
 caller=next(s for s in json.load(open(str(old)+'.zpmap.json'))['sections']if s['owner']=='function:drawCell'and s['kind']=='code')
 for k in a:
  if caller['start']<a[k]<caller['end']:continue
  assert a[k]==b[k],(name,k,a[k],b[k])
 row=dict(name=name,before=str(old),after=str(image),inline_entry=b[prefix+'entry'],inline_exits=[b[l]for l in exits],inline_done=b[prefix+'done'],body_bytes=width,slack_consumed=growth,prg_bytes=image.stat().st_size,asm_sha256=sha(src),image_sha256=sha(image));rows.append(row);print(name,'experiment61B body/58B existing slack; unchanged PRG/frame/entry addresses',flush=True)
(out/'images.json').write_text(json.dumps(dict(status='experimental',rows=rows,method='Explicit assembly-only reachable glyph helper clone, original source and normal CLI untouched. All reachable operations/flags preserved; multiple RTSs become JMPs to continuation except final fallthrough. Existing caller padding absorbs58B. Profitability only: full source-inline-boundary/HW call-elision proof still required before compiler integration.'),indent=2)+'\n')
cpp=Path('build/opt-after/round249/native.cpp').read_text();a=cpp.index('bool equal=dataEqual');b=cpp.index(';\n  if(expected',a);cpp=cpp[:a]+'bool equal=dataEqual&&x&&y&&a.cpu()==b.cpu()&&a.reg.pc==b.reg.pc&&a.peak==b.peak&&a.writes==b.writes&&a.ioReads==b.ioReads'+cpp[b:];cpp=cpp.replace('else writes.push_back({unsigned(at),normalized});','else if(at<0x100||at>=0x200)writes.push_back({unsigned(at),normalized});');(out/'native.cpp').write_text(cpp)
cmd=['/usr/bin/clang++','-std=c++20','-O2','-Ithird_party/peddle',str(out/'native.cpp'),*[str(Path('third_party/peddle/Peddle')/p)for p in('Peddle.cpp','PeddleDebugger.cpp','PeddleDisassembler.cpp','StrWriter.cpp')],'-o',str(out/'native')];q=subprocess.run(cmd,capture_output=True,text=True);(out/'build.log').write_text(q.stdout+q.stderr);q.check_returncode()
for row in rows:
 plan='build/opt-after/round250/native-'+row['name']+'.plan'
 for mode in('renderer','startup','keys'):
  q=subprocess.run([str(out/'native'),row['before'],row['after'],plan,mode,str(out/(row['name']+'-'+mode+'.jsonl'))],capture_output=True,text=True);(out/(row['name']+'-'+mode+'.log')).write_text(q.stdout+q.stderr);q.check_returncode();print(row['name'],mode,q.stdout.strip(),flush=True)
