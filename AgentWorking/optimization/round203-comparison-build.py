"""Real source using unchanged corpus comparisons plus signed/bool parameters."""
import json,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
w=Path('build/opt-after/round203');source=Path('tests/fixtures/optimization/readonly_byte_comparisons.zp64')
for phase,compiler,folder in [('before',w/'zp64c-before',w/'byte-baseline'),('after',w/'zp64c-after',w/'byte-canonical')]:
 image=w/'comparison'/phase/'workload.prg';image.parent.mkdir(parents=True,exist_ok=True);q=subprocess.run([str(compiler),'compile',str(source),'-o',str(image)],capture_output=True,text=True);image.with_suffix('.compile.log').write_text(q.stdout+q.stderr);q.check_returncode();row=dict(compiler='zeropage-byte-static',workload='byte_compare',source=str(source.resolve()),source_sha256=digest(source),artifact=str(image.resolve()),compiler_sha256=digest(compiler));(folder/'comparison-builds.json').write_text(json.dumps([row],indent=2)+'\n');print(phase,image.stat().st_size,flush=True)
