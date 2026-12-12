"""Bind a Debug rebuild after test-only edits to every measured target image."""
import json,os,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest,snapshot
w=Path('build/opt-after/round198');final_rows=snapshot(w/'host-final.log',[]);out=w/'final-emission';out.mkdir(exist_ok=True);rows=[];files=[Path(__file__),w/'zp64c-after',w/'zp64c-final',w/'host-final.log'];tasks=[]
for source,r in json.loads((w/'corpus-after.json').read_text()).items():tasks.append((source,Path(r['artifact']),final_rows.get(source)))
for group in('calls/zeropage-builds.json','controls-after-builds.json','expressions-after/expression-builds.json','xor-after/xor-builds.json','masked-after/masked-builds.json'):
 for r in json.loads((w/group).read_text()):tasks.append((r['source'],Path(r['artifact']),None))
env=dict(os.environ,ZEROPAGE_64TASS=str(Path('../zeropage-tooling/bin/64tass').resolve()))
for i,(source,original,host_row)in enumerate(tasks):
 new=out/(str(i)+'.prg');log=new.with_suffix('.log')
 if host_row:
  import shutil
  for suffix in('','.asm','.labels','.zpmap.json'):shutil.copy2(host_row['artifact']+suffix,str(new)+suffix)
  log.write_text('Final compiler host runner supplied exact fixture arguments, including dependency sidecars.\n')
 else:
  q=subprocess.run([str(w/'zp64c-final'),'compile',source,'-o',str(new)],capture_output=True,text=True,env=env);log.write_text(q.stdout+q.stderr);assert q.returncode==0,(source,q.stderr)
 for suffix in('','.asm','.labels'):
  old,current=Path(str(original)+suffix),Path(str(new)+suffix);assert old.read_bytes()==current.read_bytes(),(source,suffix);files.extend([old,current])
 oldmap,newmap=Path(str(original)+'.zpmap.json'),Path(str(new)+'.zpmap.json');a,b=[json.loads(p.read_text())for p in(oldmap,newmap)];oldpath=a['prg'].pop('path');newpath=b['prg'].pop('path');assert a==b,(source,'complete map differs beyond output path');files.extend([oldmap,newmap,log]);rows.append(dict(source=source,original=str(original),final=str(new),prg_sha256=digest(new),assembly_equal=True,labels_equal=True,map_equal_except_output_path=True))
assert len(rows)==365
(w/'final-emission.json').write_text(json.dumps(dict(status='green',artifacts=len(rows),compiler_measured_sha256=digest(w/'zp64c-after'),compiler_final_sha256=digest(w/'zp64c-final'),method='Test-only changes update affine dead-output expectations and make the arithmetic selection test consume byte results. The rebuilt Debug compiler regenerates all345 corpus and20 private target images: exact PRG/assembly/labels and complete maps except explicit output path. Final host suite reruns with the rebuilt compiler and supplies all actual dependency-sidecar fixture arguments. Final compiler source implementation is unchanged; measured timing belongs to the first exact binary, installed binary uses this complete emission equivalence.',rows=rows,sha256={str(p):digest(p)for p in files}),indent=2)+'\n');print('365 final emission artifacts exactly equal')
