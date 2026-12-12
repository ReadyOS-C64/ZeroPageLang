import json,hashlib,subprocess,os
from pathlib import Path
w=Path('build/opt-after/round272');sha=lambda p:hashlib.sha256(Path(p).read_bytes()).hexdigest();rows=[];compiler=sha(w/'zp64c-candidate');assert compiler==json.load(open(w/'build-proof.json'))['compiler_sha256']
for i,r in enumerate(json.load(open(w/'discovery.json'))['rows']):
 dest=w/'final-emissions'/str(i)/'workload.prg';dest.parent.mkdir(parents=True,exist_ok=True);q=subprocess.run([str(w/'zp64c-candidate'),'compile',r['source'],'-o',str(dest)],capture_output=True,text=True,env=dict(os.environ,ZEROPAGE_64TASS=str(Path('../zeropage-tooling/bin/64tass').resolve())));Path(str(dest)+'.log').write_text(q.stdout+q.stderr);q.check_returncode()
 for suffix in('','.asm','.labels'):assert Path(r['after']+suffix).read_bytes()==Path(str(dest)+suffix).read_bytes()
 maps=[json.load(open(str(p)+'.zpmap.json'))for p in[r['after'],dest]]
 for m in maps:m['prg'].pop('path')
 assert maps[0]==maps[1];rows.append(dict(r,final_artifact=str(dest),prg_sha256=sha(dest)))
assert compiler==sha(w/'zp64c-candidate');(w/'final-emissions.json').write_text(json.dumps(dict(status='green',compiler_sha256=compiler,rows=rows,exact_fresh_emissions=41,method='Frozen final checked compiler after the two backend-test compositions. All measured PRG/ASM/labels/full normalized maps exactly match earlier candidate outputs. No target proof transferred through compiler hash alone.'),indent=2)+'\n');print('41 final normal CLI emissions exact measured candidate artifacts',flush=True)
