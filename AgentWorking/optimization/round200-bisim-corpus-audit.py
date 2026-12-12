"""Independent structural/typed binding for every changed corpus image."""
import json,sys
from pathlib import Path
from audit import bind
sys.path.insert(0,'scripts');from optimization_report import digest
w=Path('build/opt-after/round200');before=json.loads((w/'corpus-before.json').read_text());after=json.loads((w/'corpus-after.json').read_text());changes=json.loads((w/'corpus-changes.json').read_text());rows=[];files=[Path(__file__),w/'bisim/audit.py'];errors=[]
for i,source in enumerate(changes):
 images=[Path(d[source]['artifact'])for d in(before,after)];name='corpus-'+Path(source).stem
 try:r,more=bind(name,Path(source),images,w/'bisim',entry='zeropage_entry');rows.append(dict(source=source,certificate=str(w/'bisim'/(name+'-certificate.json')),erased_functions=[p['name']for p in r['plans']],instruction_pairs=len(r['pairs']),source_events=len(r['events'])));files+=more;print(source,'structural/typed bound',len(r['plans']),flush=True)
 except Exception as error:
  import traceback;traceback.print_exc()
  errors.append(dict(source=source,type=type(error).__name__,message=str(error)));print(source,'pending',type(error).__name__,str(error),flush=True)
(w/'bisim/corpus-audit.json').write_text(json.dumps(dict(status='green'if not errors else'incomplete',bound=len(rows),rows=rows,pending=errors,method='Exact whole-program inline edits, closed CFG/private static source types, nested logical inline contexts, unchanged static frames and real byte source-publication bindings. This does not replace the remaining per-instruction dynamic proof for corpus contexts.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n')
