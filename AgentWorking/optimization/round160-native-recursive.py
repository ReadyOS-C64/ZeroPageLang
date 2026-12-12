import json,os,subprocess,sys
from pathlib import Path
if not __debug__:raise SystemExit('Verification requires assertions')
from support import pair,check,w,n
sys.path.insert(0,'scripts')
from optimization_report import digest
rows=[];files=[Path(__file__),n/'compare.cpp',n/'compare',w/'zp64c-before',w/'zp64c-after'];env=dict(os.environ,ZEROPAGE_64TASS=str(Path('../zeropage-tooling/bin/64tass').resolve()))
for profile,base,prefixes in (('known',0xc800,[0]),('relative',0xc8f9,[0,7,127,193])):
 text=f'memory {{ region frames:c64 at {base} size 256; stack in frames; image prg {{ address_limit=0xc000; }} }}\n'
 text+='fn rec(v:u16,n:u8) callconv(.stack) u16 { if(n==0){return v;}return 0x8103-rec(v,n-1); }\nfn odd(value:u16) callconv(.static) u16 { return rec(value,3); }\nfn even(value:u16) callconv(.static) u16 { return rec(value,2); }\n'
 if profile=='relative':text+='fn relayOdd(v:u16) callconv(.stack) u16 { return odd(v); }\nfn relayEven(v:u16) callconv(.stack) u16 { return even(v); }\n'
 text+='export fn main() void { _=odd(1);_=even(2);'+('_=relayOdd(3);_=relayEven(4);'if profile=='relative'else'')+'}\n';source=n/('recursive-'+profile+'.zp64');source.write_text(text);images=[]
 for phase in ('before','after'):
  p=n/('recursive-'+profile+'-'+phase+'.prg');r=subprocess.run([str(w/('zp64c-'+phase)),'compile',str(source),'-o',str(p)],env=env,capture_output=True,text=True);assert r.returncode==0,r.stderr;images.append(p)
 bundle=pair('recursive-'+profile,source,images);files+=bundle['files'];assert bundle['selected']['rec']==[9,7]
 for name,mode,literal in (('odd',12,0x8103),('even',10,0)):
  for prefix in prefixes:
   proof,paths=check('recursive-'+profile+'-'+name+'-'+str(prefix),images,bundle,[l[name]for l in bundle['labels']],[l[name+'_value']for l in bundle['labels']],mode,literal,prefix);files+=paths;rows.append(dict(profile=profile,function=name,prefix=prefix,observed=proof));print(profile,name,prefix,proof,flush=True)
(n/'recursive-proof.json').write_text(json.dumps(dict(status='green',paired_calls=sum(r['observed']['cases']for r in rows),rows=rows,method='Actual recursive reverse subtraction with odd/even depth. Every word input in five known/ambiguous FP and caller-prefix contexts; independent K-value and identity oracles. Frame sizes nine to seven, typed source parameters at every recursive entry, source values/returns, matching activation traces, saved-FP links, final registers/flags and ordinary RAM with only actual final dead owned-write exceptions. Live caller data and hardware/software peaks remain checked.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n')
