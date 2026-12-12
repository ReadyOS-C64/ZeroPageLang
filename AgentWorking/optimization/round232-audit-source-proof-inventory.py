from pathlib import Path
import json,os,subprocess,sys
sys.path.insert(0,'scripts');from run_call_calibration import sha
w=Path('build/opt-after/round232/source-proof');shim=Path('src/.r232_inventory.zig')
raw=Path('src/cli.zig').read_text()+r'''
pub fn main(init:std.process.Init)!void{
 const a=init.gpa;var diagnostics:std.Io.Writer.Allocating=.init(a);defer diagnostics.deinit();
 for([_][]const u8{"static","stack"})|abi|{
  const path=try std.fmt.allocPrint(a,"examples/benchmarks/loops/affine_sum_additions_{s}.zp64",.{abi});defer a.free(path);const src=try source.load(a,path);defer src.deinit(a);var loaded=try loadProgram(a,src.path,src.bytes,&diagnostics.writer);defer loaded.deinit();const p=loaded.program;
  const before=@import("codegen/tass64/.r232_frame_before.zig");const after=@import("codegen/tass64/frame_layout.zig");
  var fb:std.ArrayList(before.FrameLayout)=.empty;defer{for(fb.items)|f|f.deinit(a);fb.deinit(a);}var fa:std.ArrayList(after.FrameLayout)=.empty;defer{for(fa.items)|f|f.deinit(a);fa.deinit(a);}
  for(p.functions)|f|{if(std.mem.startsWith(u8,f.name,"sum")){try fb.append(a,try before.planFunction(a,p,f,before.effectivePolicy(p,f.name)));try fa.append(a,try after.planFunction(a,p,f,after.effectivePolicy(p,f.name)));}}
  const json=try std.json.Stringify.valueAlloc(a,.{.source=path,.functions=p.functions,.types=p.type_decls,.options=p.zeropage_options,.module=p.zeropage_module,.frames_before=fb.items,.frames_after=fa.items},.{.whitespace=.indent_2});defer a.free(json);const target=try std.fmt.allocPrint(a,"build/opt-after/round232/source-proof/{s}-program.json",.{abi});defer a.free(target);try std.Io.Dir.cwd().writeFile(init.io,.{.sub_path=target,.data=json});
 }
}
''';(w/'inventory.zig').write_text(raw);frame=Path('src/codegen/tass64/.r232_frame_before.zig');assert not shim.exists()and not frame.exists();frame.write_bytes(Path('build/opt-after/round232/pre-source/frame_layout.zig').read_bytes());shim.write_text(raw)
try:
 q=subprocess.run(['../zeropage-tooling/bin/zig','run',str(shim),'--sysroot','/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk','--libc',str(Path('build/opt-after/round137/libc-sdk26.txt').resolve())],capture_output=True,text=True,env=dict(os.environ,DEVELOPER_DIR='/Library/Developer/CommandLineTools'));(w/'inventory.log').write_text(q.stdout+q.stderr);q.check_returncode()
finally:shim.unlink();frame.unlink()
def ident(e,n):return e=={'value':{'ident':n}}
def integer(e,n):return e=={'value':{'int':n}}
def coefficient(e):
 if ident(e,'index'):return 1
 assert set(e)=={'add'}and ident(e['add']['rhs'],'index');return coefficient(e['add']['lhs'])+1
