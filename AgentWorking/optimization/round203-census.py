"""Assembly-only census of one-byte copies before inline entries; not an eligibility proof."""
import collections,json,re,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
base=Path('build/opt-after/round202');rows=[]
tasks=[(s,r['artifact'])for s,r in json.loads((base/'corpus-after.json').read_text()).items()]
for build in('calls/zeropage-builds.json','controls-after-builds.json','expressions-after/expression-builds.json','xor-after/xor-builds.json','masked-after/masked-builds.json'):
 tasks +=[(r['source'],r['artifact'])for r in json.loads((base/build).read_text())]
for source,artifact in tasks:
 text=Path(artifact+'.asm').read_text();ls=text.splitlines();one=set(re.findall(r'(?m)^(\w+):\n\s+\.byte 0\s*$',text))
 for i,line in enumerate(ls):
  if not(m:=re.fullmatch(r'\s*; zeropage_inline_begin function=(\w+)',line)):continue
  owner=m[1]
  for j in range(max(0,i-20),i):
   if not(s:=re.fullmatch(r'\s*sta ('+re.escape(owner)+r'_\w+)\s*',ls[j]))or s[1]not in one:continue
   prior=ls[max(0,j-2):j];rows.append(dict(source=source,artifact=artifact,owner=owner,formal=s[1],line=j,near_entry=i-j,prior=prior))
report=dict(artifacts=len(tasks),sites=len(rows),source_programs=len({r['source']for r in rows}),rows=rows,method='Standalone assembly .byte0 and STA near inline entry only. No typed semantic/alias/control claim.',sha256={str(Path(__file__)):digest(__file__)})
Path('build/opt-after/round203/census.json').write_text(json.dumps(report,indent=2)+'\n');print('sites',len(rows),'programs',report['source_programs']);print(collections.Counter(r['source']for r in rows).most_common(15))
for r in rows[:15]:print(r['source'],r['formal'],r['prior'])
