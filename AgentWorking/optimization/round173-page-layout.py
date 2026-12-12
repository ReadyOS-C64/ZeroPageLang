import ctypes,json,re,sys
from pathlib import Path
sys.path.insert(0,'scripts');from verify_pointer_reuse import Image
from optimization_report import digest
sys.path.insert(0,'build/opt-after/round173/native');from program_state import Timing
w=Path('build/opt-after/round173');libpath=Path('build/opt-after/round13/peddle-profile.dylib');lib=ctypes.CDLL(str(libpath.resolve()));source='tests/fixtures/emu/lang/pass/parity/control/control_flow_returns.zp64';rows=[];files=[Path(__file__),libpath,Path(source),w/'native/program_state.py',Path('src/emu_test_runner.zig')]
for phase in('before','after'):
 row=json.loads((w/('corpus-'+phase+'.json')).read_text())[source];p=Path(row['artifact']);files.extend(Path(str(p)+suffix) for suffix in('','.asm','.labels','.zpmap.json'));im=Image(lib,p);m=im.machine
 try:
  im.reset(m);im.set_sp(m,255);im.set_p(m,0x20);im.set_pc(m,im.labels['main']);timing=Timing(im);hooks={v:k for k,v in im.labels.items() if k.startswith('zeropage_test6502_')};checks=[]
  for _ in range(10000):
   r=im.regs(m)
   if r.pc==im.labels['zeropage_test_exit']:break
   if r.pc in hooks:
    name=hooks[r.pc];match=re.fullmatch(r'zeropage_test6502_expect_equal_u8_([0-9a-f]+)_([0-9a-f]+)',name)
    if match:assert r.a==int(match[2],16)
    else:assert name=='zeropage_test6502_pass'
    checks.append((name,r.a))
   assert im.read(m,r.pc)!=0;timing.step(r,(im.step(m),im.regs(m))[1])
  else:raise AssertionError('timeout')
  assert len(checks)==11 and r.cycles==row['cycles']+12*len(checks),(phase,len(checks),r.cycles,row['cycles'],checks)
  rows.append(dict(phase=phase,stepped_cycles=r.cycles,host_cycles=row['cycles'],categories=dict(timing.categories),branch_pages=dict(timing.branch_pages),assertions=checks))
 finally:im.close()
a,b=rows;delta={k:b['categories'].get(k,0)-a['categories'].get(k,0) for k in set(a['categories'])|set(b['categories'])};assert a['assertions']==b['assertions'] and delta.get('branch_page')==-1 and all(v==0 for k,v in delta.items() if k!='branch_page');assert b['host_cycles']-a['host_cycles']==-1
(w/'page-layout-proof.json').write_text(json.dumps(dict(status='green',paired_cases=1,rows=rows,category_deltas=delta,method='Step the actual changed corpus main, validate all ten assertion hooks and pass, and account for the eleven JSR/RTS hook pairs (twelve cycles each) intercepted before JSR by the host harness. The sole cycle gain is exactly one fewer taken branch crossing a page. All other timing categories are identical.',sha256={str(p):digest(p) for p in files}),indent=2)+'\n');print(rows,delta)
