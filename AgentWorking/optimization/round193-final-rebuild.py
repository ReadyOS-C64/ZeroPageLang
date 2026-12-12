"""Bind final rebuild after test-only edits to every saved target assembly."""
import json,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts')
from optimization_report import digest,input_digest
w=Path('build/opt-after/round193');out=w/'final-rebuild';out.mkdir(exist_ok=True)
compiler=Path('zig-out/bin/zp64c');pairs=[]
for source,row in json.loads((w/'corpus-after.json').read_text()).items():pairs.append((Path(source),Path(row['artifact']+'.asm')))
for rel in ['calls/zeropage-builds.json','controls-after-builds.json','expressions-after/expression-builds.json','xor-after/xor-builds.json','masked-after/masked-builds.json']:
 for row in json.loads((w/rel).read_text()):pairs.append((Path(row['source']),Path(row['artifact']+'.asm')))
for profile in ['public','bounded','word_bounded']:
 for abi in ['static','stack']:pairs.append((Path(f'examples/benchmarks/calls/{profile}_shift_{abi}.zp64'),w/'public'/f'{profile}-{abi}-after.prg.asm'))
for source in sorted((w/'native').glob('*.zp64')):
 asm=source.with_name(source.stem+'-after.prg.asm')
 if asm.exists():pairs.append((source,asm))
for source in sorted((w/'vice').glob('*/workload.zp64')):pairs.append((source,source.with_name('after.prg.asm')))
rows=[];files=[Path(__file__),compiler,w/'zp64c-after']
for i,(source,reference) in enumerate(pairs):
 extra=[]
 for metadata in sorted(Path('build/emu').glob(reference.name.removesuffix('.asm')+'.*.module.prg.zpmod.json')):
  module=json.loads(metadata.read_text());relocs=Path(str(metadata).removesuffix('.json')+'.relocsim.json');extra+=['--dependency-module',module['module_id']+'='+str(metadata),'--dependency-relocsim',module['module_id']+'='+str(relocs)];files.extend([metadata,relocs])
 target=out/f'{i}.asm';q=subprocess.run([str(compiler),'asm',str(source),'-o',str(target),*extra],capture_output=True,text=True);assert q.returncode==0,(source,q.stderr)
 assert target.read_bytes()==reference.read_bytes(),(source,reference)
 rows.append(dict(source=str(source),input_sha256=input_digest(source),reference=str(reference),rebuilt_assembly=str(target),assembly_sha256=digest(target)));files.extend([source,reference,target])
 if (i+1)%100==0:print(i+1,'exact target assemblies',flush=True)
r=dict(status='green',assemblies=len(rows),measured_compiler_sha256=digest(w/'zp64c-after'),final_compiler_sha256=digest(compiler),method='Rebuild after test assertion/finish-helper changes has a distinct Debug executable hash. Actual final compiler asm output is byte-identical to the measured compiler on every345 corpus sources,20 benchmark profiles,6 public ABI sources,generated native after-source variants and3 VICE sources. Proof and timing records retain the measured checkpoint hash; final executable is separately bound by exact target assembly equality, without claiming fresh emulator executions.',rows=rows,sha256={str(p):digest(p)for p in files})
(out/'proof.json').write_text(json.dumps(r,indent=2)+'\n');print(len(rows),'exact final target assemblies',flush=True)
