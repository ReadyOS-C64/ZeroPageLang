import json,os,subprocess,sys
from pathlib import Path
if not __debug__:raise SystemExit('Verification requires assertions')
from support import pair,check,w,n
sys.path.insert(0,'scripts')
from optimization_report import digest
files=[Path(__file__),n/'compare.cpp',n/'compare',w/'zp64c-before',w/'zp64c-after'];rows=[]
functions=[('general_add','generalAdd(value)',10,0x8103),('page_add','pageAdd(value)',10,256),('general_sub','generalSub(value)',11,0x8103),('commuted_add','commuted(value)',10,256),('literal_lhs_control','leftSubtract(value)',12,256),('nested_add','nested(value)',10,0x8104),('recursive_add','recursive(value,3)',10,0x8309),('narrow_add','@as(u16,narrow(value))',13,17),('mixed_add','mixed(value)',14,256)]
env=dict(os.environ,ZEROPAGE_64TASS=str(Path('../zeropage-tooling/bin/64tass').resolve()))
for profile,base,prefixes in(('known',0xc800,[0]),('relative',0xc8f9,[0,7,127,193])):
 parts=[f'memory {{ region frames:c64 at {base} size 256; stack in frames; image prg {{ address_limit=0xc000; }} }}',
 'fn identity(value:u16) callconv(.stack) u16 { return value; }',
 'fn byte(value:u8) callconv(.stack) u8 { return value; }',
 'fn generalAdd(value:u16) callconv(.stack) u16 { return identity(value)+0x8103; }',
 'fn pageAdd(value:u16) callconv(.stack) u16 { return identity(value)+256; }',
 'fn generalSub(value:u16) callconv(.stack) u16 { return identity(value)-0x8103; }',
 'fn commuted(value:u16) callconv(.stack) u16 { return 256+identity(value); }',
 'fn leftSubtract(value:u16) callconv(.stack) u16 { return 256-identity(value); }',
 'fn nested(value:u16) callconv(.stack) u16 { return (identity(value)+1)+0x8103; }',
 'fn recursive(value:u16,depth:u8) callconv(.stack) u16 { if(depth==0){return value;}return recursive(value,depth-1)+0x8103; }',
 'fn narrow(value:u8) callconv(.stack) u8 { return byte(value)+17; }',
 'fn mixed(value:u8) callconv(.stack) u16 { return byte(value)+256; }']
 for name,expr,mode,literal in functions:parts.append(f'fn {name}(value:{"u8" if mode>=13 else "u16"}) callconv(.static) u16 {{ return {expr}; }}')
 if profile=='relative':
  for name,expr,mode,literal in functions:parts.append(f'fn relay_{name}(value:{"u8" if mode>=13 else "u16"}) callconv(.stack) u16 {{ return {name}(value); }}')
 parts.append('export fn main() void {'+''.join(f'_={name}(1);'+(f'_=relay_{name}(2);'if profile=='relative'else'')for name,*_ in functions)+'}')
 source=n/('words-'+profile+'.zp64');source.write_text('\n'.join(parts)+'\n');images=[]
 for phase in('before','after'):
  p=n/('words-'+profile+'-'+phase+'.prg');r=subprocess.run([str(w/('zp64c-'+phase)),'compile',str(source),'-o',str(p)],env=env,capture_output=True,text=True)
  assert r.returncode==0,r.stderr
  images.append(p)
 bundle=pair('words-'+profile,source,images);files+=bundle['files']
 if profile=='relative':assert 'mode=relative'in Path(str(images[1])+'.asm').read_text()
 for name,expr,mode,literal in functions:
  for prefix in prefixes:
   proof,paths=check(profile+'-'+name+'-'+str(prefix),images,bundle,[l[name]for l in bundle['labels']],[l[name+'_value']for l in bundle['labels']],mode,literal,prefix);files+=paths
   rows.append(dict(profile=profile,function=name,prefix=prefix,observed=proof));print(profile,name,prefix,proof,flush=True)
(n/'words-proof.json').write_text(json.dumps(dict(status='green',paired_calls=sum(r['observed']['cases']for r in rows),rows=rows,method='Nine actual wrappers cover general, nested, recursive, commuted, byte and widened stack expressions plus literal-LHS subtraction. All word seeds, with byte wrappers receiving the low byte and varied high-register canaries. Independent integer oracles, known C800 and ambiguous C8F9 FP, four software-prefix lengths and four hardware SP contexts. Independent old/current source frame plans bind source-slot identity. Entry parameters, live source writes, initialized source cells at return, declared return values and call sequence match. Saved-FP links, exact final A/X/Y/P/SP, restored software state, live caller hardware/software bytes and ordinary RAM are checked. Only final actually written and activated dead frame/link bytes can differ; no blanket arena mask. Hardware/software peaks cannot grow. D-clear ABI; cycle tradeoffs are retained',sha256={str(p):digest(p)for p in files}),indent=2)+'\n')
