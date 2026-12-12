import json,os,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from call_calibration_measure import labels
w=Path('build/opt-after/round232');out=w/'adverse';out.mkdir(exist_ok=True);original=Path('examples/benchmarks/loops/affine_sum_additions_stack.zp64').read_text()
def observe(address):return original.replace('    const count: *volatile u8',f'    const watch:*volatile u8=@ptrFromInt({address});\n    const sink:*volatile u8=@ptrFromInt(0xc120);\n    sink.* = watch.*;\n    const count: *volatile u8',1)
variants={'physical_y':'const test6502=@import("test6502");\n'+original.replace('export fn main() callconv(.static) void { benchmark(); }','export fn main() callconv(.static) void { benchmark(); test6502.expectY(1,0); }'),'hardware_page':observe('0x0100'),'source_frame':observe('0xc900'),'zero_page_fp':observe('0x00e2'),'movable_code':observe('0x0805'),'public_root':original+'\nexport fn external_entry(x:u8)u8{return x;}\n'};variants['full_word_count']=original.replace('count: u8','count: u16')
header=original[:original.index('fn sum3')];helper=original[original.index('fn sum3'):original.index('fn sum7')]
variants['joined_incoming_fp']=header+helper+'\nfn through(count:u8,seed:u16) callconv(.stack) u16 {var extra:u16=seed;return sum3(count,extra);}\nfn benchmark() callconv(.static) void {\n const count:*volatile u8=@ptrFromInt(0xc100);const seed:*volatile u16=@ptrFromInt(0xc102);const out:*volatile u16=@ptrFromInt(0xc110);\n out.* = sum3(count.*,seed.*);out.* = through(count.*,seed.*);\n}\nexport fn main() callconv(.static) void {benchmark();}\n'
rows=[]
for name,source in variants.items():
 path=out/(name+'.zp64');path.write_text(source);images=[]
 for phase in('before','after'):
  p=out/(name+'-'+phase+'.prg');q=subprocess.run([str(w/('zp64c-'+phase)),'compile',str(path),'-o',str(p)],capture_output=True,text=True,env=dict(os.environ,ZEROPAGE_64TASS=str(Path('../zeropage-tooling/bin/64tass').resolve())));(out/(name+'-'+phase+'.log')).write_text(q.stdout+q.stderr);q.check_returncode();images.append(p)
 assert images[0].read_bytes()==images[1].read_bytes(),name;assert '; zeropage_stack_affine_closed_summary 'not in Path(str(images[1])+'.asm').read_text();rows.append(dict(name=name,source=str(path),exact_fallback=True));print(name,'exact source fallback green',flush=True)
old=w/'benchmarks/affine_sum/stack/before/workload.prg';new=w/'benchmarks/affine_sum/stack/after/workload.prg';plan=w/'source-proof/native.plan';raw=bytearray(new.read_bytes());lab=labels(Path(str(new)+'.labels'));m=json.load(open(str(new)+'.zpmap.json'));sec=next(s for s in m['sections']if s['owner']=='function:sum3'and s['kind']=='code');lo,hi=[x-0x801+2 for x in(sec['start'],sec['end'])];at=raw.rfind(bytes([0x6d,0xfc,0xc8]),lo,hi);assert at>=lo;raw[at+1]=0xfa;fault=out/'wrong-direct-word.prg';fault.write_bytes(raw)
checks=[]
def reject(name,image,p):
 q=subprocess.run([str(w/'source-proof/compare'),str(old),str(image),str(p)],capture_output=True,text=True);log=out/(name+'.log');log.write_text(q.stdout+q.stderr);assert q.returncode==5 and ('failure'in q.stderr or 'mismatch'in q.stderr),(name,q.returncode,q.stderr);checks.append(dict(name=name,exit_code=q.returncode));print(name,'rejected',flush=True)
reject('wrong-direct-word',fault,plan)
lines=plan.read_text().splitlines()
for name,token,value in [('shifted-full-word-seed',3,'2'),('false-source-frame',7,'8')]:
 bad=lines.copy();fields=bad[1].split();fields[token]=value;bad[1]=' '.join(fields);p=out/(name+'.plan');p.write_text('\n'.join(bad)+'\n');reject(name,new,p)
bad=lines.copy();binding=json.load(open(w/'source-proof/binding-proof.json'));first=binding['images'][0]['publications'][0];needle=f"{first['pc']} 0";assert bad.count(needle)==1;site=bad.index(needle);bad[site]=f"{first['pc']} 1";p=out/'false-register-publication.plan';p.write_text('\n'.join(bad)+'\n');reject('false-register-publication',new,p)
files={Path(__file__),plan,w/'source-proof/compare',old,new,*[p for p in out.rglob('*')if p.is_file()and p.name!='proof.json']};(out/'proof.json').write_text(json.dumps(dict(status='green',source_controls=rows,native_rejections=checks,method='Eight actual unchanged stack source observer/root/count/context controls retain EXACT saved PRGs: CPUY,HW page,full source arena,FPZP,code and public export. Actual new direct ADC word operand changed to seed, shifted full-word seed certificate,false full source frame size and false saved-source word register-publication binding all rejected at real native execution; no source/input/CPU substitution.',sha256={str(p):sha(p)for p in sorted(files)}),indent=2)+'\n')
