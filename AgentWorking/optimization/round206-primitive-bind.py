"""Regenerate unchanged DSE kernels; transfer old native evidence only through exact outputs."""
import json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
sys.path.insert(0,'build/opt-after/round201/proof');from bind import assemble
w=Path('build/opt-after/round206/primitive');prior=Path('build/opt-after/round204/primitive');old=json.loads((prior/'proof.json').read_text());files=[Path(__file__),w/'generator.zig',w/'generator.log',prior/'proof.json'];rows=[]
for name,sha in old['sha256'].items():assert digest(name)==sha,name;files.append(Path(name))
for name in('byte','word'):
 for ph,phase in enumerate(('before','after')):
  text=(w/f'{name}-{phase}.asm').read_text();assert text==(prior/f'{name}-{phase}.asm').read_text();asm=assemble(f'{name}-{ph}',text,prior/f'{name}-{ph}.prg',w);files+=asm['files'];files.append(w/f'{name}-{phase}.asm');rows.append(dict(name=name,phase=phase,prior=str(prior/f'{name}-{ph}.prg'),current=str(asm['files'][1]),sha256=digest(asm['files'][1])))
(w/'proof.json').write_text(json.dumps(dict(status='green',fresh_backend_pairs=0,inherited_backend_pairs=old['paired_cases'],bindings=rows,method='Current existing late-parameter API regenerates all four byte/word before/after ASM and independently reassembled PRGs byte-identically to R204. Its131072 native pairs and2 corrupt-publication negatives transfer through those exact kernels and unchanged DSE/alias code. They are not fresh R206 executions, frontend integer-oracle coverage or an all-register/status/SP Cartesian grid. Fresh R206 behavior is supplied separately by source pairs, calibration, compiler/unit/host/VICE gates.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n');print('4 regenerated exact kernels;131072 inherited backend pairs;0 fresh backend pairs')
