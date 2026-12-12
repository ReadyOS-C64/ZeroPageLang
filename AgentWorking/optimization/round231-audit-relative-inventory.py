import json,os,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
w=Path('build/opt-after/round231/relative');shim=Path('src/.r231_relative.zig');frame=Path('src/codegen/tass64/.r231_frame_before.zig');assert not shim.exists()and not frame.exists()
raw=Path('src/cli.zig').read_text()+r'''
pub fn main(init:std.process.Init)!void{
 const a=init.gpa;var diagnostics:std.Io.Writer.Allocating=.init(a);defer diagnostics.deinit();const old=@import("codegen/tass64/.r231_frame_before.zig");const now=@import("codegen/tass64/frame_layout.zig");const path="build/opt-after/round231/relative/control.zp64";const s=try source.load(a,path);defer s.deinit(a);var p=try loadProgram(a,s.path,s.bytes,&diagnostics.writer);defer p.deinit();const f=p.program.findFunction("recurse").?;const before=try old.planFunction(a,p.program,f,.stack);defer before.deinit(a);const after=try now.planFunction(a,p.program,f,.stack);defer after.deinit(a);const json=try std.json.Stringify.valueAlloc(a,.{.source=path,.functions=p.program.functions,.options=p.program.zeropage_options,.before=before,.after=after},.{.whitespace=.indent_2});defer a.free(json);try std.Io.Dir.cwd().writeFile(init.io,.{.sub_path="build/opt-after/round231/relative/program.json",.data=json});
}
''';(w/'inventory.zig').write_text(raw);shim.write_text(raw);frame.write_bytes(Path('build/opt-after/round231/pre-source/frame_layout.zig').read_bytes())
try:
 q=subprocess.run(['../zeropage-tooling/bin/zig','run',str(shim),'--sysroot','/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk','--libc',str(Path('build/opt-after/round137/libc-sdk26.txt').resolve())],capture_output=True,text=True,env=dict(os.environ,DEVELOPER_DIR='/Library/Developer/CommandLineTools'));(w/'inventory.log').write_text(q.stdout+q.stderr);q.check_returncode()
finally:shim.unlink();frame.unlink()
p=json.load(open(w/'program.json'));assert p['before']==p['after'];f=next(f for f in p['functions']if f['name']=='recurse');assert f['params']==[dict(name=n,ty={t:{}})for n,t in [('a','u16'),('b','u16'),('n','u8')]]and f['return_type']=={'u16':{}}and not f['exported'];assert p['after']['byte_size']==15
slots={s['name']:s for s in p['after']['slots']};assert[(slots[n]['offset'],slots[n]['size'])for n in('a','b','n','total')]==[(0,2),(2,2),(4,1),(5,2)]
branch=f['body'][0]['if_stmt'];ident=lambda n:{'value':{'ident':n}};integer=lambda n:{'value':{'int':n}};add=lambda a,b:{'add':{'lhs':a,'rhs':b}};sub=lambda a,b:{'sub':{'lhs':a,'rhs':b}}
assert branch['condition']=={'eq':{'lhs':ident('n'),'rhs':integer(0)}}and not branch['else_body'];body=branch['then_body'];assert len(body)==3 and body[0]['var_decl']==dict(name='total',ty={'u16':{}},init=ident('a'),mutable=True)
assert body[1]['add_assign']==dict(name='total',value=add(add(ident('b'),ident('b')),ident('a')),name_owned=False)and body[2]=={'return_expr':ident('total')}
assert f['body'][1]=={'return_expr':sub(add({'call':dict(target='recurse',args=[ident('a'),ident('b'),sub(ident('n'),integer(1))])},ident('b')),ident('a'))}
files=[Path(__file__),w/'inventory.zig',w/'inventory.log',w/'program.json',w/'control.zp64',Path('build/opt-after/round231/pre-source/frame_layout.zig')]
(w/'inventory-proof.json').write_text(json.dumps(dict(status='green',full_source_frame_identical=True,frame_bytes=15,full_parameter_bytes=5,source_slots=[slots[n]for n in('a','b','n','total')],method='Actual normal CLI loadProgram complete recursive QA source and exact original AST for base accumulation/real recursive call/left-associated add/sub. Full word a/b and byte n; full local total, all frame fields/15B identical saved/current planning. Same original QA source compiled by both ordinary CLIs, no callee injection, narrowed source or assumed fixed FP.',sha256={str(p):sha(p)for p in files}),indent=2)+'\n')
