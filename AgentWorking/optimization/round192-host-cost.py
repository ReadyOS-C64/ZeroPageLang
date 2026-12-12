import json,statistics,subprocess,sys,time
from pathlib import Path
if not __debug__:raise SystemExit('Verification requires assertions')
sys.path.insert(0,'scripts')
from optimization_report import digest
w=Path('build/opt-after/round192');out=w/'host-cost-current';out.mkdir(exist_ok=True);sources=[f'examples/benchmarks/calls/{name}_static.zp64'for name in('branch','leaf','nested')]+['tests/fixtures/emu/lang/pass/apps/spreadsheet_engine.zp64','tests/fixtures/emu/lang/pass/integration/tictactoe_core.zp64','tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/nested_stack.zp64']+[f'examples/benchmarks/calls/{name}_stack.zp64'for name in ('branch','leaf','nested')]+['examples/benchmarks/calls/expression_stack.zp64'];rows=[]
for index,source in enumerate(sources):
 values={p:[]for p in('before','after')};rounds=12 if index<3 else 5
 for repeat in range(rounds):
  for phase in(('before','after')if repeat%2==0 else('after','before')):
   compiler=w/('zp64c-'+phase);p=out/(f'{index}-{phase}.asm');begin=time.perf_counter_ns();r=subprocess.run([str(compiler),'asm',source,'-o',str(p)],capture_output=True);elapsed=(time.perf_counter_ns()-begin)/1e6;assert r.returncode==0,(source,phase,r.stderr)
   if repeat>=2:values[phase].append(elapsed)
 row=dict(source=source)
 for phase,samples in values.items():row[phase]=dict(samples_ms=samples,median_ms=statistics.median(samples),minimum_ms=min(samples),maximum_ms=max(samples))
 row['median_percent_change']=(row['after']['median_ms']/row['before']['median_ms']-1)*100;rows.append(row);print(Path(source).stem,round(row['before']['median_ms'],3),'->',round(row['after']['median_ms'],3),'ms median',flush=True)
(w/'host-cost.json').write_text(json.dumps(dict(method='Final Debug compiler subprocess wall time for asm, excluding 64tass. Alternating phase order, two warm-up pairs discarded. Ten measured pairs per small static example and three per larger/stack control; raw dispersion retained. Run alongside a separate native Peddle proof workload. Indicative local timings with alternating phases, not target CPU timing or a statistical guarantee.',rows=rows,sha256={str(p):digest(p)for p in[Path(__file__),w/'zp64c-before',w/'zp64c-after',*[Path(s)for s in sources]]}),indent=2)+'\n')
