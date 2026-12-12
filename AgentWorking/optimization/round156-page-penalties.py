from pathlib import Path
import sys,ctypes as c,json,hashlib,collections
sys.path.insert(0,str(Path('scripts').resolve()))
from verify_pointer_reuse import Image
p=Path(__file__).parent;lib=c.CDLL(str(Path('build/opt-after/round13/peddle-profile.dylib').resolve()))
branch={0x10:(0x80,False),0x30:(0x80,True),0x50:(0x40,False),0x70:(0x40,True),0x90:(1,False),0xb0:(1,True),0xd0:(2,False),0xf0:(2,True)}
indexed={0x19,0x1d,0x39,0x3d,0x59,0x5d,0x79,0x7d,0xb9,0xbd,0xbc,0xbe,0xd9,0xdd,0xf9,0xfd};indirect={0x11,0x31,0x51,0x71,0xb1,0xd1,0xf1}
results=[]
for source,expected_delta in [('tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_bounded_reduction.zp64',8),('tests/fixtures/emu/lang/pass/parity/composites/struct_values.zp64',10),('tests/fixtures/emu/lang/pass/parity/control/loops_calls_conditions_extra.zp64',1)]:
 filename=source.replace('/','_').replace('.zp64','_zp64.prg');pair=[]
 import shutil
 dest=p/'trace-artifacts'/filename;dest.parent.mkdir(exist_ok=True)
 for suffix in('','.labels','.asm','.zpmap.json'):shutil.copy2(str(Path('build/emu')/filename)+suffix,str(dest)+suffix)
 for phase,path in [('before',Path('build/opt-after/round155/artifacts')/filename),('after',p/'trace-artifacts'/filename)]:
  im=Image(lib,path);m=im.machine;im.reset(m);im.set_sp(m,255);im.write(m,1,0x37);im.set_pc(m,im.labels['zeropage_entry'] if 'zeropage_zp_enter'in im.labels else im.labels['main']);totals=collections.Counter();page_sites=collections.Counter();hooks={v:k for k,v in im.labels.items()if k.startswith('zeropage_test6502_')};assertions=0;hits=collections.Counter()
  for _ in range(1000000):
   r=im.regs(m);pc=r.pc;op=im.read(m,pc)
   if pc==im.labels.get('zeropage_test_exit'):break
   assert op!=0
   if op==0x20:
    target=im.read(m,pc+1)|(im.read(m,pc+2)<<8)
    if target in hooks:
     name=hooks[target]
     if name=='zeropage_test6502_pass':break
     if name.startswith('zeropage_test6502_hit_'):
      hits[int(name.split('_')[-1],16)]+=1;im.set_pc(m,pc+3);continue
     if name.startswith('zeropage_test6502_expect_hit_count_'):
      key,expected=map(lambda x:int(x,16),name.split('_')[-2:]);assert hits[key]==expected,(name,hits[key],expected);assertions+=1;im.set_pc(m,pc+3);continue
     assert name.startswith('zeropage_test6502_expect_equal_'),name
     kind=name.split('_')[-3];expected=int(name.split('_')[-1],16);actual=r.a|(r.x<<8)if kind=='u16'else r.a;assert actual==expected,(name,actual,expected);assertions+=1;im.set_pc(m,pc+3);continue
   im.step(m);n=im.regs(m);cycles=n.cycles-r.cycles
   if op in branch:
    mask,want=branch[op];taken=bool(r.p&mask)==want;disp=im.read(m,pc+1);disp=disp-256 if disp>=128 else disp;target=(pc+2+disp)&65535
    assert n.pc==(target if taken else(pc+2)&65535)
    extra=cycles-2-int(taken);assert extra in [0,1];totals['branch_base']+=2+int(taken);totals['branch_page']+=extra
    if extra:page_sites[('branch',pc)]+=extra
   elif op in indexed:
    extra=cycles-4;assert extra in [0,1],(hex(op),cycles);totals['indexed_base']+=4;totals['indexed_page']+=extra
    if extra:page_sites[('indexed',pc)]+=extra
   elif op in indirect:
    extra=cycles-5;assert extra in [0,1];totals['indexed_base']+=5;totals['indexed_page']+=extra
    if extra:page_sites[('indexed',pc)]+=extra
   elif op==0x4c:totals['JMP_absolute']+=cycles
   else:totals['other']+=cycles
  else:raise AssertionError('budget')
  r=im.regs(m);assert sum(totals.values())==r.cycles;pair.append({'phase':phase,'artifact':str(path),'prg_sha256':hashlib.sha256(path.read_bytes()).hexdigest(),'cycles':r.cycles,'assertions':assertions,'categories':dict(totals),'page_sites':[{'kind':kind,'pc':pc,'extra_cycles':value}for (kind,pc),value in page_sites.items()]});im.close()
 assert pair[0]['assertions']==pair[1]['assertions']
 deltas={key:pair[1]['categories'].get(key,0)-pair[0]['categories'].get(key,0)for key in set(pair[0]['categories'])|set(pair[1]['categories'])};assert sum(deltas.values())==pair[1]['cycles']-pair[0]['cycles']==expected_delta
 results.append({'source':source,'phases':pair,'category_deltas':deltas});print(source,deltas,flush=True)
from optimization_report import digest,load_snapshot,host_measurements
_,baseline=load_snapshot('AgentWorking/optimization/round155-after.jsonl');measured=host_measurements((p/'host-current.log').read_text())
for row in results:
 for r,reference in zip(row['phases'],(baseline[row['source']],measured[row['source']]),strict=True):assert r['cycles']==reference['cycles']and r['prg_sha256']==reference['prg_sha256']
(p/'slower-layout-proof.json').write_text(json.dumps({'status':'green','rows':results,'sha256':{str(q):digest(q)for q in[Path(__file__),Path('build/opt-after/round13/peddle-profile.dylib'),*[Path(r['artifact']+suffix)for row in results for r in row['phases']for suffix in('','.labels','.asm','.zpmap.json')]]},'scope':'Six actual host-fixture executions, matching assertion counts and independently measured original/final metrics. Per-instruction timing buckets separate structural changes from branch/indexed page penalties in the three smaller but slower images; not universal timing or ROM proof.'},indent=2)+'\n')
