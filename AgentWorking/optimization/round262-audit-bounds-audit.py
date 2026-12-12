"""Audit conservative native enclosures against actual pinned assembler labels."""
import json,re,sys
from pathlib import Path
sys.path.insert(0,'scripts');from call_calibration_measure import labels
w=Path('build/opt-after/round262');text=(w/'complete-layout-diagnostic.log').read_text();assert 'All 1 tests passed.'in text;frames={};objects=[];code=[]
for line in text.splitlines():
 if (match:=re.search(r'\bframe (\d+) (\d+) (\d+) (\d+) (\S+)',line)):
  i,lo,hi,size,owner=match.groups();frames[int(i)]=dict(first=int(lo),end=int(hi),bytes=int(size),owner=owner)
 if line.startswith('object '):
  _,name,frame,offset=line.split();objects.append(dict(name=name,frame=int(frame),offset=int(offset)))
 if line.startswith('code '):
  _,owner,lo,hi=line.split();code.append(dict(owner=owner,first=int(lo),end=int(hi)))
assert len(frames)==121 and len(code)==128
labs=labels(Path('build/opt-after/round261/before.labels'))
for o in objects:
 f=frames[o['frame']];at=labs[o['name']];start=at-o['offset'];assert f['first']<=start and start+f['bytes']<=f['end'],(o,f,start)
m=json.load(open('build/opt-after/round260/applications/spreadsheet-after.prg.zpmap.json'));mapped=[]
for c in code:
 source=next(s for s in m['sections']if s['owner']=='function:'+c['owner']and s['kind']=='code');assert c['first']<=source['start']and source['end']<=c['end'],(c,source);mapped.append(dict(c,actual_start=source['start'],actual_end=source['end']))
record=dict(status='green',frames_with_named_objects=len(frames),named_objects=len(objects),code_sections=len(code),all_named_objects_and_source_code_enclose_actual_64tass_addresses=True,frames=frames,code=mapped,method='Original complete35058Bspreadsheet native output, actual64tass labels and section maps. New native layout facts enclose all actual named-object frames and128source code spans.18other model frames have no named object requiring a physical enclosure; no missing extent is assumed. Source observations remain unproved: native bounds alone grant no rewrite permission.')
(w/'bounds-audit.json').write_text(json.dumps(record,indent=2)+'\n');print('Actual assembler enclosures:',len(frames),'named frames,',len(objects),'objects,',len(code),'sourcecode spans',flush=True)
