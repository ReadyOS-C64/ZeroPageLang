import json,os,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from call_calibration_measure import labels
w=Path('build/opt-after/round230');out=w/'adverse';out.mkdir(exist_ok=True);original=Path('examples/benchmarks/loops/affine_sum_additions_static.zp64').read_text();variants={
 'native_y_observer':'const test6502=@import("test6502");\n'+original.replace('export fn main() callconv(.static) void { benchmark(); }','export fn main() callconv(.static) void { benchmark(); test6502.expectY(1,0); }'),
 'hardware_observer':original.replace('    const count: *volatile u8', '    const watch:*volatile u8=@ptrFromInt(0x0100);\n    const sink:*volatile u8=@ptrFromInt(0xc120);\n    sink.* = watch.*;\n    const count: *volatile u8',1),
 'public_root':original+'\nexport fn external_entry(x:u8)u8{return x;}\n',
 'full_word_count':original.replace('count: u8, seed: u16','count: u16, seed: u16'),
 'nonunit_step':original.replace('index += 1;','index += 2;'),
 'temporary_escape':original.replace('var term: u16 = index;', 'var term: u16 = index; const observed = &term;'),
 'temporary_other_value':original.replace('term = term + term;', 'term = term + index;'),
}
rows=[]
for name,source in variants.items():
 assert source!=original;path=out/(name+'.zp64');path.write_text(source);images=[]
 for phase,binary in [('before',w/'zp64c-before'),('after',w/'zp64c-after')]:
  artifact=out/(name+'-'+phase+'.prg');q=subprocess.run([str(binary),'compile',str(path),'-o',str(artifact)],capture_output=True,text=True,env=dict(os.environ,ZEROPAGE_64TASS=str(Path('../zeropage-tooling/bin/64tass').resolve())));(out/(name+'-'+phase+'.log')).write_text(q.stdout+q.stderr);q.check_returncode();images.append(artifact)
 assert images[0].read_bytes()==images[1].read_bytes(),name;rows.append(dict(name=name,source=str(path),images=list(map(str,images)),exact_fallback=True));print(name,'exact fallback green',flush=True)
artifact=w/'benchmarks/affine_sum/static/after/workload.prg';raw=bytearray(artifact.read_bytes());lab=labels(Path(str(artifact)+'.labels'));start=lab['sum256']-0x801+2;end=lab['sum256_count']-0x801+2;site=raw.index(bytes([0x69,255]),start,end);raw[site+1]=254;fault=out/'wrong-bias.prg';fault.write_bytes(raw);old=w/'benchmarks/affine_sum/static/before/workload.prg';q=subprocess.run([str(w/'source-proof/compare'),str(old),str(fault),str(w/'source-proof/native.plan')],capture_output=True,text=True);(out/'wrong-bias.log').write_text(q.stdout+q.stderr);assert q.returncode==5 and 'execution/source failure'in q.stderr
files=[Path(__file__),*[p for p in out.rglob('*')if p.is_file()and p.name!='proof.json']];(out/'proof.json').write_text(json.dumps(dict(status='green',source_controls=rows,native_fault_rejected=True,method='Actual ordinary compiler original source controls. PhysicalY/HW observers/public root/fullword count/nonunit step retain EXACT prior PRG. An actual closed-sum new self-doubling reduction ADC#255 byte changed to254 is rejected at real whole-source helper execution; no source oracle or parameter substitution.',sha256={str(p):sha(p)for p in files}),indent=2)+'\n')
