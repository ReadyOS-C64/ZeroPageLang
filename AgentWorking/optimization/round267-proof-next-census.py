import ctypes as c,json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from call_calibration_measure import make_machine,run_workload
from parameter_alias_protocol import cases,required_input_offsets
from run_call_calibration import sha
w=Path('build/opt-after/round267');r=next(r for r in json.load(open(w/'benchmark-controls.json'))['rows']if r['name']=='zeropage-xor-stack-xor');m=r['measurement'];lib,machine=make_machine((w/'profile.dylib').resolve());lib.calibration_profile.argtypes=[c.c_void_p,c.POINTER(c.c_uint64),c.POINTER(c.c_uint64)]
try:
 actual=run_workload(lib,machine,dict(compiler=m['compiler'],workload=m['workload'],artifact=str(Path(r['artifact']).resolve()),files={'workload.prg':sha(r['artifact'])},software_stack=m['footprint']['software_stack']),case_source=cases,required_inputs=required_input_offsets);assert actual['metrics']==m['metrics'];visits=(c.c_uint64*65536)();costs=(c.c_uint64*65536)();lib.calibration_profile(machine,visits,costs)
finally:lib.calibration_destroy(machine)
binding=next(r for r in json.load(open(w/'binding-proof.json'))['rows']if r['name']=='xor');loads=[dict(pc=i[2],instruction=i[-1],visits=visits[i[2]],cycles=costs[i[2]])for i in binding['instructions']if i[-1]in('lda zeropage_stack_ret_lo','ldx zeropage_stack_ret_hi')];assert sum(r['cycles']for r in loads)==87288
(w/'next-opportunity.json').write_text(json.dumps(dict(status='measured opportunity; not implemented',loads=loads,gross_read_cycles=87288,whole_workload_cycles=m['metrics']['cycles'],scope='Current installed R267 actual original225case XOR protocol. Removing reads requires independent live-register/alias/source/call/flag proof; keep both return-cell writes and actual FP/SP and full word values. This budget is not a new improvement claim.'),indent=2)+'\n');print('Next word-return cell load budget',sum(r['cycles']for r in loads),'cycles; unimplemented',flush=True)
