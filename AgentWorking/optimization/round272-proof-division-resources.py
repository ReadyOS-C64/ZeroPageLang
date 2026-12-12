"""Measure canonical resource grid separately from supplemental status/SP cases."""
import json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from call_calibration_measure import make_machine,run_workload
from call_calibration_protocol import Case
from run_call_calibration import sha
w=Path('build/opt-after/round272');binding=json.load(open(w/'binding-proof.json'))['rows'];casefile=w/'native/36-original.cases';original=[list(map(int,l.split()))for l in casefile.read_text().splitlines()];grid=original[:-192];assert len(grid)==5687 and all(x[-2:]==[0x24,247]for x in grid)
def cases(workload):
 for i,row in enumerate(grid):yield Case('grid_'+str(i),bytes(row[:4]),row[5].to_bytes(2,'little')+row[6].to_bytes(2,'little'),count=2)
lib,machine=make_machine(Path('build/opt-after/round267/profile.dylib').resolve());rows=[]
try:
 for name in ['36','37']:
  r=next(r for r in binding if r['name']==name)
  for phase in ['before','after']:
   image=Path(r[phase]).resolve();request=dict(compiler='zeropage-divide-stack',workload='divide',artifact=str(image),files={'workload.prg':sha(image)},software_stack=dict(base=0xc8f9,capacity=256,zp_sp=0xe0,zp_fp=0xe2) if name=='36' else None);result=run_workload(lib,machine,request,case_source=cases,required_inputs=lambda workload,case:range(4));rows.append(dict(name=name,phase=phase,measurement=result));print(name,phase,result['metrics']['cycles'],result['footprint']['prg_bytes'],result['footprint']['software_stack_written_high_water'],flush=True)
finally:lib.calibration_destroy(machine)
assert len(rows)==4
assert rows[0]['measurement']['metrics']['cycles']-rows[1]['measurement']['metrics']['cycles']==12*5687
assert rows[2]['measurement']['metrics']['cycles']-rows[3]['measurement']['metrics']['cycles']==4*5687
(w/'division-resources.json').write_text(json.dumps(dict(status='green',rows=rows,resource_cases_per_phase=5687,supplemental_status_sp_cases_kept_in_native_proof=192,method='Actual original5687input-grid calls with shared unchanged calibration/oracles and canonical P24/SPf7. Additional original192status/SP cases remain in the independent exact native proof; no relabeling of their execution contexts. Physical timed write coverage and allocated high-water are separate metrics.'),indent=2)+'\n')
