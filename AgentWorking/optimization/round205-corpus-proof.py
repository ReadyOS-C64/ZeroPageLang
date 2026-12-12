"""Independent exact edits/data geometry and host assertions for every changed fixture."""
import json,re,subprocess,sys
from pathlib import Path
sys.path.insert(0,'build/opt-after/round205/proof');from run import bind
sys.path.insert(0,'scripts');from optimization_report import digest
w=Path('build/opt-after/round205');out=w/'corpus-proof';out.mkdir(exist_ok=True);source=out/'compare.cpp';raw=(w/'proof/compare.cpp').read_text()
needle='  for(unsigned seed=0;seed<65536;++seed)if(!run(seed,1,0,0,0))return 5;';assert raw.count(needle)==1
raw=raw.replace(needle,'''  if(mode==0){for(unsigned seed=0;seed<16;++seed)for(unsigned count=0;count<4;++count)if(!run(seed*4369,count,0,0,0))return 5;}
  else {'''+needle).replace('if(!run(seed,count,0,0,0))return 5;\n }','if(!run(seed,count,0,0,0))return 5;}\n }')
needle=' bool corrupt=argc>4;';assert raw.count(needle)==1
raw=raw.replace(needle,''' struct Hook{unsigned kind,first,second;};std::map<unsigned,Hook>hooksA,hooksB;unsigned hookCount;if(!(in>>hookCount))return 4;for(unsigned i=0;i<hookCount;++i){unsigned a,b;Hook h;if(!(in>>a>>b>>h.kind>>h.first>>h.second))return 4;hooksA[a]=hooksB[b]=h;}
'''+needle)
needle='  for(unsigned guard=0;';assert raw.count(needle)==1;raw=raw.replace(needle,'  std::map<unsigned,unsigned>hits;\n'+needle)
needle='   std::vector<std::pair<unsigned,unsigned>>expectA,expectB;';assert raw.count(needle)==1
raw=raw.replace(needle,'''   if(s.group<0&&a.memory[s.a]==0x20){unsigned at=a.memory[s.a+1]|unsigned(a.memory[s.a+2])<<8,bt=b.memory[s.b+1]|unsigned(b.memory[s.b+2])<<8;auto h=hooksA.find(at);if(h!=hooksA.end()){
    auto other=hooksB.find(bt);if(other==hooksB.end()||h->second.kind!=other->second.kind||h->second.first!=other->second.first||h->second.second!=other->second.second)return false;auto v=h->second;
    if(v.kind==1&&(a.reg.a!=v.first||b.reg.a!=v.first))return false;
    if(v.kind==2&&((a.reg.a|unsigned(a.reg.x)<<8)!=v.first||(b.reg.a|unsigned(b.reg.x)<<8)!=v.first))return false;
    if(v.kind==3)++hits[v.first];
    if(v.kind==4&&hits[v.first]!=v.second)return false;
    if(v.kind==5&&((a.memory[v.first]|unsigned(a.memory[(v.first+1)&65535])<<8)!=v.second||(b.memory[v.first]|unsigned(b.memory[(v.first+1)&65535])<<8)!=v.second))return false;
    if(v.kind<1||v.kind>6)return false;
    a.setPc(s.a+3);b.setPc(s.b+3);continue;
   }}
'''+needle)
source.write_text(raw);engine=out/'compare';q=subprocess.run(['/usr/bin/clang++','-O3','-std=c++20','-DNDEBUG','-Ithird_party/peddle',str(source),*[str(Path('third_party/peddle/Peddle')/n)for n in('Peddle.cpp','PeddleDebugger.cpp','PeddleDisassembler.cpp','StrWriter.cpp')],'-o',str(engine)],capture_output=True,text=True);log=out/'build.log';log.write_text(q.stdout+q.stderr);q.check_returncode();files=[Path(__file__),source,engine,log];before=json.loads((w/'production/corpus-before.json').read_text());after=json.loads((w/'production/corpus-after.json').read_text());rows=[]
for name,r in json.loads((w/'production/corpus-changes.json').read_text()).items():
 folder=out/Path(name).stem;folder.mkdir(exist_ok=True);images=[Path(m[name]['artifact'])for m in(before,after)];texts=[Path(str(p)+'.asm').read_text()for p in images];plan,report,asm=bind(texts,images,folder,'main',0);hooks=[];native=Path(name).stem in ('leaf_static','nested_static','arrays')
 for symbol,address in (asm[0]['labels'].items()if native else []):
  if not symbol.startswith('zeropage_test6502_'):continue
  other=asm[1]['labels'][symbol]
  if m:=re.fullmatch(r'zeropage_test6502_expect_equal_(u8|i8|bool|u16)_\w+_([0-9a-fA-F]+)',symbol):kind=2 if m[1]=='u16'else 1;first=int(m[2],16);second=0
  elif m:=re.fullmatch(r'zeropage_test6502_hit_([0-9a-fA-F]+)',symbol):kind=3;first=int(m[1],16);second=0
  elif m:=re.fullmatch(r'zeropage_test6502_expect_hit_count_([0-9a-fA-F]+)_([0-9a-fA-F]+)',symbol):kind=4;first=int(m[1],16);second=int(m[2],16)
  elif m:=re.fullmatch(r'zeropage_test6502_expect_mem_u16_([0-9a-fA-F]+)_([0-9a-fA-F]+)_([0-9a-fA-F]+)',symbol):kind=5;first=int(m[2],16);second=int(m[3],16)
  elif symbol=='zeropage_test6502_pass':kind=6;first=second=0
  else:raise AssertionError(('unsupported assertion hook',symbol))
  hooks.append([address,other,kind,first,second])
 plan.write_text(plan.read_text()+str(len(hooks))+'\n'+''.join(' '.join(map(str,h))+'\n'for h in hooks));native=Path(name).stem in ('leaf_static','nested_static','arrays');observed=None
 if native:
  q=subprocess.run([str(engine),*map(str,images),str(plan)],capture_output=True,text=True);log=folder/'run.log';log.write_text(q.stdout+q.stderr);q.check_returncode();observed=json.loads(q.stdout);assert observed['pairs']==64;files.append(log)
 rows.append(dict(source=name,observed=observed,certificate=str(report),assertion_hooks=len(hooks),native_coupled_replay=native));files.extend([plan,report,Path(name)])
 for s in asm:files+=s['files']
 print(name,observed,flush=True)
(out/'proof.json').write_text(json.dumps(dict(status='green',rows=rows,context_pairs=sum(r['observed']['pairs']for r in rows if r['observed']),static_certificates=len(rows),native_fixture_programs=sum(r['native_coupled_replay']for r in rows),method='Independent exact commutation and ordinary byte facts for all seven changed corpus fixtures. Three plain scalar/array fixtures additionally replay64 D-clear incoming CPU contexts each (192 total); these are fixed-fixture contexts, not distinct source inputs. Exact raw CPU at all retained instructions/group ends, source publication/logical-boundary text retained, strict unaltered data/HW journals and group operand identity checks, all mapped/external RAM. Actual equality/memory/hit assertion call arguments are independently validated under the test6502 host interception contract; pass is a void hook followed by normal root returns. Four broader relocation-sensitive fixtures have static certificates plus full host and independent golden/opcode/page proofs; no complete raw-instruction coupled replay is claimed for them. Rejected exploratory replay logs are not positive evidence. Separate seven opcode/host replays reproduce actual harness termination/cycles/interceptions',sha256={str(p):digest(p)for p in files}),indent=2)+'\n')
