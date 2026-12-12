import ctypes,json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from verify_pointer_reuse import Image
from optimization_report import digest
w=Path('build/opt-after/round174');p=w/'public';library=Path('build/opt-after/round13/peddle-profile.dylib');lib=ctypes.CDLL(str(library.resolve()));images=[p/(phase+'.prg') for phase in('before','after')];assert images[0].read_bytes()==images[1].read_bytes();runners=[Image(lib,image) for image in images];files=[Path(__file__),p/'widened.zp64',library,w/'zp64c-before',w/'zp64c-after'];cases=0
try:
 for seed in range(65536):
  observed=[im.call('widened',{'value':(seed&255,1)},{},seed) for im in runners]
  assert observed[0][1:]==observed[1][1:] and observed[0][0].a|(observed[0][0].x<<8)==2*(seed&255)+1;cases+=1
finally:
 for im in runners:im.close()
for image in images:files.extend(Path(str(image)+suffix) for suffix in('','.asm','.labels','.zpmap.json'))
(p/'proof.json').write_text(json.dumps(dict(status='green',paired_cases=cases,image_identity=True,method='An actual source-level exported u8-to-u16 shift/add function retains identical images because public lowering currently uses the distinct PHA/PLA word packet. Exhaust every AX-context seed with a runtime byte argument and independent doubled-byte-plus-one oracle; raw AXYP/SP and ordinary observed state match. D-clear source ABI. This is a deliberate unchanged public control and a measured next target, not evidence that the PHA form is optimized.',sha256={str(f):digest(f) for f in files}),indent=2)+'\n');print('public PHA/PLA control',cases,'pairs')
