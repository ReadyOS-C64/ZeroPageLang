import json,os,subprocess,sys
from pathlib import Path
if not __debug__:raise SystemExit('Verification requires assertions')
sys.path.insert(0,'scripts');from optimization_report import digest
sys.path.insert(0,'build/opt-after/round178/native');from public_support import pair,check,w,n
folder=w/'public';rows=[];files=[Path(__file__),n/'public_support.py',n/'compare-public.cpp',n/'compare-public',n/'build-public.log',w/'zp64c-before',w/'zp64c-after'];env=dict(os.environ,ZEROPAGE_64TASS=str(Path('../zeropage-tooling/bin/64tass').resolve()))
for profile,mode,literal in(('public',15,1),('bounded',16,0),('word_bounded',17,0)):
 for convention in('static','stack'):
  source=Path('examples/benchmarks/calls')/(profile+'_shift_'+convention+'.zp64');images=[];files.append(source)
  for phase in('before','after'):
   image=folder/(profile+'-'+convention+'-'+phase+'.prg');q=subprocess.run([str(w/('zp64c-'+phase)),'compile',str(source),'-o',str(image)],env=env,capture_output=True,text=True);log=folder/(profile+'-'+convention+'-'+phase+'-compile.log');log.write_text(q.stdout+q.stderr);q.check_returncode();images.append(image);files.append(log)
  bundle=pair(profile+'-shift-'+convention,source,images);files+=bundle['files'];assert not any(m['private_frames_and_image'] for m in bundle['metadata']) and not bundle['selected']
  assert images[0].stat().st_size-images[1].stat().st_size==(4 if profile=='bounded' else 3 if profile=='word_bounded' else 0)
  symbol='widened' if convention=='static' else 'invoke'
  for prefix in([0] if convention=='static' else[0,7,127,193,252 if profile=='word_bounded' else 253]):
   proof,paths=check(profile+'-shift-'+convention+'-'+str(prefix),images,bundle,[l[symbol] for l in bundle['labels']],[l[symbol+'_value'] for l in bundle['labels']],mode,literal,prefix);files+=paths
   assert proof['cases']==65536 and proof['gain_range']==([0,0] if profile=='public' else [6,6])
   rows.append(dict(profile=profile,convention=convention,prefix=prefix,scope='public-entry',prg_bytes=[p.stat().st_size for p in images],observed=proof));print(convention,prefix,rows[-1],flush=True)
  proof,paths=check(profile+'-shift-'+convention+'-main',images,bundle,[l['main'] for l in bundle['labels']],[0,0],mode,literal,0);files+=paths
  assert proof['cases']==69632 and proof['gain_range']==([0,0] if profile=='public' else [6,6])
  rows.append(dict(profile=profile,convention=convention,prefix=0,scope='whole-main',prg_bytes=[p.stat().st_size for p in images],observed=proof));print(convention,'whole-main',rows[-1],flush=True)
(folder/'proof.json').write_text(json.dumps(dict(status='green',paired_cases=sum(r['observed']['cases'] for r in rows),rows=rows,method='Actual public static/stack byte-to-word source examples, freshly compiled by immutable R177/R178. Exhaust every input/AX-context seed with independent2*byte+1 original control and2*(input&127) byte/word bounded oracle and D-clear source ABI. Static exported entry and a public static entry through a supported private software-stack bridge to the same exported static kernel; software caller prefixes0/7/127/193/253, including exact-fit frame plus saved link (prefix253 for byte,252 for word). All raw AXYP/SP, generic call states, typed source parameters/locals/returns, ordinary RAM, every hardware-stack byte and the entire ordered hardware-stack bus trace match modulo only actual validated JSR return-byte identities. Every non-JSR overwrite clears identity; PHA/PLA writes/reads remain physically exact; whole-main rows add source initialization, real stack allocation and output writes with an independent output oracle; no inactive hardware mask is used by this stronger comparator. Full source frame allocations, caller canaries and software state restore. Independently certified mask bridge removal and/or bounded shift replacement retain every other instruction, all retained data geometry and original labels agree; no new language feature.',sha256={str(p):digest(p) for p in files}),indent=2)+'\n')
