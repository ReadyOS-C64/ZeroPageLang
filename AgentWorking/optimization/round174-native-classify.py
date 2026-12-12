import json
from pathlib import Path
n=Path(__file__).parent
for name in('proof','placements-proof','words-proof','locals-proof','contexts-proof'):
 p=n/(name+'.json');r=json.loads(p.read_text());r['fresh_peddle_pairs']=sum(row['observed']['freshly_executed_pairs'] for row in r['rows']);r['identical_image_pairs']=sum(row['observed']['identity_proved_pairs'] for row in r['rows']);assert r['fresh_peddle_pairs']+r['identical_image_pairs']==r['paired_calls']
 r['method']+=' R174 execution scope: only changed images are freshly stepped. Exact byte/symbol/source-plan/protocol identity transfers the retained R173 oracle for unchanged rows; these rows are separately counted, never claimed as new Peddle runs.'
 p.write_text(json.dumps(r,indent=2)+'\n');print(name,r['fresh_peddle_pairs'],r['identical_image_pairs'])
