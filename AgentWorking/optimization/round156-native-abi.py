import json,os,re,subprocess,sys
from pathlib import Path
if not __debug__:raise SystemExit('Verification requires assertions')
sys.path.insert(0,'scripts')
from optimization_report import digest
w=Path('build/opt-after/round156');n=w/'native'
source=Path('tests/fixtures/emu/lang/pass/parity/control/byte_bound_induction.zp64')
env=dict(os.environ,ZEROPAGE_64TASS=str(Path('../zeropage-tooling/bin/64tass').resolve()))
images=[];maps=[];labels=[];asms=[];files=[Path(__file__),n/'compare.cpp',n/'compare',source]
for phase in('before','after'):
 compiler=w/('zp64c-'+phase);p=n/('abi-'+phase+'.prg')
 subprocess.run([str(compiler),'compile',str(source),'-o',str(p)],env=env,capture_output=True,check=True)
 images.append(p);maps.append(json.loads(Path(str(p)+'.zpmap.json').read_text()))
 labels.append({m[2]:int(m[1],16)for line in Path(str(p)+'.labels').read_text().splitlines()if(m:=re.fullmatch(r'al ([0-9a-fA-F]+) \.(.+)',line))})
 asms.append(Path(str(p)+'.asm').read_text());files+=[compiler,*[Path(str(p)+s)for s in('','.asm','.labels','.zpmap.json')]]
baseline=next(json.loads(line)for line in Path('AgentWorking/optimization/round155-after.jsonl').read_text().splitlines()[1:]if json.loads(line)['source']==str(source))
assert digest(images[0])==baseline['prg_sha256']and digest(source)==baseline['source_sha256']
assert asms[0].count('; zeropage_byte_bound')==asms[1].count('; zeropage_byte_bound')==3
assert '; zeropage_byte_bound counter=nonzero_i'not in asms[1]
def sections(m):return[x for x in m['sections']if x['kind']in('static_frame','scratch','data','bss','return_slot')and x['start']is not None and x['size']]
spans=[]
for a,b in zip(sections(maps[0]),sections(maps[1]),strict=True):
 assert[a[k]for k in('kind','owner','size','labels')]==[b[k]for k in('kind','owner','size','labels')]
 spans.append([a['start'],b['start'],a['size']])
rows=[]
for mode,name in enumerate(('counter','partial','continued','nonzero'),3):
 assert all(name in lab and name+'_count'in lab for lab in labels)
 plan=n/('abi-'+name+'.txt')
 plan.write_text(' '.join(map(str,[labels[0][name],labels[1][name],mode,len(spans)]))+'\n'+''.join(' '.join(map(str,s))+'\n'for s in spans)+' '.join(str(lab[name+'_count'])for lab in labels)+'\n')
 r=subprocess.run([str(n/'compare'),*map(str,images),str(plan)],capture_output=True,text=True)
 log=n/('abi-'+name+'.log');log.write_text(r.stdout+r.stderr);files.extend((plan,log))
 assert r.returncode==0,(name,r.returncode,r.stderr)
 proof=json.loads(r.stdout);assert proof['cases']==139264 and proof['decimal_cases']==69632
 assert proof['entry_hardware_peak'][1]==proof['entry_hardware_peak'][0]
 rows.append(dict(function=name,observed=proof));print(name,proof,flush=True)
(n/'abi-proof.json').write_text(json.dumps(dict(status='green',paired_calls=sum(r['observed']['cases']for r in rows),decimal_cases=sum(r['observed']['decimal_cases']for r in rows),rows=rows,method='Actual explicit static ABI roots, directly entered through RTS. Four public count parameters cover zero/unit/254/255, early break, continue and nonzero-init fallback. Nonzero writable storage, full returned A/X, exact CPU flags and remaining registers, owner-relative RAM, live caller stack and bus events. Every byte count in both D modes over sixteen incoming register seeds; all 65536 seeds at count one in D0/D1. Independent integer return oracle for D0; D1 checks prior/current only. All frames remain the same shape. Inactive hardware stack and executable image bytes excluded. Fallback page-crossing timing changes are retained.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n')
