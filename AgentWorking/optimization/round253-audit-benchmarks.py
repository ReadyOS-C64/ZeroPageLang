"""Read original first-class paired sources; compile both normal compilers, no source rewriting."""
import json,os,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
w=Path('build/opt-after/round253');proof=json.load(open(w/'compiler-build-evidence.json'));assert proof['status']=='green'and sha(w/'zp64c-after')==proof['binary_sha256']
for p,h in proof['sha256'].items():assert sha(p)==h,p
rows=[];files=[Path(__file__),w/'zp64c-before',w/'zp64c-after',w/'compiler-build-evidence.json']
for workload,stem in [('affine_sum','affine_sum_additions'),('mixed_compare','mixed_compare')]:
 sources=[Path('examples/benchmarks/loops')/(stem+'_'+abi+'.zp64')for abi in('static','stack')];normalized=sources[1].read_text().replace('    region frames: c64 at 0xc8f9 size 256;\n    stack in frames zp sp 0xe0 fp 0xe2;\n','').replace('    region frames: c64 at 0xc8ff size 256;\n    stack in frames zp sp 0xe0 fp 0xe2;\n','').replace('callconv(.stack)','callconv(.static)');assert sources[0].read_text()==normalized
 for abi,source in zip(('static','stack'),sources):
  files.append(source);r=dict(workload=workload,abi=abi,source=str(source),source_sha256=sha(source),phases={})
  for phase in('before','after'):
   folder=w/'benchmarks-final'/workload/abi/phase;folder.mkdir(parents=True,exist_ok=True);artifact=folder/'workload.prg';cmd=[str(w/('zp64c-'+phase)),'compile',str(source),'-o',str(artifact)];q=subprocess.run(cmd,capture_output=True,text=True,env=dict(os.environ,ZEROPAGE_64TASS=str(Path('../zeropage-tooling/bin/64tass').resolve())));log=folder/'compile.log';log.write_text(q.stdout+q.stderr);q.check_returncode();r['phases'][phase]=dict(artifact=str(artifact),compiler_sha256=sha(w/('zp64c-'+phase)),prg_bytes=artifact.stat().st_size);files.extend([log,*[Path(str(artifact)+s)for s in('','.asm','.labels','.zpmap.json')]])
  rows.append(r);print(workload,abi,r['phases'],flush=True)
(w/'benchmark-builds.json').write_text(json.dumps(dict(status='green',rows=rows,method='Read-only original matched first-class ABI/arena sources, full declared values/types/four or six real callsites/volatile ports. Old additions pair unchanged since R226. New comparisons use all six relation bits in both operand orders. No source normalization for emission, only equality audit after removing declared ABI/arena differences. Both sources/compilers assemble; all historical baselines retained.',sha256={str(p):sha(p)for p in files}),indent=2)+'\n')
