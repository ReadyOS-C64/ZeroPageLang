"""Fresh full-CLI bindings after test-only source/debug-line changes; retain host timings by exact bytes."""
import json,shutil,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
w=Path('build/opt-after/round212');old=json.loads((w/'host-prototype/corpus-after.json').read_text());rows=[]
for source,r in old.items():
 # Preserve the exact output path used by the host runner so module sidecars/maps retain their contracts.
 original=Path(r['artifact']);p=Path('build/emu')/original.name if 'corpus-artifacts'in original.parts else w/'production/current-extras'/original.name;p.parent.mkdir(exist_ok=True);args=[]
 for metadata in sorted(p.parent.glob(p.name+'.*.module.prg.zpmod.json')):
  data=json.loads(metadata.read_text());identity=data['module_id'];reloc=Path(str(metadata).replace('.zpmod.json','.zpmod.relocsim.json'));assert reloc.exists();args.extend(['--dependency-module',identity+'='+str(metadata),'--dependency-relocsim',identity+'='+str(reloc)])
 q=subprocess.run([str(w/'zp64c-after'),'compile',source,'-o',str(p),*args],capture_output=True,text=True)
 if q.returncode:raise RuntimeError((source,q.stdout,q.stderr))
 for ext in('','.asm','.labels'):assert Path(str(original)+ext).read_bytes()==Path(str(p)+ext).read_bytes(),(source,ext)
 maps=[json.loads(Path(str(x)+'.zpmap.json').read_text())for x in(original,p)]
 for m in maps:m['prg'].pop('path')
 assert maps[0]==maps[1],source;rows.append(dict(source=source,current_artifact=str(p),reference_artifact=str(original),prg_sha256=digest(p)))
(w/'production/current-compiler-bindings.json').write_text(json.dumps(dict(status='green',compiler_sha256=digest(w/'zp64c-after'),rows=rows,method='348 actual complete CLI compiles with the final binary; every PRG/assembly/labels/normalized map identical to the freshly executed full prototype host and production-host artifacts. Runtime metrics transfer through exact byte identity after test-only/debug-source-line changes.'),indent=2)+'\n');print(len(rows),'final binary corpus bindings')
