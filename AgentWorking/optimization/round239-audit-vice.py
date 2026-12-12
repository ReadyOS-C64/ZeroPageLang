"""One final IRQ/KERNAL batch: real nested frames and both retained ABI pairs."""
import json,os,re,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from call_calibration_measure import labels
from call_calibration_protocol import oracle
from byte_call_protocol import oracle as byte_oracle
w=Path('build/opt-after/round239');out=w/'vice';out.mkdir(exist_ok=True);assert json.load(open(w/'native-proof.json'))['status']=='green';assert json.load(open(w/'final-emission-proof.json'))['status']=='green';assert json.load(open(w/'adverse-proof.json'))['status']=='green';rows=[];files=[Path(__file__)];bindings=json.load(open(w/'emission-proof.json'))['rows'];finals=json.load(open(w/'final-emission-proof.json'))['rows']
def image(name,phase):
 r=next(r for r in bindings if r['name']==name)
 return Path(r['before'])if phase=='before'else Path(next(p['final_artifact']for p in finals if p['reference']==r['after']))
tasks=[('nested-before',image('zeropage-stack-nested','before'),'nested',0xc800),('nested-after',image('zeropage-stack-nested','after'),'nested',0xc800),('byte-nested',image('zeropage-byte-stack-byte_nested','after'),'byte_nested',0xc800),('affine-stack',image('paired-affine_sum-stack','after'),'affine_sum',0xc8f9),('compare-stack',image('paired-mixed_compare-stack','after'),'mixed_compare',0xc8ff)]
def relation(a,b):return int(a==b)+2*int(a!=b)+4*int(a<b)+8*int(a<=b)+16*int(a>b)+32*int(a>=b)
for name,original,kind,base in tasks:
 raw=original.read_bytes();lab=labels(Path(str(original)+'.labels'));assert raw[:2]==b'\1\10'and raw[7:11]==b'2061'and 2049+len(raw)-2<0x2000
 boot=bytearray(raw);boot[7:11]=b'8192';load=out/(name+'-boot.prg');load.write_bytes(boot);code=['*=$0801','.binary '+json.dumps(str(load.resolve()))+',2','*=$2000','harness:',' cld',' lda #0',' sta $c120'];cases=[]
 def expect(value,serial):code.extend([f' cmp #{value}',f' beq okay_{serial}',' jmp failed',f'okay_{serial}:'])
 equates=Path(str(original)+'.asm').read_text()
 for i,(seed,count)in enumerate([(0,0),(65535,1),(32768,2),(32767,3),(33025,7),(65534,16),(65280,127),(255,254),(65535,255)]):
  sample=(63+i*17)&255
  if kind=='affine_sum':
   values=(count,0x83,seed&255,seed>>8);expected=[]
   for slope,bias in((3,7),(7,509),(256,65535)):
    result=seed
    for j in range(count):result=(result+slope*j+bias)&65535
    expected.extend(result.to_bytes(2,'little'))
  elif kind=='mixed_compare':values=(seed&255,seed>>8,count);expected=[relation(seed,count),relation(count,seed)]
  else:
   result=byte_oracle(kind,seed&255,sample,count)if kind.startswith('byte_')else oracle(kind,seed,count);values=(seed&255,sample,count)if kind.startswith('byte_')else(seed&255,seed>>8,count);expected=list(result.to_bytes(2,'little'))
  for offset,x in enumerate(values):code.extend([f' lda #{x}',f' sta ${0xc100+offset:04x}'])
  code.append(f' jsr ${lab["main"]:04x}')
  for byte,x in enumerate(expected):code.append(f' lda ${0xc110+byte:04x}');expect(x,f'{i}_{byte}')
  for symbol in('zeropage_stack_sp','zeropage_stack_fp'):
   address=int(re.search(r'(?m)^'+symbol+r' = \$([0-9a-f]+)$',equates)[1],16)
   for byte in(0,1):code.append(f' lda ${address+byte:04x}');expect(base>>(8*byte)&255,f'{i}_{symbol}_{byte}')
  cases.append(dict(seed=seed&255 if kind.startswith('byte_')else seed,sample=sample,count=count,expected_bytes=expected))
 code.extend([' lda #5',' sta $c120',' rts','failed:',' lda #2',' sta $c120',' rts']);asm=out/(name+'.asm');asm.write_text('\n'.join(code)+'\n');target=out/(name+'.prg');q=subprocess.run(['../zeropage-tooling/bin/64tass','--m65xx','--cbm-prg','-o',str(target),str(asm)],capture_output=True,text=True);al=out/(name+'.assemble.log');al.write_text(q.stdout+q.stderr);q.check_returncode();assert target.read_bytes()[2:len(raw)]==bytes(boot[2:])and boot[11:]==raw[11:]
 plan=out/(name+'.vice.yaml');template=Path('build/opt-after/round143/vice/known-base.vice.yaml').read_text();plan.write_text(re.sub(r'(?m)^    autostart_prg: .+$','    autostart_prg: '+json.dumps(str(target.resolve())),template).replace('zeropage_stack_known_base','zeropage_transient_stack_r239_'+name).replace('assert_border','assert_result').replace('start: 53280','start: 49440').replace('end: 53280','end: 49440').replace('equals_hex: "f5"','equals_hex: "05"'))
 env=dict(os.environ,DEVELOPER_DIR='/Library/Developer/CommandLineTools',PATH='/opt/homebrew/Cellar/vice/3.10/bin:'+os.environ['PATH']);q=subprocess.run(['dotnet','build/vice-harness/ViceTasks.Binary/bin/Debug/net8.0/ViceTasks.Binary.dll','run-plan','--plan',str(plan.resolve()),'--no-tui','--close-vice'],capture_output=True,text=True,env=env);log=out/(name+'.run.log');log.write_text(q.stdout+q.stderr);q.check_returncode();response=json.loads(q.stdout);manifest=Path(response['Manifest']);m=json.loads(manifest.read_text(encoding='utf-8-sig'));assert response['Status']==m['status']=='success'and not m['degraded_steps']and all(s['status']=='ok'for s in m['steps']);rows.append(dict(name=name,original=str(original),original_sha256=sha(original),all_original_code_data_exact=True,cases=cases,steps=len(m['steps']),manifest=str(manifest)));files.extend([original,load,asm,target,al,plan,log,manifest]);print(name,len(cases),'normal-IRQ cases green',flush=True)
(out/'proof.json').write_text(json.dumps(dict(status='green',rows=rows,source_cases=45,steps=sum(r['steps']for r in rows),method='One settled normal IRQ/KERNAL five-image batch,45original complete-source cases. SavedR238nested and final normal CLInested/byte plus both first-class affine/mixed comparison stack sources with original custom ZP and page-crossing arenas. External harness changes only same-width BASIC SYS and retains original native code/data byte-exact, calls actual normal main; independent full output bytes and final configured FP/SP base assertions. Native exact writes/call-boundary proof is separate; Peddle supplies timings. Both full games/Spreadsheet unchanged, their accepted R238 interactive proof remains historical, not rerun.',sha256={str(p):sha(p)for p in files}),indent=2)+'\n')