rows=[]
for abi in('static','stack'):
 p=json.load(open(w/(abi+'-program.json')));assert p['frames_before']==p['frames_after'];assert p['module']is None and not p['types'];fs={f['name']:f for f in p['functions']};assert len(fs)==5
 policies={x['name']:x['frame']for x in p['options']['abi']['functions']};assert policies==dict(sum3=abi,sum7=abi,sum256=abi,benchmark='static',main='static')
 for name,factor,bias in [('sum3',3,7),('sum7',7,509)]:
  f=fs[name];assert not f['exported']and f['params']==[dict(name='count',ty={'u8':{}}),dict(name='seed',ty={'u16':{}})]and f['return_type']=={'u16':{}};body=f['body'];assert len(body)==4;index,total=[x['var_decl']for x in body[:2]];assert index['name']=='index'and index['mutable']and index['ty']=={'u16':{}}and integer(index['init'],0);assert total['name']=='total'and total['mutable']and total['ty']=={'u16':{}}and ident(total['init'],'seed');loop=body[2]['while_stmt'];assert loop['condition']=={'lt':{'lhs':{'value':{'ident':'index'}},'rhs':{'value':{'ident':'count'}}}};assert len(loop['body'])==2;acc=loop['body'][0]['add_assign'];assert acc['name']=='total';expr=acc['value']['add'];assert coefficient(expr['lhs'])==factor and integer(expr['rhs'],bias);inc=loop['body'][1]['add_assign'];assert inc['name']=='index'and integer(inc['value'],1)and ident(body[-1]['return_expr'],'total');rows.append(dict(abi=abi,function=name,factor=factor,bias=bias,full_parameter_bytes=3,retained_abi_root=True))
 f=fs['sum256'];assert f['params']==[dict(name='count',ty={'u8':{}}),dict(name='seed',ty={'u16':{}})]and f['return_type']=={'u16':{}}and not f['exported'];body=f['body'];assert len(body)==4
 index,total=[x['var_decl']for x in body[:2]];assert index['ty']==total['ty']=={'u16':{}}and integer(index['init'],0)and ident(total['init'],'seed')
 loop=body[2]['while_stmt'];assert loop['condition']=={'lt':{'lhs':{'value':{'ident':'index'}},'rhs':{'value':{'ident':'count'}}}};stmts=loop['body'];assert len(stmts)==11
 local=stmts[0]['var_decl'];assert local['name']=='term'and local['mutable']and local['ty']=={'u16':{}}and ident(local['init'],'index')
 for st in stmts[1:9]:assert st=={'assign':{'name':'term','value':{'add':{'lhs':{'value':{'ident':'term'}},'rhs':{'value':{'ident':'term'}}}},'name_owned':False}}
 acc=stmts[9]['add_assign'];assert acc.pop('name_owned')is False
 assert stmts[9]=={'add_assign':{'name':'total','value':{'add':{'lhs':{'value':{'ident':'term'}},'rhs':{'value':{'int':65535}}}}}}
 advance=stmts[10]['add_assign'];assert advance.pop('name_owned')is False
 assert stmts[10]=={'add_assign':{'name':'index','value':{'value':{'int':1}}}}and ident(body[-1]['return_expr'],'total')
 rows.append(dict(abi=abi,function='sum256',factor=256,bias=65535,doublings=8,source_temporary_width=2,full_parameter_bytes=3,retained_abi_root=True))
 b=fs['benchmark']['body'];assert len(b)==11;ports={}
 for stmt in b[:5]:
  d=stmt['var_decl'];assert not d['mutable']and d['ty']['pointer']['is_volatile'];ports[d['name']]=d['init']['ptr_from_int']['value']['int']
 assert ports==dict(count=0xc100,seed=0xc102,out3=0xc110,out7=0xc112,out256=0xc114)
 for stmt,(target,out)in zip(b[5:],[('sum3','out3'),('sum7','out7'),('sum256','out256')]*2,strict=True):
  assign=stmt['deref_assign'];assert ident(assign['target']['deref'],out);assert assign['value']['call']==dict(target=target,args=[{'deref':{'value':{'ident':'count'}}},{'deref':{'value':{'ident':'seed'}}}])
files=[Path(__file__),w/'inventory.zig',w/'inventory.log',w/'static-program.json',w/'stack-program.json',*[Path('examples/benchmarks/loops/affine_sum_additions_'+abi+'.zp64')for abi in('static','stack')]];(w/'inventory-proof.json').write_text(json.dumps(dict(status='green',rows=rows,method='Actual unchanged normal CLI original first-class source AST, explicit retained ABI root policies, full countu8/seedu16/indexu16/totalu16, exact original repeated-addition and eight self-doubling temporary expressions/while/step/return, both saved/current full source frame plans identical, volatile ports and all six original real caller prefixes. No manufactured AST, narrowing, policy edits or eligibility query.',sha256={str(p):sha(p)for p in files}),indent=2)+'\n');print('Original static/stack full types/policies/six actual source calls and addition trees, eight self doublings and full identical frame plans green')
