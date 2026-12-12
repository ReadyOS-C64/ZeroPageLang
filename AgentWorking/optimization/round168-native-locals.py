import json,os,subprocess,sys
from pathlib import Path
if not __debug__:raise SystemExit('Verification requires assertions')
from support import pair,check,w,n
sys.path.insert(0,'scripts')
from optimization_report import digest
rows=[];files=[Path(__file__),n/'compare.cpp',n/'compare',w/'zp64c-before',w/'zp64c-after'];env=dict(os.environ,ZEROPAGE_64TASS=str(Path('../zeropage-tooling/bin/64tass').resolve()))
for profile,base,prefixes in (('known',0xc800,[0]),('relative',0xc8f9,[0,4]),('exported',0xc8f9,[0,7,127,193])):
 text=f'memory {{ region frames:c64 at {base} size 256; stack in frames; image prg {{ address_limit=0xc000; }} }}\n'
 text+='fn identity(v:u16) callconv(.stack) u16 { return v; }\nfn local(v:u16) callconv(.stack) u16 { var value:u16=v;value+=1;const extra:u16=identity(value)+256;return extra; }\nfn root(value:u16) callconv(.static) u16 { return local(value); }\n'
 if profile!='known':text+='fn relay(v:u16) callconv(.stack) u16 { return root(v); }\n'
 text+='export fn main() void { _=root(1);'+('_=relay(2);'if profile!='known'else'')+'}\n';
 if profile=='exported':text=text.replace('fn root(value:','export fn root(value:')
 source=n/('locals-'+profile+'.zp64');source.write_text(text);images=[]
 for phase in ('before','after'):
  p=n/('locals-'+profile+'-'+phase+'.prg');r=subprocess.run([str(w/('zp64c-'+phase)),'compile',str(source),'-o',str(p)],env=env,capture_output=True,text=True);assert r.returncode==0,r.stderr;images.append(p)
 bundle=pair('locals-'+profile,source,images);files+=bundle['files'];assert 'local'not in bundle['selected']
 if profile=='relative':
  assert all(next(f for f in m['frames']if f['name']=='relay')['size']+2==4 for m in bundle['metadata'])
 if profile=='exported':
  assert not any(m['private_frames_and_image']for m in bundle['metadata'])and images[0].read_bytes()==images[1].read_bytes()
 for prefix in prefixes:
  proof,paths=check('locals-'+profile+'-'+str(prefix),images,bundle,[l['root']for l in bundle['labels']],[l['root_value']for l in bundle['labels']],10,257,prefix);files+=paths
  rows.append(dict(profile=profile,prefix=prefix,observed=proof));print(profile,prefix,proof,flush=True)
(n/'locals-proof.json').write_text(json.dumps(dict(status='green',paired_calls=sum(r['observed']['cases']for r in rows),rows=rows,method='All word arguments in seven source-valid/exported contexts: original known entry at zero, original private relative root at its actual main/relay SP prefixes zero/four, and a separate exported relative-root control at zero/seven/127/193. Relay frame plans independently prove its two-byte frame plus two-byte saved link. The original source fixtures are retained; the initial failure from injecting a private root at an uncreated prefix is saved. The exported variant must decline private optimization and stay byte-identical. A stack function initializes and updates one source local before a child call, retains it live across that call, and initializes/returns a second local from an optimized literal expression. Frame layouts remain unchanged in this local-state control. The native source-role trace therefore checks actual local writes and both initialized values at return, alongside parameter entry values, matching child activations, independent result oracle, final machine state, protected caller data, owned-write final-memory differences and hardware/software peaks.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n')
