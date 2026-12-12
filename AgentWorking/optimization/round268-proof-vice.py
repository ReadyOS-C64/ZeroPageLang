"""One settled normal-IRQ batch after full final-source checks."""
import json,os,re,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from call_calibration_measure import labels
from parameter_alias_protocol import oracle as xor_oracle
from byte_call_protocol import oracle as byte_oracle
w=Path('build/opt-after/round268');out=w/'vice';out.mkdir(exist_ok=True);rows=[];files=[Path(__file__)]
assert json.load(open(w/'targeted/measurements.json'))['status']=='green'
assert 'All 1693 tests passed.'in(w/'unit-root.log').read_text()
assert json.loads((w/'controls.json').read_text())['status']=='green'
assert json.loads((w/'adverse/proof.json').read_text())['status']=='green'
assert 'unattributed hardware byte'in(w/'adverse/hardware-provenance-metadata.log').read_text()
tasks=[(r['name']+'-'+phase,Path(r[phase]),r)for r in json.load(open(w/'targeted/measurements.json'))['rows']for phase in ('before','after')]
for name,original,kind in tasks:
 raw=original.read_bytes();lab=labels(Path(str(original)+'.labels'));assert raw[:2]==b'\1\10'and raw[7:11]==b'2061'and 2049+len(raw)-2<0x2000
 boot=bytearray(raw);boot[7:11]=b'8192';load=out/(name+'-boot.prg');load.write_bytes(boot);code=['*=$0801','.binary '+json.dumps(str(load.resolve()))+',2','*=$2000','harness:',' cld',' lda #0',' sta $c120'];cases=[]
 def expect(value,serial):code.extend([f' cmp #{value}',f' beq okay_{serial}',' jmp failed',f'okay_{serial}:'])
 base=kind['software_stack']['base'];is_divide=kind['name']=='divide-stack'
 domain=[(0,0),(65535,0),(0,65535),(65535,257),(32768,10),(65535,255),(32767,32768),(33025,7),(65534,256)]if is_divide else[(0,0),(65535,1),(32768,2),(32767,3),(33025,7),(65534,16),(65280,127),(255,254),(65535,255)]
 for i,(x,y)in enumerate(domain):
  sample=(63+17*i)&255
  if is_divide:
   inputs=(x&255,x>>8,y&255,y>>8);expected=[((x//y if y else 65535)+1)&65535,((y//x if x else 65535)+1)&65535]
  elif 'byte_nested'in kind['name']:
   inputs=(x&255,sample,y);expected=[byte_oracle('byte_nested',x&255,sample,y)]
  else:
   inputs=(x&255,x>>8,y);expected=[xor_oracle(x,y)]
  for offset,value in enumerate(inputs):code.extend([f' lda #{value}',f' sta ${0xc100+offset:04x}'])
  code.append(f' jsr ${lab["main"]:04x}')
  for slot,value in enumerate(expected):
   for byte in (0,1):code.append(f' lda ${0xc110+2*slot+byte:04x}');expect(value>>(8*byte)&255,f'{i}_{slot}_{byte}')
  for pointer in (kind['software_stack']['zp_sp'],kind['software_stack']['zp_fp']):
   for byte in (0,1):code.append(f' lda ${pointer+byte:04x}');expect(base>>(8*byte)&255,f'{i}_{pointer}_{byte}')
  cases.append(dict(input_values=inputs,expected_words=expected,source_main_initializes_original_stack=True))
 code.extend([' lda #5',' sta $c120',' rts','failed:',' lda #2',' sta $c120',' rts']);asm=out/(name+'.asm');asm.write_text('\n'.join(code)+'\n');image=out/(name+'.prg');q=subprocess.run(['../zeropage-tooling/bin/64tass','--m65xx','--cbm-prg','-o',str(image),str(asm)],capture_output=True,text=True);al=out/(name+'.assemble.log');al.write_text(q.stdout+q.stderr);q.check_returncode();assert image.read_bytes()[2:len(raw)]==bytes(boot[2:])and boot[11:]==raw[11:]
 plan=out/(name+'.vice.yaml');template=Path('build/opt-after/round143/vice/known-base.vice.yaml').read_text();plan.write_text(re.sub(r'(?m)^    autostart_prg: .+$','    autostart_prg: '+json.dumps(str(image.resolve())),template).replace('zeropage_stack_known_base','zeropage_static_link_r268_'+name).replace('assert_border','assert_result').replace('start: 53280','start: 49440').replace('end: 53280','end: 49440').replace('equals_hex: "f5"','equals_hex: "05"'))
 env=dict(os.environ,DEVELOPER_DIR='/Library/Developer/CommandLineTools',PATH='/opt/homebrew/Cellar/vice/3.10/bin:'+os.environ['PATH']);q=subprocess.run(['dotnet','build/vice-harness/ViceTasks.Binary/bin/Debug/net8.0/ViceTasks.Binary.dll','run-plan','--plan',str(plan.resolve()),'--no-tui','--close-vice'],capture_output=True,text=True,env=env);log=out/(name+'.run.log');log.write_text(q.stdout+q.stderr);q.check_returncode();response=json.loads(q.stdout);manifest=Path(response['Manifest']);m=json.loads(manifest.read_text(encoding='utf-8-sig'));assert response['Status']==m['status']=='success'and not m['degraded_steps']and all(s['status']=='ok'for s in m['steps']);rows.append(dict(name=name,original=str(original),original_sha256=sha(original),all_original_native_code_data_exact=True,cases=cases,steps=len(m['steps']),manifest=str(manifest)));files.extend([original,load,asm,image,al,plan,log,manifest]);print(name,len(cases),'normal-IRQ cases green',flush=True)
(out/'proof.json').write_text(json.dumps(dict(status='green',rows=rows,source_cases=36,steps=sum(r['steps']for r in rows),method='One settled normal-IRQ four-image36case batch on actual normal CLI XOR-stack and stack-parameter division before/after images. External harness preserves all original code/data except same-width BASIC SYS launcher. Calls actual original main and checks independent output oracles and restored real FP/SP. No source/parameter/nativebody substitution; unwrapped Peddle supplies timing/peaks. All unchanged fullapps transfer prior interactiveVICEbyexactimageidentity only.',sha256={str(p):sha(p)for p in files}),indent=2)+'\n')
