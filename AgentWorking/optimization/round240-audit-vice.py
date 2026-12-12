"""One settled normal-IRQ batch; original whole images, binary and decimal fallback."""
import json,os,re,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from call_calibration_measure import labels
from call_calibration_protocol import oracle
w=Path('build/opt-after/round240');out=w/'vice';out.mkdir(exist_ok=True)
for name in('native-proof.json','adverse-proof.json','emission-proof.json'):assert json.load(open(w/name))['status']=='green'
rows=[];files=[Path(__file__),w/'decimal-probe',w/'decimal-probe.cpp'];bindings=json.load(open(w/'emission-proof.json'))['rows']
inputs=[(0,0),(65535,1),(32768,2),(32767,3),(65535,4),(65280,5),(33025,17),(255,128),(65535,255)]
for r in bindings:
 if r['name']not in('zeropage-stack-leaf','zeropage-expression-stack-leaf'):continue
 casesfile=out/(r['name']+'-decimal.cases');casesfile.write_text(str(len(inputs))+'\n'+'\n'.join(f'{s} {c}'for s,c in inputs)+'\n')
 q=subprocess.run([str(w/'decimal-probe'),r['before'],str(w/'native-proof'/(r['name']+'.plan')),str(casesfile)],capture_output=True,text=True);probe=out/(r['name']+'-decimal.log');probe.write_text(q.stdout+q.stderr);q.check_returncode();decimal={(a,b):[c,d]for a,b,c,d in(map(int,line.split())for line in q.stdout.splitlines())};assert len(decimal)==len(inputs);files.extend([casesfile,probe])
 for phase in('before','after'):
  name=r['name']+'-'+phase;original=Path(r[phase]);raw=original.read_bytes();lab=labels(Path(str(original)+'.labels'));boot=bytearray(raw);assert raw[7:11]==b'2061'and 2049+len(raw)-2<0x2000;boot[7:11]=b'8192';load=out/(name+'-boot.prg');load.write_bytes(boot)
  code=['*=$0801','.binary '+json.dumps(str(load.resolve()))+',2','*=$2000','harness:',' cld',' lda #0',' sta $c120'];cases=[]
  def expect(value,serial):code.extend([f' cmp #{value}',f' beq okay_{serial}',' jmp failed',f'okay_{serial}:'])
  equates=Path(str(original)+'.asm').read_text()
  for d in(0,1):
   for seed,count in inputs:
    i=len(cases);expected=decimal[(seed,count)]if d else list(oracle('leaf',seed,count).to_bytes(2,'little'))
    for offset,x in enumerate((seed&255,seed>>8,count)):code.extend([f' lda #{x}',f' sta ${0xc100+offset:04x}'])
    code.extend([' sed'if d else' cld',f' jsr ${lab["main"]:04x}',' cld'])
    for byte,x in enumerate(expected):code.append(f' lda ${0xc110+byte:04x}');expect(x,f'{i}_{byte}')
    for symbol in('zeropage_stack_sp','zeropage_stack_fp'):
     address=int(re.search(r'(?m)^'+symbol+r' = \$([0-9a-f]+)$',equates)[1],16)
     for byte in(0,1):code.append(f' lda ${address+byte:04x}');expect(0xc800>>(8*byte)&255,f'{i}_{symbol}_{byte}')
    cases.append(dict(seed=seed,count=count,decimal=d,expected_bytes=expected))
  code.extend([' lda #5',' sta $c120',' rts','failed:',' cld',' lda #2',' sta $c120',' rts']);asm=out/(name+'.asm');asm.write_text('\n'.join(code)+'\n');target=out/(name+'.prg')
  q=subprocess.run(['../zeropage-tooling/bin/64tass','--m65xx','--cbm-prg','-o',str(target),str(asm)],capture_output=True,text=True);al=out/(name+'.assemble.log');al.write_text(q.stdout+q.stderr);q.check_returncode();assert target.read_bytes()[2:len(raw)]==bytes(boot[2:])and boot[11:]==raw[11:]
  plan=out/(name+'.vice.yaml');template=Path('build/opt-after/round143/vice/known-base.vice.yaml').read_text();plan.write_text(re.sub(r'(?m)^    autostart_prg: .+$','    autostart_prg: '+json.dumps(str(target.resolve())),template).replace('zeropage_stack_known_base','zeropage_stack_prefix_r240_'+name).replace('assert_border','assert_result').replace('start: 53280','start: 49440').replace('end: 53280','end: 49440').replace('equals_hex: "f5"','equals_hex: "05"'))
  env=dict(os.environ,DEVELOPER_DIR='/Library/Developer/CommandLineTools',PATH='/opt/homebrew/Cellar/vice/3.10/bin:'+os.environ['PATH']);q=subprocess.run(['dotnet','build/vice-harness/ViceTasks.Binary/bin/Debug/net8.0/ViceTasks.Binary.dll','run-plan','--plan',str(plan.resolve()),'--no-tui','--close-vice'],capture_output=True,text=True,env=env);log=out/(name+'.run.log');log.write_text(q.stdout+q.stderr);q.check_returncode();response=json.loads(q.stdout);manifest=Path(response['Manifest']);m=json.loads(manifest.read_text(encoding='utf-8-sig'));assert response['Status']==m['status']=='success'and not m['degraded_steps']and all(s['status']=='ok'for s in m['steps']);rows.append(dict(name=name,original=str(original),original_sha256=sha(original),original_code_data_exact=True,cases=cases,steps=len(m['steps']),manifest=str(manifest)));files.extend([original,load,asm,target,al,plan,log,manifest]);print(name,len(cases),'normal-IRQ binary/decimal cases green',flush=True)
assert len(rows)==4
(out/'proof.json').write_text(json.dumps(dict(status='green',rows=rows,source_cases=72,steps=sum(r['steps']for r in rows),method='One settled four-image normal IRQ/KERNAL batch: saved/current primary and expression full original source images.72cases include count0..5,17,128,255 and high-word/carry edges in binary and decimal mode. Binary outputs independent integer oracle; decimal outputs saved-original Peddle baseline and current native equivalence proof, both before/after actual VICE images must match. Only same-width BASIC SYS changes; original generated code/data bytes exact. External harness CLD before assertions, actual main/JSR/RTS and final complete configured FP/SP base. No fresh full-application timing claim: all3 complete apps byte-exact.',sha256={str(p):sha(p)for p in files}),indent=2)+'\n')
