import json,os,subprocess,sys
from pathlib import Path
if not __debug__:raise SystemExit('Verification requires assertions')
from support import pair,check,w,n
sys.path.insert(0,'scripts')
from optimization_report import digest
files=[Path(__file__),n/'compare.cpp',n/'compare',w/'zp64c-before',w/'zp64c-after'];rows=[]
functions=[('general_add','generalAdd(value)',10,0x8103),('page_add','pageAdd(value)',10,256),('general_sub','generalSub(value)',11,0x8103),('commuted_add','commuted(value)',10,256),('literal_lhs_control','leftSubtract(value)',12,256),('nested_add','nested(value)',10,0x8104),('recursive_add','recursive(value,3)',10,0x8309),('narrow_add','@as(u16,narrow(value))',13,17),('mixed_add','mixed(value)',14,256)]
env=dict(os.environ,ZEROPAGE_64TASS=str(Path('../zeropage-tooling/bin/64tass').resolve()))
for profile in ('known','relative','exported'):
 original_profile='known'if profile=='known'else'relative';original=Path('build/opt-after/round187/native')/('words-'+original_profile+'.zp64');fixed=n/('words-'+original_profile+'.zp64');fixed.write_text(original.read_text());files.extend((original,fixed));assert digest(original)==digest(fixed)
 text=fixed.read_text().split('export fn main()')[0]
 if profile=='exported':
  for name,*_ in functions:text=text.replace('fn '+name+'(', 'export fn '+name+'(')
 main='export fn main() void {const input:*volatile u16=@ptrFromInt(0xc100);const small:*volatile u8=@ptrFromInt(0xc100);'
 for name,expr,mode,literal in functions:
  value='small.*'if mode>=13 else'input.*';main+=f'_={name}({value});'+(f'_=relay_{name}({value});'if profile!='known'else'')
 runtime=n/('words-runtime-'+profile+'.zp64');runtime.write_text(text+main+'}\n');images=[];fixed_images=[]
 for phase in('before','after'):
  compiler=w/('zp64c-'+phase)
  if profile!='exported':
   p=n/('words-'+profile+'-'+phase+'.prg');r=subprocess.run([str(compiler),'compile',str(fixed),'-o',str(p)],env=env,capture_output=True,text=True);assert r.returncode==0,r.stderr;fixed_images.append(p)
   if phase=='before':assert digest(p)==digest(Path('build/opt-after/round187/native')/('words-'+profile+'-after.prg'))
  p=n/('words-runtime-'+profile+'-'+phase+'.prg');r=subprocess.run([str(compiler),'compile',str(runtime),'-o',str(p)],env=env,capture_output=True,text=True);assert r.returncode==0,r.stderr;images.append(p)
 if profile!='exported':
  original_bundle=pair('words-original-'+profile,fixed,fixed_images);files+=original_bundle['files']
 bundle=pair('words-runtime-'+profile,runtime,images);files+=bundle['files']
 if profile=='relative':assert 'mode=relative'in Path(str(images[1])+'.asm').read_text()
 if profile=='exported':assert not any(m['private_frames_and_image']for m in bundle['metadata'])and images[0].read_bytes()==images[1].read_bytes()
 for name,expr,mode,literal in functions:
  prefixes=[0]
  if profile=='relative':
   offsets=[next(f for f in m['frames']if f['name']=='relay_'+name)['size']+2 for m in bundle['metadata']];assert offsets[0]==offsets[1]==(3 if mode>=13 else 4);prefixes.append(offsets[0])
  if profile=='exported':prefixes=[0,7,127,193]
  for prefix in prefixes:
   proof,paths=check(profile+'-'+name+'-'+str(prefix),images,bundle,[l[name]for l in bundle['labels']],[l[name+'_value']for l in bundle['labels']],mode,literal,prefix);files+=paths
   rows.append(dict(profile=profile,function=name,prefix=prefix,observed=proof));print(profile,name,prefix,proof,flush=True)
(n/'words-proof.json').write_text(json.dumps(dict(status='green',paired_calls=sum(r['observed']['cases']for r in rows),rows=rows,method='Nine word/byte/widened/recursive/reverse expression wrappers with volatile runtime inputs, so every tested argument is source-reachable. Private known prefix zero and actual relative relay prefixes zero/four or zero/three for byte relays; original frame plans independently derive each offset. Separate exported wrappers retain every old zero/seven/127/193 case, stay byte-identical and reject private rewriting. Original fixed sources are unchanged and actual before images reproduce R173; they are separately executed from main. Exhaustive independent result oracles, raw callee entry/return registers and flags, typed source roles, locals, links, ownership, canaries and ordinary RAM remain enforced by the unchanged native comparator.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n')
