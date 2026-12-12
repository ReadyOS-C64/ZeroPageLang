"""Decode and trace actual changed corpus snapshots with the host hook protocol."""
import collections,ctypes as c,json,os,re,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
from verify_pointer_reuse import Image
sys.path.insert(0,'build/opt-after/round191/native');from readonly_alias import bind
from assignments import symbols
from parameter_proof import audit as audit_parameters,STORE
w=Path('build/opt-after/round191');out=w/'corpus-impact';out.mkdir(exist_ok=True);before=json.loads((w/'corpus-before.json').read_text());after=json.loads((w/'corpus-after.json').read_text());changes=json.loads((w/'corpus-changes.json').read_text());contracts=json.loads((w/'corpus-contracts.json').read_text());library=Path('build/opt-after/round13/peddle-profile.dylib');lib=c.CDLL(str(library.resolve()));files=[Path(__file__),library,Path('src/emu_test_runner.zig')];rows=[]
branch={0x10:(0x80,False),0x30:(0x80,True),0x50:(0x40,False),0x70:(0x40,True),0x90:(1,False),0xb0:(1,True),0xd0:(2,False),0xf0:(2,True)}
for source,delta in changes.items():
 a,b=before[source],after[source];images=[Path(r['artifact'])for r in(a,b)];texts=[Path(str(p)+'.asm').read_text()for p in images];labs=[symbols(p)for p in images];maps=[json.loads(Path(str(p)+'.zpmap.json').read_text())for p in images];catalogs=[]
 for filename in contracts[source]['parameter_evidence']:
  p=Path(filename)
  if p.suffix=='.json':
   r=json.loads(p.read_text())
   if 'functions'in r and 'cells'in r:catalogs.append(r);files.append(p)
 assert len(catalogs)==1;cert=audit_parameters(texts,labs,maps,catalogs[0]);assert cert['removed']and all(r['width']==1 for r in cert['removed']);points={}
 for r in cert['removed']:
  selected=[i for i,line in enumerate(texts[0].splitlines())if(m:=STORE.fullmatch(line.strip()))and m[2]==r['label']and not m[3]];assert len(selected)==1;points[selected[0]]=r['old']
 lines=[]
 for i,line in enumerate(texts[0].splitlines()):
  if i in points:lines.append(f'zeropage_r189_corpus_copy_{i}:')
  lines.append(line)
 asm=out/(Path(source).stem+'.asm');asm.write_text('\n'.join(lines)+'\n');prg=asm.with_suffix('.prg');tass=os.environ.get('ZEROPAGE_64TASS')or str(Path('../zeropage-tooling/bin/64tass').resolve());q=subprocess.run([tass,'--m65xx','--cbm-prg','--vice-labels','-l',str(prg)+'.labels','-o',str(prg),str(asm)],capture_output=True,text=True);log=asm.with_suffix('.log');log.write_text(q.stdout+q.stderr);q.check_returncode();assert prg.read_bytes()==images[0].read_bytes();named=symbols(prg);data=prg.read_bytes();origin=data[0]|data[1]<<8;sites=[]
 for line,address in points.items():
  pc=named[f'zeropage_r189_corpus_copy_{line}'];offset=pc-origin+2;assert data[offset]==0x8d and data[offset+1]|data[offset+2]<<8==address;sites.append(pc)
 phases=[]
 for ph,(image,metric)in enumerate(zip(images,(a,b),strict=True)):
  im=Image(lib,image);m=im.machine
  try:
   im.reset(m);im.set_pc(m,im.labels['zeropage_entry']);im.set_p(m,0x20);im.set_sp(m,0xf9);im.write(m,1,0x37);hooks={value:key for key,value in im.labels.items()if key.startswith('zeropage_test6502_')};exit=im.labels['zeropage_test_exit'];counts=collections.Counter();pages=0;hits=collections.Counter();hook_count=0;hit_counts=collections.Counter()
   for _ in range(1000000):
    regs=im.regs(m);pc=regs.pc
    if pc==exit:break
    op=im.read(m,pc);assert op!=0
    if op==0x20:
     target=im.read(m,pc+1)|(im.read(m,pc+2)<<8)
     if target in hooks:
      name=hooks[target];hook_count+=1
      if name=='zeropage_test6502_pass':im.set_pc(m,pc+3);break
      match=re.fullmatch(r'zeropage_test6502_expect_equal_(u8|i8|bool|u16)_[0-9a-fA-F]+_([0-9a-fA-F]+)',name)
      if match:assert (regs.a|(regs.x<<8)if match[1]=='u16'else regs.a)==int(match[2],16),name
      elif match:=re.fullmatch(r'zeropage_test6502_hit_([0-9a-fA-F]+)',name):hit_counts[int(match[1],16)]+=1
      elif match:=re.fullmatch(r'zeropage_test6502_expect_hit_count_([0-9a-fA-F]+)_([0-9a-fA-F]+)',name):assert hit_counts[int(match[1],16)]==int(match[2],16),name
      else:raise AssertionError(('unexpected/failure hook',name))
      im.set_pc(m,pc+3);continue
    counts[op]+=1
    if ph==0 and pc in sites:hits[pc]+=1
    im.step(m)
    if op in branch:
     mask,want=branch[op];taken=bool(regs.p&mask)==want;extra=im.regs(m).cycles-regs.cycles-2-int(taken);assert extra in(0,1);pages+=extra
   else:raise AssertionError('instruction budget')
   assert im.regs(m).cycles==metric['cycles']and im.regs(m).instructions==metric['instructions']and hook_count==metric['intercepted_calls'];phases.append(dict(cycles=im.regs(m).cycles,instructions=im.regs(m).instructions,branch_pages=pages,stores=dict(hits),opcodes=dict(counts),assertions=hook_count))
  finally:im.close()
 hits=list(phases[0]['stores'].values());print(source,'stores',len(points),hits,'cycles',[p['cycles']for p in phases],'pages',[p['branch_pages']for p in phases],flush=True);assert len(hits)==len(points)and phases[0]['cycles']-phases[1]['cycles']==4*sum(hits)+phases[0]['branch_pages']-phases[1]['branch_pages']
 diff={key:phases[1]['opcodes'].get(key,0)-phases[0]['opcodes'].get(key,0)for key in set(phases[0]['opcodes'])|set(phases[1]['opcodes'])};assert all(v==(-sum(hits)if k==0x8d else 0)for k,v in diff.items());assert delta==dict(bytes=-4*len(points),cycles=-4*sum(hits)+phases[1]['branch_pages']-phases[0]['branch_pages'])
 rows.append(dict(source=source,executions_per_removed_store=hits,code_bytes_removed=3*len(points),data_bytes_reclaimed=len(points),observed=phases,opcode_deltas=diff));files.extend([Path(source),asm,prg,Path(str(prg)+'.labels'),log,*[Path(str(p)+s)for p in images for s in('','.asm','.labels','.zpmap.json')]])
(out/'proof.json').write_text(json.dumps(dict(status='green',paired_cases=len(rows),rows=rows,method='Actual deleted STA absolute bytes and formal addresses are decoded through byte-identical test-only label assembly. Independent Peddle tracing mirrors only the documented host interception protocol, checks every reached scalar assertion and hit-count oracle, and reproduces exact host cycles/instructions/intercept counts. Deleted store execution counts account for every saved cycle. Every retained opcode count including PHA/PLA remains equal; Actual branch page deltas are recorded separately, including the block-expression layout saving.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n');print(len(rows),'corpus pairs: exact byte store, data, instruction and page costs verified')
