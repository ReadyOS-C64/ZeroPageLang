"""Real operand faults; no mutated image is performance evidence."""
import json,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from call_calibration_measure import labels;from run_call_calibration import sha
w=Path('build/opt-after/round265');rows=json.load(open(w/'prototype-images.json'))['rows'];row=rows[0];before=Path(row['before']);after=Path(row['after']);raw=after.read_bytes();lab=labels(Path(str(after)+'.labels'));out=w/'adverse';out.mkdir(exist_ok=True);faults=[]
for kind,source,target in [('equal-value-wrong-read','lda drawCell_cell','drawCell_index'),('equal-value-wrong-write','sta drawCell_pixel','glyphFilled_pixel')]:
 i,pc,at,length,text=next(v for v in row['instructions']if v[4]==source);mutant=bytearray(raw);assert length==3;dest=lab[target];mutant[at-0x801+3:at-0x801+5]=dest.to_bytes(2,'little');path=out/(kind+'.prg');path.write_bytes(mutant)
 q=subprocess.run([str(w/'native'),str(before),str(path),row['plan'],'renderer'],capture_output=True,text=True);(out/(kind+'.log')).write_text(q.stdout+q.stderr);assert q.returncode==5 and not q.stdout
 faults.append(dict(name=kind,artifact=str(path),status=q.returncode,diagnostic=q.stderr.strip(),actual_modified_instruction_pc=at,files_sha256=sha(path)));print(kind,q.stderr.strip(),flush=True)
(out/'proof.json').write_text(json.dumps(dict(status='green',rows=faults,method='Actual same-width ordinary data operand faults in the after native image. First all-zero board/cursor can keep raw CPU equal; wrong actual logical read/write events must reject. No source/CPU repair and no faulty timing claim.'),indent=2)+'\n')
