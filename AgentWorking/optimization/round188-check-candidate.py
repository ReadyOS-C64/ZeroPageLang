import sys,json
from pathlib import Path
sys.path.insert(0,'scripts');sys.path.insert(0,'build/opt-after/round188')
from contracts import verify
old='build/opt-after/round187/calls/artifacts/zeropage-static/leaf/workload.prg'
print(json.dumps(verify(old,'build/opt-after/round188/candidate2.prg',source=Path('examples/benchmarks/calls/leaf_static.zp64')),indent=2))
