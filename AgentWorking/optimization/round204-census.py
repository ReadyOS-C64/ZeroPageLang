"""Syntactic no-read store census, not an alias/eligibility certificate."""
import collections,json,re,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
base=Path('build/opt-after/round203');tasks=[(s,r['artifact'])for s,r in json.loads((base/'corpus-after.json').read_text()).items()]
tasks +=[(r['source'],r['after'])for r in json.loads((base/'production-profile-emissions.json').read_text())['rows']]
for group in ('byte-production/byte-builds.json','byte-canonical/comparison-builds.json'):tasks +=[(r['source'],r['artifact'])for r in json.loads((base/group).read_text())]
rows=[]
for source,artifact in tasks:
 text=Path(artifact+'.asm').read_text();lines=text.splitlines();allocs={m[1]:1 if m[2]=='byte'else 2 for m in re.finditer(r'(?m)^(\w+):\n\s+\.(byte|word) 0\s*$',text)}
 for i,line in enumerate(lines):
  if not(m:=re.fullmatch(r'\s*; zeropage_inline_begin function=(\w+)',line)):continue
  owner=m[1]
  for label,width in allocs.items():
   if not label.startswith(owner+'_'):continue
   references=[(j,t.strip())for j,t in enumerate(lines)if t.strip()and not t.lstrip().startswith(';')and t.strip()!=label+':'and re.search(r'(?<!\w)'+re.escape(label)+r'(?!\w)',t)]
   stores=[(j,t)for j,t in references if re.fullmatch(r'sta '+re.escape(label),t)or width==2 and re.fullmatch(r'stx '+re.escape(label)+r'\+1',t)]
   if len(stores)!=width or stores!=references or any(j>=i for j,t in stores):continue
   if width==2 and(stores[1][0]!=stores[0][0]+1 or not stores[1][1].startswith('stx')):continue
   rows.append(dict(source=source,artifact=artifact,owner=owner,label=label,width=width,stores=stores,inline_begin=i,near_entry=i-stores[-1][0]))
report=dict(artifacts=len(tasks),candidate_allocations=len(rows),candidate_storage_bytes=sum(r['width']for r in rows),source_programs=len({r['source']for r in rows}),rows=rows,method='Standalone one/two-byte allocation, matching owner prefix and one adjacent STA or STA/STX packet, with no other symbolic token use. No typed/global numeric/indirect/control/policy proof.',sha256={str(Path(__file__)):digest(__file__)})
Path('build/opt-after/round204/census.json').write_text(json.dumps(report,indent=2)+'\n');print({k:v for k,v in report.items()if k not in('rows','sha256')})
for source,n in collections.Counter(r['source']for r in rows).most_common(12):print(n,source)
