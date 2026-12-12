import ctypes,hashlib,json,sys
from pathlib import Path
if not __debug__:raise SystemExit('Verification requires assertions')
sys.path.insert(0,'scripts')
from verify_pointer_reuse import Image
from optimization_report import digest
w=Path('build/opt-after/round167');n=w/'native';library=Path('build/opt-after/round13/peddle-profile.dylib');lib=ctypes.CDLL(str(library.resolve()));files=[Path(__file__),library];rows=[]
for profile in ('known','relative'):
 images=[n/('locals-'+profile+'-'+phase+'.prg')for phase in ('before','after')]
 source=n/('locals-'+profile+'.zp64');files.append(source)
 for p in images:files.extend(Path(str(p)+suffix)for suffix in ('','.asm','.labels','.zpmap.json'))
 for initial in (0x20,0x21,0x64,0xe7):
  phases=[]
  for p in images:
   image=Image(lib,p);m=image.machine
   try:
    image.reset(m);image.set_sp(m,255);image.set_p(m,initial);image.set_a(m,0x56);image.set_x(m,0x9b);image.set_y(m,0xa7);image.write(m,1,0x37);image.set_pc(m,image.labels['main'])
    calls={key:[]for key in ('root','local','identity','relay')if key in image.labels}
    for _ in range(200000):
     r=image.regs(m)
     if r.pc==image.labels['zeropage_test_exit']:break
     for name in calls:
      if r.pc==image.labels[name]:calls[name].append((image.read(m,0xf7)|(image.read(m,0xf8)<<8))-(0xc800 if profile=='known'else 0xc8f9))
     assert image.read(m,r.pc)!=0;image.step(m)
    else:raise AssertionError('execution budget')
    assert r.sp==255
    assert calls['root']==([0]if profile=='known'else[0,4]),calls
    sections=json.loads(Path(str(p)+'.zpmap.json').read_text())['sections'];code=set()
    for s in sections:
     if s['kind']=='code'and s['start']is not None:code.update(range(s['start'],s['end']))
    phases.append(dict(cycles=r.cycles,registers={key:getattr(r,key)for key in ('pc','a','x','y','p','sp')},noncode_memory_sha256=hashlib.sha256(bytes(image.read(m,a)for a in range(65536)if a not in code)).hexdigest(),entry_prefixes=calls))
   finally:image.close()
  for key in ('registers','noncode_memory_sha256','entry_prefixes'):assert phases[0][key]==phases[1][key],(profile,initial,key)
  assert phases[1]['cycles']<=phases[0]['cycles']
  rows.append(dict(profile=profile,initial_p=initial,observed=phases));print(profile,hex(initial),phases[0]['entry_prefixes'],flush=True)
(n/'main-contexts-proof.json').write_text(json.dumps(dict(status='green',paired_cases=len(rows),rows=rows,method='Execute the unchanged known/relative local-state source programs from actual main with four D-clear status/register initializations. Directly observe original private root entries at source-created SP prefixes zero/four, including the real relay and saved link; all terminal registers and all non-code memory agree. Additional whole-program evidence, independent of synthetic direct private entry probes.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n')
