import ctypes as c,json,re,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from call_calibration_measure import make_machine,run_workload,labels
from run_call_calibration import sha
from byte_call_protocol import cases as byte_cases,required_input_offsets as byte_inputs
from parameter_alias_protocol import cases as xor_cases,required_input_offsets as xor_inputs
w=Path('build/opt-after/round267');source=Path('tests/perf/call_calibration_peddle.cpp').read_text().replace('#include "../../third_party/peddle/zeropage_peddle.cpp"','#include "zeropage_peddle.cpp"');source=source.replace('    uint8_t accesses[65536];','    uint64_t visits[65536]{},costs[65536]{};\n    uint8_t accesses[65536];');source=source.replace('            stepInstruction();','''            const auto measured_pc = reg.pc;const auto measured_clock = clock;const bool measured=phase==1;
            stepInstruction();
            if(measured){++visits[measured_pc];costs[measured_pc]+=clock-measured_clock;}''');source=source.replace('void calibration_destroy(CalibrationMachine *m)', '''void calibration_profile(CalibrationMachine *m,uint64_t *visits,uint64_t *costs){std::memcpy(visits,m->visits,sizeof(m->visits));std::memcpy(costs,m->costs,sizeof(m->costs));}
void calibration_destroy(CalibrationMachine *m)''');cpp=w/'profile.cpp';cpp.write_text(source);libpath=w/'profile.dylib';cmd=['/usr/bin/clang++','-std=c++20','-O2','-dynamiclib','-fPIC','-Ithird_party/peddle',str(cpp),*[str(p)for p in sorted(Path('third_party/peddle/Peddle').glob('*.cpp'))],'-o',str(libpath)];p=subprocess.run(cmd,capture_output=True,text=True);(w/'profile-build.log').write_text(p.stdout+p.stderr);p.check_returncode()
rows=json.load(open('build/opt-after/round266/benchmark-controls.json'))['rows'];names=['zeropage-xor-stack-xor','zeropage-xor-static-xor','zeropage-byte-stack-byte_nested','zeropage-byte-static-byte_nested','zeropage-byte-stack-byte_branch','zeropage-byte-static-byte_branch','zeropage-masked-stack-leaf','zeropage-masked-static-leaf','zeropage-real-call-stack-nested','zeropage-real-call-static-nested'];ops=set('lda ldx ldy sta stx sty adc sbc and ora eor cmp cpx cpy inc dec asl lsr rol ror bit tax txa tay tya tsx txs inx dex iny dey pha pla php plp clc sec cli sei cld sed clv nop jsr jmp rts rti brk bcc bcs beq bne bmi bpl bvc bvs'.split());results=[]
for name in names:
 row=next(r for r in rows if r['name']==name);m=row['measurement'];normal=Path(row['artifact']);assert sha(normal)==row['prg_sha256'];folder=w/name;folder.mkdir(exist_ok=True);text=Path(str(normal)+'.asm').read_text().splitlines();instructions={};annotated=[]
 for i,line in enumerate(text):
  fields=line.strip().split();op=fields[0]if fields else''
  if op in ops:annotated.append(f'r267_instruction_{i}:');instructions[i]=line.strip()
  annotated.append(line)
 asm=folder/'workload.asm';asm.write_text('\n'.join(annotated)+'\n');image=folder/'workload.prg';p=subprocess.run(['../zeropage-tooling/bin/64tass','--m65xx','--cbm-prg','--vice-labels','-l',str(image)+'.labels','-o',str(image),str(asm)],capture_output=True,text=True);(folder/'assemble.log').write_text(p.stdout+p.stderr);p.check_returncode();assert image.read_bytes()==normal.read_bytes();lab=labels(Path(str(image)+'.labels'));by_pc={lab[f'r267_instruction_{i}']:text for i,text in instructions.items()if f'r267_instruction_{i}'in lab}
 lib,machine=make_machine(libpath.resolve());lib.calibration_profile.argtypes=[c.c_void_p,c.POINTER(c.c_uint64),c.POINTER(c.c_uint64)];kw=dict(case_source=xor_cases,required_inputs=xor_inputs)if 'xor'in name else dict(case_source=byte_cases,required_inputs=byte_inputs)if 'byte'in name else{}
 try:
  request=dict(compiler=m['compiler'],workload=m['workload'],artifact=str(normal.resolve()),files={'workload.prg':sha(normal)},software_stack=m['footprint']['software_stack']);actual=run_workload(lib,machine,request,**kw);assert actual['metrics']==m['metrics'],name;visits=(c.c_uint64*65536)();costs=(c.c_uint64*65536)();lib.calibration_profile(machine,visits,costs)
 finally:lib.calibration_destroy(machine)
 assert sum(visits)==actual['metrics']['instructions']and sum(costs)==actual['metrics']['cycles'];assert all(pc in by_pc for pc,n in enumerate(visits)if n),name
 meta=json.load(open(str(normal)+'.zpmap.json'));code=[s for s in meta['sections']if s['kind']=='code'and s['start']is not None];profile=[]
 for pc,n in enumerate(visits):
  if not n:continue
  owners=[s['owner']for s in code if s['start']<=pc<s['end']];profile.append(dict(pc=pc,instruction=by_pc[pc],visits=n,cycles=costs[pc],owners=owners))
 profile.sort(key=lambda r:-r['cycles']);result=dict(name=name,source=row['source'],source_sha256=sha(row['source']),normal_image=str(normal),normal_sha256=sha(normal),measurement=actual,profile=profile);results.append(result);print(name,'cases',actual['cases'],'cycles',sum(costs),'top',[(r['instruction'],r['cycles'])for r in profile[:6]],flush=True)
(w/'profiles.json').write_text(json.dumps(dict(status='green',scope='actual current R266 profiles with complete original protocols, no transformed candidate',rows=results,sha256={str(p):sha(p)for p in[Path(__file__),cpp,libpath,Path('tests/perf/call_calibration_peddle.cpp'),Path('third_party/peddle/zeropage_peddle.cpp'),*sorted(Path('third_party/peddle/Peddle').glob('*.cpp'))]}),indent=2)+'\n')
