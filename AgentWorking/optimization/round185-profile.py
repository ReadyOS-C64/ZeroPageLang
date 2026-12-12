"""Step actual startup/timed/teardown with a second Peddle bridge."""
import collections,ctypes as c,json,sys
from pathlib import Path
if not __debug__:raise SystemExit('Verification requires assertions')
sys.path.insert(0,'scripts')
from optimization_report import digest
from verify_runtime_loop_pages import bind,Regs
from call_calibration_measure import seed_memory,SENTINEL,INITIAL_SP
from call_calibration_protocol import cases,INPUT,OUTPUT
w=Path('build/opt-after/round185');manifest=w/'calls/all-builds.json';metrics=w/'calls/all-measurements.json';library=Path('build/opt-after/round13/peddle-profile.dylib');lib=c.CDLL(str(library.resolve()));pointer=c.c_void_p
create=bind(lib,'create',[],pointer);destroy=bind(lib,'destroy',[pointer]);reset=bind(lib,'reset',[pointer]);load=bind(lib,'load',[pointer,c.c_uint16,c.POINTER(c.c_uint8),c.c_size_t]);read=bind(lib,'read',[pointer,c.c_uint16],c.c_uint8);write=bind(lib,'write',[pointer,c.c_uint16,c.c_uint8]);regs=bind(lib,'regs',[pointer],Regs);step=bind(lib,'step_instruction',[pointer]);set_pc=bind(lib,'set_pc',[pointer,c.c_uint16]);set_sp=bind(lib,'set_sp',[pointer,c.c_uint8]);set_p=bind(lib,'set_p',[pointer,c.c_uint8]);set_a=bind(lib,'set_a',[pointer,c.c_uint8]);set_x=bind(lib,'set_x',[pointer,c.c_uint8]);set_y=bind(lib,'set_y',[pointer,c.c_uint8])
files=[Path(__file__),manifest,metrics,library,Path('scripts/call_calibration_measure.py'),Path('scripts/call_calibration_protocol.py'),Path('scripts/verify_runtime_loop_pages.py')];rows=[]
loads={0xa1,0xa5,0xa9,0xad,0xb1,0xb5,0xb9,0xbd,0xa2,0xa6,0xae,0xb6,0xbe,0xa0,0xa4,0xac,0xb4,0xbc};stores={0x81,0x85,0x8d,0x91,0x95,0x99,0x9d,0x86,0x8e,0x96,0x84,0x8c,0x94};transfers={0xaa,0xa8,0x8a,0x98,0xba,0x9a};branch={0x10,0x30,0x50,0x70,0x90,0xb0,0xd0,0xf0}
for build,metric in zip(json.loads(manifest.read_text()),json.loads(metrics.read_text())['rows'],strict=True):
 assert (build['compiler'],build['workload'])==(metric['compiler'],metric['workload']);path=Path(build['artifact']);prg=path.read_bytes();origin=int.from_bytes(prg[:2],'little');end=origin+len(prg)-2;assert digest(path)==metric['prg_sha256'];files.extend(p for p in path.parent.iterdir()if p.is_file())
 for count in (0,1,255):
  chosen=next(v for v in cases(build['workload'])if v.count==count and int.from_bytes(v.inputs[:2],'little')==65535);expected=next(v for v in metric['cases_detail']if v['name']==chosen.name);image=seed_memory(prg,origin,end,chosen);data=(c.c_uint8*65536).from_buffer(image);m=create();counter=collections.Counter();cycle=collections.Counter();opcodes=collections.Counter();sites=collections.Counter();rom=0;phase=0;timed_start=timed_end=None;phase_start=None;return_pc=caller_sp=None
  try:
   reset(m);load(m,0,data,65536);set_pc(m,metric['sys_entry']);set_sp(m,INITIAL_SP);set_p(m,0x24);set_a(m,0);set_x(m,0);set_y(m,0);initial=regs(m).cycles
   for _ in range(1000000):
    r=regs(m);pc=r.pc
    if pc==SENTINEL:
     assert phase==2 and r.sp==INITIAL_SP+2;break
    if pc==metric['benchmark_entry']:
     assert phase==0 and r.sp<=INITIAL_SP
     return_pc=((read(m,0x100+((r.sp+1)&255))|(read(m,0x100+((r.sp+2)&255))<<8))+1)&65535;caller_sp=(r.sp+2)&255;phase=1;timed_start=(r.cycles,r.instructions);phase_start=r.cycles-initial
    elif phase==1 and pc==return_pc and r.sp==caller_sp:phase=2;timed_end=(r.cycles,r.instructions)
    if not origin<=pc<end:
     assert build['compiler'].startswith('prog8')and phase!=1 and pc in (0xff81,0xff84,0xff8a,0xff99,0xffcc)
     rom+=1;write(m,pc,0x60)
    op=read(m,pc);assert op!=0;step(m);after=regs(m)
    if phase==1:
     category='JSR'if op==0x20 else'RTS'if op==0x60 else'load'if op in loads else'store'if op in stores else'transfer'if op in transfers else'branch'if op in branch else'hardware_save_restore'if op in (0x48,0x68,0x08,0x28)else'other'
     counter[category]+=1;cycle[category]+=after.cycles-r.cycles;opcodes[f'{op:02x}']+=1;sites[pc]+=after.cycles-r.cycles
    if phase==1 and after.pc==SENTINEL and after.sp==caller_sp and return_pc==SENTINEL:phase=2;timed_end=(after.cycles,after.instructions)
   else:raise AssertionError('instruction budget')
   assert timed_start and timed_end
   measured=timed_end[0]-timed_start[0];instructions=timed_end[1]-timed_start[1]
   assert measured==sum(cycle.values())==expected['cycles']and instructions==sum(counter.values())==expected['instructions'],(build['compiler'],chosen.name,measured,expected)
   assert bytes(read(m,OUTPUT+i)for i in range(len(chosen.outputs)))==chosen.outputs
   assert bytes(read(m,INPUT+i)for i in range(len(chosen.inputs)))==chosen.inputs
   assert rom=={'prog8':6,'prog8-nosysinit':2}.get(build['compiler'],0)
   rows.append(dict(compiler=build['compiler'],workload=build['workload'],case=chosen.name,count=count,cycles=measured,instructions=instructions,category_counts=dict(counter),category_cycles=dict(cycle),opcode_counts=dict(opcodes),hottest_pcs=[dict(pc=k,cycles=v)for k,v in sites.most_common(20)],startup_cycles=phase_start,teardown_cycles=regs(m).cycles-timed_end[0],rom_shims=rom));print(build['compiler'],build['workload'],count,measured,'JSRs',counter['JSR'],flush=True)
  finally:destroy(m)
(w/'profiles.json').write_text(json.dumps(dict(status='green',paired_protocol_cases=len(rows),rows=rows,method='Additional executions of zero/one/255-count existing cases using the independent step bridge. Reproduce actual SYS startup, timed entry/return boundary and teardown with seeded unknown RAM and only the same fixed Prog8 launcher ROM shims outside timing. Integer outputs, inputs, per-case timed cycles/instructions and shim counts reproduce the primary calibration. Opcode/PC/category totals identify emitted costs, not automatically removable overhead.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n')
