from pathlib import Path
import json,subprocess,hashlib,os
ROOT=Path.cwd();B=ROOT/'build/local-facts-agent/alias-proof';d=B/'sources';d.mkdir(exist_ok=True);header='pub const zeropage_options=.{.zero_page=.{.profile=.kernal,.allocation=.scalars}};\n'
fixtures={
'public_unknown':header+'''fn worker(location:*u8)u8{var local:u8=7;location.* = 3;return local;}
export fn publicEntry(location:*u8)u8{return worker(location);}
export fn main()void{const p:*u8=@ptrFromInt(0xc100);_=publicEntry(p);}
''',
'cross_base':header+'''fn worker()u8{var value:u8=5;var neighbor:u8=7;const p:*u8=@ptrFromInt(@intFromPtr(&neighbor)-1);p.* = 9;return value;}
export fn main()void{_=worker();}
''',
'bounded_copy':header+'''const Record=struct{bytes:[9]u8};
fn worker()u8{var first=Record{.bytes=[_]u8{1,2,3,4,5,6,7,8,9}};var second=first;var local:u8=7;return local+second.bytes[0];}
export fn main()void{_=worker();}
''',
'literal_wrap':header+'''fn worker()u16{var local:u16=0x1234;const p:*u16=@ptrFromInt(0xffff);return p.*^local;}
export fn main()void{_=worker();}
'''}
for n,s in fixtures.items():(d/(n+'.zp64')).write_text(s)
sources=[('core_default',ROOT/'tests/fixtures/emu/lang/pass/integration/tictactoe_core.zp64'),('core_scalars',ROOT/'tests/fixtures/emu/lang/pass/optimization_reference/scalars_tictactoe_core.zp64'),('core_scratch',ROOT/'tests/fixtures/emu/lang/pass/optimization_reference/zero_page_tictactoe_core.zp64')]+[(n,d/(n+'.zp64'))for n in fixtures]
sha=lambda p:hashlib.sha256(Path(p).read_bytes()).hexdigest();pin=ROOT/'build/opt-after/round32/zp64c';assert sha(pin)=='4078433861fd0ceb29e63fe131f824fced1c6ab8144267aba598e5a9cfb0097a';env=os.environ.copy();tool=(ROOT/'../zeropage-tooling/bin/64tass').resolve();env['ZEROPAGE_64TASS']=str(tool);rows=[]
for name,src in sources:
 directory=B/'cases'/name;directory.mkdir(parents=True,exist_ok=True);commands=[];paths=[]
 for role,compiler in [('proof',B/'zp64c-proof'),('pinned',pin)]:
  output=directory/(role+'.prg');argv=[str(compiler),'compile',str(src),'-o',str(output)];r=subprocess.run(argv,cwd=directory,env=env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT);log=directory/(role+'.log');log.write_bytes(r.stdout);assert r.returncode==0,(name,role,r.stdout);commands.append({'argv':argv,'cwd':str(directory),'log':str(log),'exit_code':r.returncode});paths.append(output)
 assert paths[0].read_bytes()==paths[1].read_bytes()
 for ext in ['.asm','.labels']:assert Path(str(paths[0])+ext).read_bytes()==Path(str(paths[1])+ext).read_bytes()
 # Exact BEFORE phase addresses are diagnostics only; canonical source-root
 # proof uses actual storage_model frame identities, never these addresses alone.
 before=directory/'before-zp.prg';argv=[str(tool),'-B','--vice-labels-numeric','-l',str(before)+'.labels','-o',str(before),str(directory/'actual-pre-zp.asm')];r=subprocess.run(argv,stdout=subprocess.PIPE,stderr=subprocess.STDOUT);(directory/'assemble-before.log').write_bytes(r.stdout);assert r.returncode==0,r.stdout
 rows.append({'name':name,'source':str(src),'source_sha256':sha(src),'directory':str(directory),'commands':commands,'exact_final_PRG_ASM_labels_identity':True,'prg_sha256':sha(paths[0]),'files':{f:{'path':str(directory/f),'sha256':sha(directory/f)}for f in ['typed-static-facts.json','retained-typed-program.json','actual-pre-zp.asm','actual-canonical-model.json','before-zp.prg.labels']}});print(name,'identity green',flush=True)
(B/'case-manifest.json').write_text(json.dumps({'status':'read-only-source-and-phase-proofs','compiler':str(pin),'compiler_sha256':sha(pin),'rows':rows},indent=2)+'\n')
