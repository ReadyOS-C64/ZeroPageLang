"""Audit actual full-source final CLI native executions, including return-PC roles."""
import json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
w=Path('build/opt-after/round249');prior_dir=Path('build/opt-after/round248');binding=json.load(open(w/'binding-proof.json'));assert binding['status']=='green'
rows=[];files=[Path(__file__),w/'native',w/'native.cpp',w/'native-build-evidence.json',w/'binding-proof.json',w/'compiler-build-evidence.json']
for name,prior in [('original',246),('idiomatic',246)]:
 phases={}
 for mode,count in [('renderer',4608),('startup',32),('keys',272),('kernels',741347)]:
  log=w/f'native-{name}-{mode}.log';details=w/f'native-{name}-{mode}.jsonl';r=json.loads(log.read_text());assert r['status']=='green'and r['pairs']==count
  assert r['source_boundaries'][0]==r['source_boundaries'][1]and r['full_parameter_bytes'][0]==r['full_parameter_bytes'][1]and r['real_jsrs'][0]==r['real_jsrs'][1]and r['validated_return_payload_bytes']==[2*v for v in r['real_jsrs']]
  cases=[json.loads(s)for s in details.read_text().splitlines()];assert len(cases)==(r['regressions'] if mode=='kernels'else count)
  if cases and mode!='kernels':assert sum(c['before']for c in cases)==r['cycles'][0]and sum(c['after']for c in cases)==r['cycles'][1]and all(c['delta']==c['after']-c['before'] for c in cases)
  if mode=='renderer':
   history=Path(f'build/opt-after/round{prior}/native-{name}-renderer.jsonl');old=[json.loads(s)for s in history.read_text().splitlines()];assert len(old)==4608
   for a,b in zip(old,cases,strict=True):assert (a['case'],a['args'][1],a['p'],a['sp'],a['after'])==(b['case'],b['args'][1],b['p'],b['sp'],b['before'])
   files.append(history);assert r['independent_board_oracles']==[4608,4608];r['percent_fewer_cycles']=100*(1-r['cycles'][1]/r['cycles'][0])
  if mode=='renderer':
   valid=[c for c in cases if c['args'][1]<9 and all(v<3 for v in c['board'])];assert len(valid)==54;vc=[sum(c[k]for c in valid)for k in('before','after')];r['valid_game_samples']=dict(cases=54,cycles=vc,percent_fewer_cycles=100*(1-vc[1]/vc[0]),improved=sum(c['delta']<0 for c in valid),regressions=sum(c['delta']>0 for c in valid),method='Existing54renderer samples with all Cell bytes0..2 and cursor0..8; retain complete4608sample byte-domain cohort separately. This is a labeled subset, not an extra/fresh timing run or all legal Board states.')
  if mode=='startup':assert len({(c['before'],c['after'])for c in cases})==1;r['cycles_per_case']=[r['cycles'][i]//32 for i in range(2)];r['percent_fewer_cycles']=100*(1-r['cycles'][1]/r['cycles'][0])
  if mode=='keys':
   assert r['observed_source_masks']==[2147483647]*2 and r['independent_board_oracles']==[759]*2
   for c in cases:assert c['rom_events']==[v for key in c['commands']for v in ([key,0]if key else[0])]
   r['timing_scope']='Explicit GETIN ROM-stub deterministic environment only; no real interactive C64 timing claim. Key-down events followed by actual release zero.'
  assert r['private_scratch_read_events'][0]==r['private_scratch_read_events'][1]
  phases[mode]=r;files.extend([log,details])
 files.extend([w/f'native-{name}.plan',*[w/'applications'/f'tictactoe_{name}-{phase}.prg'for phase in('before','after')]])
 rows.append(dict(name=name,modes=phases,source_functions=31,observed_source_functions=31))
totals={key:sum(row['modes'][mode][key][0]for row in rows for mode in row['modes'])for key in('source_boundaries','full_parameter_bytes','real_jsrs','validated_return_payload_bytes')};assert totals==dict(source_boundaries=7104448,full_parameter_bytes=21219456,real_jsrs=3558258,validated_return_payload_bytes=7116516)
assert sum(m['pairs']for r in rows for m in r['modes'].values())==1492518
files.extend(Path('third_party/peddle/Peddle')/p for p in('Peddle.cpp','PeddleExec_cpp.h','PeddleDebugger.cpp','PeddleDisassembler.cpp','StrWriter.cpp'));files.extend([Path('third_party/peddle/zeropage_peddle.cpp'),Path('build/opt-after/round237/php-diagnostic.log'),Path('build/opt-after/round237/php-diagnostic.jsonl')])
scratch_totals={key:[sum(row['modes'][mode][key][i]for row in rows for mode in row['modes'])for i in(0,1)]for key in('private_scratch_write_events','private_scratch_value_changes','private_scratch_read_events')}
assert scratch_totals['private_scratch_write_events'][0]>scratch_totals['private_scratch_write_events'][1]
assert scratch_totals['private_scratch_read_events'][0]==scratch_totals['private_scratch_read_events'][1]>0
assert scratch_totals['private_scratch_value_changes'][0]!=scratch_totals['private_scratch_value_changes'][1]
(w/'native-proof.json').write_text(json.dumps(dict(status='green',total_pairs=1492518,rows=rows,per_phase_totals=totals,private_scratch_totals=scratch_totals,method='Actual complete final normal CLI original source/types/full frames. Exactly two independently bound compiler-argument scratch bytes have separately checked ordered actual read streams (including NMOS dummy reads). Removed private non-idempotent stores counted, never required equal. All other source/ordinary/HW writes, all31source entry/RTS raw AXYP/SP, full real typed formals, own actual return bytes and complete final RAM/oracles match. Source-backed ordinary identifier argument load deletion additionally proves all A/NZ consumers dead; no volatile/dereference/cast read guessed from an owned address. Only two private JSR PCs move-9; own PC+2/high-low payloads checked before serial return-role correspondence. All actual source/Screen/color outputs and callbacks retained. Untouched normal CLI PRGs supply renderer/main/kernel/key timings; raw hardware differences reported, no PRG/RAM saving. All short/regression details and labeled54legal-board/cursor subset retained, key-ROM stub scope separate from actual VICE.',sha256={str(p):sha(p)for p in files}),indent=2)+'\n');print('1492518 actual source-native pairs green; scratch read events exact; intermediate changes reported',scratch_totals,flush=True)
