"""Keep original twenty profiles bound; reuse timing only through exact target outputs."""
import json,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
w=Path('build/opt-after/round203');base=Path('build/opt-after/round202');rows=[];files=[Path(__file__),w/'zp64c-prototype']
for name in('calls/zeropage-builds.json','controls-after-builds.json','expressions-after/expression-builds.json','xor-after/xor-builds.json','masked-after/masked-builds.json'):
 for old in json.loads((base/name).read_text()):
  source=old['source'];before=Path(old['artifact']);after=w/'original-profiles'/old['compiler']/old['workload']/'workload.prg';after.parent.mkdir(parents=True,exist_ok=True);q=subprocess.run([str(w/'zp64c-prototype'),'compile',source,'-o',str(after)],capture_output=True,text=True);after.with_suffix('.compile.log').write_text(q.stdout+q.stderr);q.check_returncode()
  for ext in('','.asm','.labels'):assert Path(str(before)+ext).read_bytes()==Path(str(after)+ext).read_bytes(),(source,ext);files.extend(Path(str(im)+ext)for im in(before,after))
  maps=[json.loads(Path(str(im)+'.zpmap.json').read_text())for im in(before,after)]
  for m in maps:m['prg'].pop('path')
  assert maps[0]==maps[1];files.extend(Path(str(im)+'.zpmap.json')for im in(before,after));rows.append(dict(source=source,before=str(before),after=str(after),prg_sha256=digest(after),source_sha256=digest(source)))
assert len(rows)==20
(w/'original-profile-emissions.json').write_text(json.dumps(dict(status='green',profiles=20,rows=rows,fresh_timing_calls=0,method='All original20 profiles are exact PRG/ASM/labels and maps except output path. Frozen R202 size/timing/memory transfers; zero fresh native measurements claimed for these unchanged images.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n');print('20 original profiles exact; R202 metrics retained')
