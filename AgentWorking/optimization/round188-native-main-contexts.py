import ctypes,hashlib,json,sys
from pathlib import Path
if not __debug__:raise SystemExit('Verification requires assertions')
sys.path.insert(0,'scripts')
from verify_pointer_reuse import Image
from optimization_report import digest
from program_state import Trace
from support import pair
w=Path('build/opt-after/round188');n=w/'native';library=Path('build/opt-after/round13/peddle-profile.dylib');lib=ctypes.CDLL(str(library.resolve()));files=[Path(__file__),Path(__file__).with_name("program_state.py"),library];rows=[]
for family,profile in ((family,profile)for family in ('locals','words')for profile in ('known','relative')):
 images=[n/(family+'-'+profile+'-'+phase+'.prg')for phase in ('before','after')]
 source=n/(family+'-'+profile+'.zp64');files.append(source)
 bundle=pair('main-'+family+'-'+profile,source,images);files+=bundle['files']
 for p in images:files.extend(Path(str(p)+suffix)for suffix in ('','.asm','.labels','.zpmap.json'))
 for initial in (0x20,0x21,0x64,0xe7):
  phases=[]
  for phase,p in enumerate(images):
   image=Image(lib,p);m=image.machine
   try:
    image.reset(m);image.set_sp(m,255);image.set_p(m,initial);image.set_a(m,0x56);image.set_x(m,0x9b);image.set_y(m,0xa7);image.write(m,1,0x37);image.set_pc(m,image.labels['main'])
    raw=images[0].read_bytes();origin=int.from_bytes(raw[:2],'little');trace=Trace(image,(origin,origin+len(raw)-2),bundle,phase)
    names=('root','local','identity','relay')if family=='locals'else('general_add','page_add','general_sub','commuted_add','literal_lhs_control','nested_add','recursive_add','narrow_add','mixed_add')
    calls={key:[]for key in names if key in image.labels}
    for _ in range(200000):
     r=image.regs(m)
     if r.pc==image.labels['zeropage_test_exit']:break
     for name in calls:
      if r.pc==image.labels[name]:calls[name].append((image.read(m,0xf7)|(image.read(m,0xf8)<<8))-(0xc800 if profile=='known'else 0xc8f9))
     assert image.read(m,r.pc)!=0;trace.before(r);image.step(m)
    else:raise AssertionError('execution budget')
    assert r.sp==255
    if family=='locals':assert calls['root']==([0]if profile=='known'else[0,4]),calls
    else:
     metadata=json.loads((n/('words-original-'+profile+'-after-layouts.json')).read_text())
     for name in calls:
      offsets=[0]if profile=='known'else[0,next(f for f in metadata['frames']if f['name']=='relay_'+name)['size']+2]
      assert calls[name]==offsets,(family,profile,name,calls[name],offsets)
    phases.append(dict(cycles=r.cycles,state=trace.snapshot(r,'exit'),entry_prefixes=calls))
   finally:image.close()
  for key in ('state','entry_prefixes'):assert phases[0][key]==phases[1][key],(profile,initial,key)
  assert phases[1]['cycles']<=phases[0]['cycles']
  rows.append(dict(family=family,profile=profile,initial_p=initial,observed=phases));print(family,profile,hex(initial),phases[0]['entry_prefixes'],flush=True)
(n/'main-contexts-proof.json').write_text(json.dumps(dict(status='green',paired_cases=len(rows),rows=rows,method='Execute the unchanged known/relative local-state and nine-word-wrapper source programs from actual main with four D-clear status/register initializations. Directly observe original private root entries at source-created SP prefixes zero/four, including the real relay and saved link; terminal registers, fixed/arena/relocated data, call sequence and all hardware bytes agree with actual JSR return cells semantically normalized. Additional whole-program evidence, independent of synthetic direct private entry probes.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n')
