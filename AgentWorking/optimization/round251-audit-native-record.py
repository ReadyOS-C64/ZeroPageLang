"""Audit actual final normal CLI native source/inline/SP/HW executions."""
import json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
w=Path('build/opt-after/round251');rows=[];files=[Path(__file__),w/'native',w/'native.cpp',w/'native-build-evidence.json',w/'binding-proof.json',w/'compiler-build-evidence.json',w/'native-run.py'];counts={'renderer':4608,'startup':32,'keys':272,'kernels':741347}
for name in('original','idiomatic'):
 phases={}
 for mode,count in counts.items():
  log=w/f'native-{name}-{mode}.log';details=w/f'native-{name}-{mode}.jsonl';r=json.loads(log.read_text());inline=w/f'native-{name}-{mode}-inline.json';e=json.loads(inline.read_text());assert r['status']=='green'and r['pairs']==count and r['regressions']==0
  assert r['source_boundaries'][0]==r['source_boundaries'][1]and r['full_parameter_bytes'][0]==r['full_parameter_bytes'][1];assert r['real_jsrs'][0]-r['real_jsrs'][1]==e['inline_entries']==e['inline_exits'];assert r['validated_return_payload_bytes']==[2*x for x in r['real_jsrs']];assert e['removed_return_payload_writes']==2*e['inline_entries']
  assert e['physical_source_cuts_before']==r['source_boundaries'][0]and e['physical_source_cuts_after']+2*e['inline_entries']==r['source_boundaries'][1];assert all(r[k]==[0,0]for k in('private_scratch_write_events','private_scratch_value_changes','private_scratch_read_events'))
  cs=[json.loads(s)for s in details.read_text().splitlines()];assert len(cs)==(0 if mode=='kernels'else count)
  if cs:assert sum(c['before']for c in cs)==r['cycles'][0]and sum(c['after']for c in cs)==r['cycles'][1]and all(c['delta']==c['after']-c['before']for c in cs)
  r['percent_fewer_cycles']=100*(1-r['cycles'][1]/r['cycles'][0]);r['inline']=e
  if mode=='renderer':
   history=Path(f'build/opt-after/round250/native-{name}-renderer.jsonl');old=[json.loads(s)for s in history.read_text().splitlines()]
   for a,b in zip(old,cs,strict=True):assert(a['case'],a['args'],a['board'],a['p'],a['sp'],a['after'])==(b['case'],b['args'],b['board'],b['p'],b['sp'],b['before'])
   files.append(history);assert r['independent_board_oracles']==[4608]*2 and e['inline_entries']==4608*81 and r['actual_raw_hardware_byte_differences']==4608
   valid=[c for c in cs if c['args'][1]<9 and all(v<3 for v in c['board'])];assert len(valid)==54;vc=[sum(c[k]for c in valid)for k in('before','after')];r['valid_game_samples']=dict(cases=54,cycles=vc,percent_fewer_cycles=100*(1-vc[1]/vc[0]),method='Existing54legal Cell/cursor samples within4608cohort, not extra runs or all legal states.');r['cycles_saved_per_board_range']=[-max(c['delta']for c in cs),-min(c['delta']for c in cs)]
  else:assert r['actual_raw_hardware_byte_differences']==0
  if mode=='startup':assert len({(c['before'],c['after'])for c in cs})==1;r['cycles_per_case']=[v//32 for v in r['cycles']]
  if mode=='keys':
   assert r['observed_source_masks']==[2147483647]*2 and r['independent_board_oracles']==[759]*2
   for c in cs:assert c['rom_events']==[v for key in c['commands']for v in([key,0]if key else[0])]
   r['timing_scope']='Explicit GETIN ROM-stub key/release environment only, not real-C64 elapsed gameplay.'
  if mode=='kernels':assert e['inline_entries']==0 and r['cycles'][0]==r['cycles'][1]
  phases[mode]=r;files.extend([log,details,inline,w/f'native-{name}-{mode}-diagnostics.log'])
 rows.append(dict(name=name,modes=phases,source_functions=31,observed_source_functions=31));files.extend([w/f'native-{name}.plan',*[w/'applications'/f'tictactoe_{name}-{phase}.prg'for phase in('before','after')]])
per_phase={k:[sum(m[k][i]for r in rows for m in r['modes'].values())for i in(0,1)]for k in('source_boundaries','full_parameter_bytes','real_jsrs','validated_return_payload_bytes')}
assert per_phase==dict(source_boundaries=[7104448,7104448],full_parameter_bytes=[21219456,21219456],real_jsrs=[3558258,2683620],validated_return_payload_bytes=[7116516,5367240])
inlines=sum(m['inline']['inline_entries']for r in rows for m in r['modes'].values());assert inlines==874638;physical=[sum(m['inline']['physical_source_cuts_'+p]for r in rows for m in r['modes'].values())for p in('before','after')];assert physical==[7104448,5355172]
assert [r['modes']['renderer']['cycles']for r in rows]==[[137971182,133408346],[138663452,134713742]]
files.extend([Path('third_party/peddle/zeropage_peddle.cpp'),*[Path('third_party/peddle/Peddle')/p for p in('Peddle.cpp','PeddleExec_cpp.h','PeddleDebugger.cpp','PeddleDisassembler.cpp','StrWriter.cpp')]])
(w/'native-proof.json').write_text(json.dumps(dict(status='green',total_pairs=sum(counts.values())*2,rows=rows,per_phase_totals=per_phase,actual_inline_entries=inlines,actual_inline_exits=inlines,physical_source_boundaries=physical,removed_validated_return_write_events=2*inlines,method='Fresh actual final normal CLI whole-source executions. Both actual physical and actual native inline entry/join PCs observed; every source cut records real AXYP/SP and complete typed parameter RAM. Remaining source cuts raw-SP exact. Selected real-call SP is paired actual precallSP-2; inline SP is actual precallSP at both native cuts. Paired full actual precall CPU/SP EXACT. No CPU/state snapshot synthesized or repaired. All remaining actual JSR targets/order/SP/raw return PCs and all other ordinary/HW writes exact. Only the two actual PC+2/SP-validated selected JSR return writes disappear per inline. Comparison-only filtered HW shadow NEVER supplies machine reads; final raw HW differences must have that exact original last removed-write producer, every retained raw hardware write/value still checked. All actual typed helper read events, full final ordinary RAM/visible oracles/raw outer CPU/peaks exact. Kernels still execute unchanged original normal helper entries with full wide input domains. Prototypes/altered fault images are separate and never fresh normal benchmark counts. No PRG/RAM/stack-peak saving or competitor parity claim.',sha256={str(p):sha(p)for p in files}),indent=2)+'\n');print('1492518 final normal source-native pairs green;874638real inline entries/exits;1749276validated return writes removed; full actual SP/typed/CPU/read/RAM/HW proof',flush=True)
