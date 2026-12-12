"""Measure unchanged original ABI pairs over identical full-value runtime grids."""
import json,sys
from pathlib import Path
sys.path.insert(0,'scripts')
from run_call_calibration import sha
from call_calibration_measure import make_machine,run_workload
from call_calibration_protocol import Case,SEEDS
w=Path('build/opt-after/round248');builds=json.load(open(w/'benchmark-builds.json'))
for p,h in builds['sha256'].items():assert sha(p)==h,p
counts=(0,1,2,3,7,8,15,16,31,32,63,64,127,128,254,255);bytes_=(0,1,2,7,17,31,63,127,128,129,159,160,192,253,254,255)
def mask(a,b):return int(a==b)+2*int(a!=b)+4*int(a<b)+8*int(a<=b)+16*int(a>b)+32*int(a>=b)
def cases(workload):
 for word in SEEDS:
  for byte in(counts if workload=='affine_sum'else bytes_):
   if workload=='affine_sum':
    outputs=[]
    for slope,bias in((3,7),(7,509),(256,65535)):
     value=word
     for i in range(byte):value=(value+slope*i+bias)&65535
     outputs.append(value.to_bytes(2,'little'))
    inputs=bytes((byte,0x83))+word.to_bytes(2,'little');result=b''.join(outputs)
   else:assert workload=='mixed_compare';inputs=word.to_bytes(2,'little')+bytes([byte]);result=bytes([mask(word,byte),mask(byte,word)])
   yield Case(f'word_{word}_byte_{byte}',inputs,result,count=byte)
lib,machine=make_machine(Path('build/opt-after/round151/calibration-peddle-built.dylib').resolve());rows=[];files=[Path(__file__),w/'benchmark-builds.json',Path('scripts/call_calibration_measure.py'),Path('scripts/call_calibration_protocol.py'),Path('build/opt-after/round151/calibration-peddle-built.dylib')]
try:
 for source in builds['rows']:
  for phase,p in source['phases'].items():
   artifact=Path(p['artifact']);row=dict(compiler='zeropage-'+source['abi'],workload=source['workload'],artifact=str(artifact.resolve()),files={'workload.prg':sha(artifact)})
   if source['abi']=='stack':row['software_stack']=dict(base=0xc8f9 if source['workload']=='affine_sum'else 0xc8ff,capacity=256,zp_sp=0xe0,zp_fp=0xe2)
   measurement=run_workload(lib,machine,row,case_source=cases,required_inputs=lambda workload,case:(0,2,3)if workload=='affine_sum'else(0,1,2));assert measurement['cases']==256;rows.append(dict(workload=source['workload'],abi=source['abi'],phase=phase,source=source['source'],compiler_sha256=p['compiler_sha256'],measurement=measurement));files.extend(Path(str(artifact)+s)for s in('','.asm','.labels','.zpmap.json'));print(source['workload'],source['abi'],phase,measurement['footprint']['prg_bytes'],measurement['metrics']['cycles'],measurement['footprint']['software_stack_written_high_water'],flush=True)
finally:lib.calibration_destroy(machine)
comparisons=[]
for workload in('affine_sum','mixed_compare'):
 for abi in('static','stack'):
  a,b=[next(r['measurement']for r in rows if(r['workload'],r['abi'],r['phase'])==(workload,abi,p))for p in('before','after')];details=[]
  for x,y in zip(a['cases_detail'],b['cases_detail'],strict=True):assert x['name']==y['name'];details.append(dict(name=x['name'],before=x['cycles'],after=y['cycles'],delta=y['cycles']-x['cycles']))
  comparisons.append(dict(workload=workload,abi=abi,prg_bytes=[a['footprint']['prg_bytes'],b['footprint']['prg_bytes']],cycles=[a['metrics']['cycles'],b['metrics']['cycles']],footprints=[a['footprint'],b['footprint']],hardware_peak=[a['metrics']['peak_hardware_stack_additional_bytes'],b['metrics']['peak_hardware_stack_additional_bytes']],regressions=[d for d in details if d['delta']>0],per_case=details))
(w/'benchmark-measurements.json').write_text(json.dumps(dict(status='green',cases_per_compiler_per_source=256,rows=rows,comparisons=comparisons,method='Actual normal saved R247/final R248 source-bound PRGs, all four original static/stack sources and exact same256 runtime inputs per source/compiler. Complete full-word values/all six relations/both operand orders and original wrapping three sums, independent numeric oracles. Actual shared Peddle startup/timed benchmark/teardown/readonly required inputs/full output bytes/caller stack/arena and edge canaries; no mid-execution source/CPU substitution. Every per-case regression and source width/ABI/arena retained. All four retained sources remeasured; unchanged siblings remain controls. Software arena reserve/high-water/loaded working/HW/ZP reported separately. No cross-ABI raw flag equality/whole-app or competitor percentage.',sha256={str(p):sha(p)for p in files}),indent=2)+'\n');print('all8 images/2048cases independently verified',flush=True)
