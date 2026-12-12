"""One settled normal-IRQ batch on the actual paired division images."""
import json,os,re,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from call_calibration_measure import labels
w=Path('build/opt-after/round263');out=w/'vice';out.mkdir(exist_ok=True);rows=[];files=[Path(__file__)]
assert json.load(open(w/'divide/measurements.json'))['status']=='green'
tasks=[(mode+'-'+phase,w/'divide'/(mode+'-'+phase+'.prg'),mode)for mode in ('static','stack')for phase in ('before','after')]
for name,original,kind in tasks:
 raw=original.read_bytes();lab=labels(Path(str(original)+'.labels'));assert raw[:2]==b'\1\10'and raw[7:11]==b'2061'and 2049+len(raw)-2<0x2000
 boot=bytearray(raw);boot[7:11]=b'8192';load=out/(name+'-boot.prg');load.write_bytes(boot);code=['*=$0801','.binary '+json.dumps(str(load.resolve()))+',2','*=$2000','harness:',' cld',' lda #0',' sta $c120'];cases=[]
 def expect(value,serial):code.extend([f' cmp #{value}',f' beq okay_{serial}',' jmp failed',f'okay_{serial}:'])
 base=0xc8f9
 for i,(x,y)in enumerate([(0,0),(65535,0),(0,65535),(65535,257),(32768,10),(65535,255),(32767,32768),(33025,7),(65534,256)]):
  for offset,value in enumerate((x&255,x>>8,y&255,y>>8)):code.extend([f' lda #{value}',f' sta ${0xc100+offset:04x}'])
  code.append(f' jsr ${lab["main"]:04x}')
  expected=[((x//y if y else 65535)+1)&65535,((y//x if x else 65535)+1)&65535]
  for slot,value in enumerate(expected):
   for byte in (0,1):code.append(f' lda ${0xc110+2*slot+byte:04x}');expect(value>>(8*byte)&255,f'{i}_{slot}_{byte}')
  if kind=='stack':
   for pointer in (0xe0,0xe2):
    for byte in (0,1):code.append(f' lda ${pointer+byte:04x}');expect(base>>(8*byte)&255,f'{i}_{pointer}_{byte}')
  cases.append(dict(numerator=x,denominator=y,expected_words=expected,source_main_initializes_original_stack=True))
 code.extend([' lda #5',' sta $c120',' rts','failed:',' lda #2',' sta $c120',' rts']);asm=out/(name+'.asm');asm.write_text('\n'.join(code)+'\n');image=out/(name+'.prg');q=subprocess.run(['../zeropage-tooling/bin/64tass','--m65xx','--cbm-prg','-o',str(image),str(asm)],capture_output=True,text=True);al=out/(name+'.assemble.log');al.write_text(q.stdout+q.stderr);q.check_returncode();assert image.read_bytes()[2:len(raw)]==bytes(boot[2:])and boot[11:]==raw[11:]
 plan=out/(name+'.vice.yaml');template=Path('build/opt-after/round143/vice/known-base.vice.yaml').read_text();plan.write_text(re.sub(r'(?m)^    autostart_prg: .+$','    autostart_prg: '+json.dumps(str(image.resolve())),template).replace('zeropage_stack_known_base','zeropage_word_funnel_r263_'+name).replace('assert_border','assert_result').replace('start: 53280','start: 49440').replace('end: 53280','end: 49440').replace('equals_hex: "f5"','equals_hex: "05"'))
 env=dict(os.environ,DEVELOPER_DIR='/Library/Developer/CommandLineTools',PATH='/opt/homebrew/Cellar/vice/3.10/bin:'+os.environ['PATH']);q=subprocess.run(['dotnet','build/vice-harness/ViceTasks.Binary/bin/Debug/net8.0/ViceTasks.Binary.dll','run-plan','--plan',str(plan.resolve()),'--no-tui','--close-vice'],capture_output=True,text=True,env=env);log=out/(name+'.run.log');log.write_text(q.stdout+q.stderr);q.check_returncode();response=json.loads(q.stdout);manifest=Path(response['Manifest']);m=json.loads(manifest.read_text(encoding='utf-8-sig'));assert response['Status']==m['status']=='success'and not m['degraded_steps']and all(s['status']=='ok'for s in m['steps']);rows.append(dict(name=name,original=str(original),original_sha256=sha(original),all_original_native_code_data_exact=True,cases=cases,steps=len(m['steps']),manifest=str(manifest)));files.extend([original,load,asm,image,al,plan,log,manifest]);print(name,len(cases),'normal-IRQ cases green',flush=True)
(out/'proof.json').write_text(json.dumps(dict(status='green',rows=rows,source_cases=36,steps=sum(r['steps']for r in rows),method='One settled normal-IRQ four-image/36-case batch: both normal CLI paired source examples before/after. External harness preserves all original code/data except same-width BASIC SYS launcher. Actual original main initializes and calls full source; independent output word oracles and restored stack FP/SP. No opcode/source/parameter substitutions; timings and memory peaks come from unwrapped Peddle, not VICE. Unchanged full application interactive VICE results explicitly transfer by exact image identity.',sha256={str(p):sha(p)for p in files}),indent=2)+'\n')
