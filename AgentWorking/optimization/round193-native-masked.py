"""Fresh existing leaf integer/source/hardware oracles for the new masked pair."""
import json,subprocess,sys
from pathlib import Path
from support import pair,check,w,n
sys.path.insert(0,'scripts');from optimization_report import digest
manifests=[w/('masked-'+phase)/'masked-builds.json'for phase in('before','after')];builds=[json.loads(p.read_text())for p in manifests];rows=[];files=[Path(__file__),*manifests,n/'compare',n/'compare.cpp',n/'compare-public',n/'compare-public.cpp']
for a,b in zip(*builds,strict=True):
 assert(a['compiler'],a['workload'],a['source_sha256'])==(b['compiler'],b['workload'],b['source_sha256'])and a['workload']=='leaf'
 images=[Path(r['artifact'])for r in(a,b)];source=Path(a['source']);name=a['compiler'];bundle=pair(name,source,images);files+=bundle['files'];core,extra=check(name,images,bundle,[l['benchmark']for l in bundle['labels']],[0,0],1);files+=extra
 assert core['verification_kind']=='fresh_peddle'and core['cases']==69632
 strong_plan=n/(name+'-strong.txt');strong_plan.write_text((n/(name+'.txt')).read_text()+'0\n');q=subprocess.run([str(n/'compare-public'),*map(str,images),str(strong_plan)],capture_output=True,text=True);log=n/(name+'-strong.log');log.write_text(q.stdout+q.stderr);assert q.returncode==0,(name,q.returncode,q.stderr);strong=json.loads(q.stdout)
 for key in('cases','binary_oracles','cycles','gain_range','peak','software_peak','virtual_assignment_events','source_boundary_value_checks'):assert core[key]==strong[key],(name,key)
 files.extend((strong_plan,log));rows.append(dict(compiler=name,workload='leaf',observed=core,strong_repeated=strong));print(name,core['cases'],core['cycles'],'strong repeat green',flush=True)
(n/'masked-proof.json').write_text(json.dumps(dict(status='green',paired_cases=sum(r['observed']['cases']for r in rows),strong_repeated_pairs=sum(r['strong_repeated']['cases']for r in rows),rows=rows,method='Retained identical-source R192/R193 masked static/stack profiles, alongside all original and other retained profiles. Existing independent leaf closed form checks every word seed/count1 and16 edge seeds/all byte counts in four raw SP contexts. Tagged caller high varies with seed; the complete masked formal high snapshot is zero. Actual instruction/read points check each used low byte against that full snapshot, preserving the complete logical word snapshot through independently certified folded producers. Both core and unchanged full256-byte hardware/bus engines execute the same inputs. Both changed static and stack sources execute freshly. D-clear source ABI.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n')
