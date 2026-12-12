"""Fresh current normal application images and their complete original renderer domain."""
import json,subprocess,os,hashlib,collections
from pathlib import Path
w=Path('build/opt-after/round270');sha=lambda p:hashlib.sha256(Path(p).read_bytes()).hexdigest();rows=[]
prior=json.load(open('build/opt-after/round270/binding-proof.json'))['rows'];s=Path('build/opt-after/round266/native.cpp').read_text().replace('if(!(plan>>n)||n!=2)return 4;','if(!(plan>>n)||n>8)return 4;');s=s.replace('unsigned status(unsigned bits)','std::array<uint64_t,65536> visits{},costs{};\nunsigned status(unsigned bits)');s=s.replace('   ++steps;','   ++visits[a.pc];costs[a.pc]+=a.clock-clockA;\n   ++steps;');s=s.replace(' std::fprintf(stderr,"actual moved packet events', ' for(unsigned at=0;at<65536;++at)if(visits[at])std::fprintf(stderr,"profile %u %llu %llu\\n",at,(unsigned long long)visits[at],(unsigned long long)costs[at]);\n std::fprintf(stderr,"actual moved packet events');cpp=w/'profile-current.cpp';cpp.write_text(s);binary=w/'profile-current';cmd=['/usr/bin/clang++','-std=c++20','-O2','-Ithird_party/peddle',str(cpp),*[str(p)for p in sorted(Path('third_party/peddle/Peddle').glob('*.cpp'))],'-o',str(binary)];p=subprocess.run(cmd,capture_output=True,text=True);(w/'profile-build.log').write_text(p.stdout+p.stderr);p.check_returncode()
for old in prior:
 name=old['name'];folder=w/name;folder.mkdir(exist_ok=True);image=folder/'current.prg';q=subprocess.run(['zig-out/bin/zp64c','compile',old['source'],'-o',str(image)],capture_output=True,text=True,env=dict(os.environ,ZEROPAGE_64TASS=str(Path('../zeropage-tooling/bin/64tass').resolve())));(folder/'compile.log').write_text(q.stdout+q.stderr);q.check_returncode();assert sha(old['source'])==old['source_sha256'];assert image.read_bytes()==Path(old['normal_images'][1]).read_bytes()
 instructions=[(i,b,b,n,owner,text)for i,a,b,n,owner,text in old['instructions']];functions=old['functions'];objects=old['objects'];names=[f['name']for f in functions];roles=[names.index(n)for n in['main','drawBoard','pixelOffset','glyphFilled','glyphColor','moveCursor','firstPreferredEmpty','drawCell']]
 labs={}
 for line in Path(str(image)+'.labels').read_text().splitlines():
  fields=line.split()
  if len(fields)==3 and fields[0]=='al':labs[fields[2].removeprefix('.')]=int(fields[1],16)
 lines=[str(len(instructions)),*[f'{i} {a} {b} {n} {own}'for i,a,b,n,own,text in instructions],str(len(objects)),*[f'{b} {b} {n}'for a,b,n in objects],str(len(functions))]
 for f in functions:lines += [f'{f["entry"][1]} {f["entry"][1]} {f["result"]} {len(f["params"])}',*[f'{b} {b} {n}'for a,b,n in f['params']]]
 lines+=[' '.join(map(str,roles))]
 for label in ['zeropage_regional_inline_drawCell_glyphFilled_entry','zeropage_regional_inline_drawCell_glyphFilled_done']:lines += [f'{labs[label]} {labs[label]}']
 lines += ['0'];plan=folder/'plan';plan.write_text('\n'.join(lines)+'\n');log=folder/'profile.log'
 with log.open('w')as f:q=subprocess.run([str(binary),str(image),str(image),str(plan),'renderer'],stdout=f,stderr=f)
 q.check_returncode();records=log.read_text().splitlines();metrics=json.loads(next(l for l in records if l.startswith('{')));assert metrics['pairs']==4608 and metrics['cycles'][0]==metrics['cycles'][1];profile={int(t[1]):(int(t[2]),int(t[3]))for l in records if(t:=l.split())and t[0]=='profile'};text_at={b:text for i,a,b,n,owner,text in instructions};metadata=json.load(open(str(image)+'.zpmap.json'));code=[s for s in metadata['sections']if s['kind']=='code'and s['start']is not None];owners=collections.Counter();detail=[]
 for pc,(n,cy)in profile.items():
  owner=next((s['owner']for s in code if s['start']<=pc<s['end']),'external');owners[owner]+=cy;detail.append(dict(pc=pc,instruction=text_at.get(pc,'external'),visits=n,cycles=cy,owner=owner))
 detail.sort(key=lambda r:-r['cycles']);assert sum(r['cycles']for r in detail)==metrics['cycles'][0]+12*4608
 rows.append(dict(name=name,source=old['source'],source_sha256=sha(old['source']),current_image=str(image),current_image_sha256=sha(image),frozen_identical_reference=old['normal_images'][1],metrics=metrics,owner_cycles=dict(owners.most_common()),profile=detail));print(name,metrics['cycles'],owners.most_common(4),flush=True)
(w/'current-profiles.json').write_text(json.dumps(dict(status='green',installed_compiler_sha256=sha('zig-out/bin/zp64c'),rows=rows,method='Fresh current normal CLI app images exact accepted R270 native output, all original4608renderer cases/app, raw CPU/source/params/calls/returns/reads/writes/HW/independent board oracle checked against identical actual current images. Profile costs include real external caller12cycles/case; target timings exclude it. Profiling only; current R270 target gains are recorded separately.'),indent=2)+'\n')
