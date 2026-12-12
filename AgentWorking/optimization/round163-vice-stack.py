import json,os,re,subprocess,sys
from pathlib import Path
if not __debug__:raise SystemExit('Verification requires assertions')
sys.path.insert(0,'scripts')
from optimization_report import digest
from call_calibration_protocol import oracle
w=Path('build/opt-after/round163');v=w/'vice';n=w/'native';s=n/'overflow-20-e0-255.zp64';original=Path('examples/benchmarks/calls/nested_stack.zp64');files=[s,Path(__file__),original,n/'overflow-proof.json']
proof=json.loads((n/'overflow-proof.json').read_text());assert proof['status']=='green'and proof['paired_cases']==12
for filename,sha in proof['sha256'].items():assert digest(Path(filename))==sha,filename
asms=[]
for phase in ('before','after'):
 p=n/('overflow-20-e0-255-'+phase+'.prg');asms.append(Path(str(p)+'.asm').read_text());files.extend((p,Path(str(p)+'.asm'),w/('zp64c-'+phase)))
assert len(asms[1])<len(asms[0])and 'zeropage_stack_overflow_trap:\n    brk\n    jmp zeropage_stack_overflow_trap'in asms[1]
expected=oracle('nested',65535,255)
p=n/'overflow-20-e0-255-after.prg';plan=v/'arena-values.vice.yaml';template=Path('build/opt-after/round143/vice/known-base.vice.yaml').read_text();plan.write_text(re.sub(r'(?m)^    autostart_prg: .+$','    autostart_prg: '+json.dumps(str(p.resolve())),template).replace('zeropage_stack_known_base','zeropage_stack_pointer_induction_r163').replace('assert_border','assert_result').replace('start: 53280','start: 49440').replace('end: 53280','end: 49440').replace('equals_hex: "f5"','equals_hex: "05"'))
env=dict(os.environ,DEVELOPER_DIR='/Library/Developer/CommandLineTools',PATH='/opt/homebrew/Cellar/vice/3.10/bin:'+os.environ['PATH']);harness='build/vice-harness/ViceTasks.Binary/bin/Debug/net8.0/ViceTasks.Binary.dll';r=subprocess.run(['dotnet',harness,'run-plan','--plan',str(plan.resolve()),'--no-tui','--close-vice'],env=env,capture_output=True,text=True);(v/'stack-run.log').write_text(r.stdout+r.stderr);r.check_returncode();response=json.loads(r.stdout);manifest=Path(response['Manifest']);m=json.loads(manifest.read_text(encoding='utf-8-sig'));assert Path(m['source_plan'])==plan.resolve()and response['Status']==m['status']=='success'and not m['degraded_steps']and all(step['status']=='ok'for step in m['steps']);files.extend((plan,manifest))
(v/'stack-results.json').write_text(json.dumps(dict(status='green',manifest=str(manifest),steps=len(m['steps']),expected=expected,method='Real-C64 original nested workload, seed FFFF and count FF, in an exact-fit twenty-byte C8FD arena crossing a page with E0/E2 software pointers. RAM result checked with normal interrupts; frozen R162 and R163 images are already independently executed by the overflow/native proof, and the canonical overflow packet remains unchanged.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n');print('VICE arena values passed',len(m['steps']),'steps',flush=True)
