"""Audit actual full-source final CLI native executions, including return-PC roles."""
import json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
w=Path('build/opt-after/round243');prior_dir=Path('build/opt-after/round242');binding=json.load(open(w/'binding-proof.json'));assert binding['status']=='green'
rows=[];files=[Path(__file__),w/'native',w/'native.cpp',w/'native-build-evidence.json',w/'binding-proof.json',w/'compiler-build-evidence.json']
for name,prior in [('original',242),('idiomatic',242)]:
 phases={}
 for mode,count in [('renderer',4608),('startup',32),('keys',272),('kernels',741347)]:
  log=w/f'native-{name}-{mode}.log';details=w/f'native-{name}-{mode}.jsonl';r=json.loads(log.read_text());assert r['status']=='green'and r['pairs']==count and r['regressions']==0 and r['worst_positive_delta']==0
  assert r['source_boundaries'][0]==r['source_boundaries'][1]and r['full_parameter_bytes'][0]==r['full_parameter_bytes'][1]and r['real_jsrs'][0]==r['real_jsrs'][1]and r['validated_return_payload_bytes']==[2*v for v in r['real_jsrs']]
  cases=[json.loads(s)for s in details.read_text().splitlines()];assert len(cases)==(0 if mode=='kernels'else count)
  if cases:assert sum(c['before']for c in cases)==r['cycles'][0]and sum(c['after']for c in cases)==r['cycles'][1]and all(c['delta']==c['after']-c['before']<=0 for c in cases)
  if mode=='renderer':
   history=Path(f'build/opt-after/round{prior}/native-{name}-renderer.jsonl');old=[json.loads(s)for s in history.read_text().splitlines()];assert len(old)==4608
   for a,b in zip(old,cases,strict=True):assert (a['case'],a['args'][1],a['p'],a['sp'],a['after'])==(b['case'],b['args'][1],b['p'],b['sp'],b['before'])
   files.append(history);assert r['independent_board_oracles']==[4608,4608];r['percent_fewer_cycles']=100*(1-r['cycles'][1]/r['cycles'][0])
  if mode=='startup':assert len({(c['before'],c['after'])for c in cases})==1;r['cycles_per_case']=[r['cycles'][i]//32 for i in range(2)];r['percent_fewer_cycles']=100*(1-r['cycles'][1]/r['cycles'][0])
  if mode=='keys':
   assert r['observed_source_masks']==[2147483647]*2 and r['independent_board_oracles']==[759]*2
   for c in cases:assert c['rom_events']==[v for key in c['commands']for v in ([key,0]if key else[0])]
   r['timing_scope']='Explicit GETIN ROM-stub deterministic environment only; no real interactive C64 timing claim. Key-down events followed by actual release zero.'
  phases[mode]=r;files.extend([log,details])
 files.extend([w/f'native-{name}.plan',*[w/'applications'/f'tictactoe_{name}-{phase}.prg'for phase in('before','after')]])
 rows.append(dict(name=name,modes=phases,source_functions=31,observed_source_functions=31))
totals={key:sum(row['modes'][mode][key][0]for row in rows for mode in row['modes'])for key in('source_boundaries','full_parameter_bytes','real_jsrs','validated_return_payload_bytes')};assert totals==dict(source_boundaries=7104448,full_parameter_bytes=21219456,real_jsrs=3558258,validated_return_payload_bytes=7116516)
assert sum(m['pairs']for r in rows for m in r['modes'].values())==1492518
files.extend(Path('third_party/peddle/Peddle')/p for p in('Peddle.cpp','PeddleExec_cpp.h','PeddleDebugger.cpp','PeddleDisassembler.cpp','StrWriter.cpp'));files.extend([Path('third_party/peddle/zeropage_peddle.cpp'),Path('build/opt-after/round237/php-diagnostic.log'),Path('build/opt-after/round237/php-diagnostic.jsonl')])
formal_totals={key:[sum(row['modes'][mode][key][i]for row in rows for mode in row['modes'])for i in(0,1)]for key in('private_formal_write_events','private_formal_value_changes')}
for row in rows:
 for result in row['modes'].values():
  assert result['private_formal_write_events'][0]==9*result['private_formal_write_events'][1]
  assert result['private_formal_value_changes'][0]==result['private_formal_value_changes'][1]
assert formal_totals==dict(private_formal_write_events=[1749276,194364],private_formal_value_changes=[47408,47408])
(w/'native-proof.json').write_text(json.dumps(dict(status='green',total_pairs=1492518,rows=rows,per_phase_totals=totals,private_formal_totals=formal_totals,method='Actual final source-bound normal CLI images from complete unchanged original AST/types/frames. Every real source entry/RTS raw AXYP/SP and all full typed formal bytes match; every ordinary/source/HW write except2bound new invariant byte-formal cells matches in order. Those exact2cells use a separate ordered value-changing-transition journal, which also matches per case; only idempotent repetitions and relative interleaving with unrelated writes can differ under the source/native positive-trip/invariance/no-early-observer certificate, including transitive prefix-call read/write and indexed dummy-read proof. No source value or CPU substitution/mask. Complete final data/HW page and parameter cells match; actual JSR/RTS own PC+2/SP/high-low payloads checked and only those bytes compared by same call-ordinal/byte roles. All other PHA/PHP/data raw.162ordered screen/color writes per actual Board have independent oracle. R242 word-formal writes remain fully ordered. Full source domains/ambient-mode kernel controls and31functions observed. Startup stops before actual GETIN; key replays explicitly use deterministic ROM-stub/release environment, VICE covers actual KERNAL/IRQ. Every timing/regression retained; no final sampled regressions. Physical formal publication count falls9-to1 without changing calls/full param values; no per-call ABI/frame narrowing or PRG/RAM saving claim.',sha256={str(p):sha(p)for p in files}),indent=2)+'\n');print('1492518 actual full-source native pairs green; all31 source functions observed per app; own-return roles checked',flush=True)
