"""Batch normal-IRQ C64 checks of exact changed bodies and stack controls."""
import json,os,re,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from call_calibration_measure import labels
from byte_call_protocol import oracle as byte_oracle
from call_calibration_protocol import oracle as word_oracle
w=Path('build/opt-after/round232');out=w/'vice';out.mkdir(exist_ok=True);rows=[];files=[Path(__file__)]
builds=json.loads((w/'benchmark-builds.json').read_text())['rows']
inputs=[]
for r in builds:
 if r['workload']=='affine_sum':
  for phase in(['before','after']if r['abi']=='stack'else['after']):
   inputs.append(dict(name='affine-'+r['abi']+'-'+phase,original=r['phases'][phase]['artifact'],kind='affine_sum',row=dict(software_stack=dict(base=0xc8f9))if r['abi']=='stack'else{}))
 elif r['abi']=='static':inputs.append(dict(name='mask-static',original=r['phases']['after']['artifact'],kind='mixed_compare',row={}))
inputs.append(dict(name='recursive-relative-after',original=str(w/'relative/after.prg'),kind='relative',row={}))
for item in inputs:
 name=item['name'];original=Path(item['original']);raw=original.read_bytes();lab=labels(Path(str(original)+'.labels'));assert raw[:2]==b'\x01\x08'and raw[7:11]==b'2061'and 2049+len(raw)-2<0x2000
 boot=bytearray(raw);boot[7:11]=b'8192';load=out/(name+'-boot.prg');load.write_bytes(boot);code=['* = $0801','.binary '+json.dumps(str(load.resolve()))+', 2','* = $2000','harness:','    cld','    lda #0','    sta $c120'];cases=[]
 def expect(value,reg,serial):
  code.extend([f'    {reg} #{value}',f'    beq okay_{serial}','    jmp failed',f'okay_{serial}:'])
 r=item['row']
 if item.get('kind')=='fixture':
  code.append(f'    jsr ${lab["main"]:04x}');expect(item['expected_ax']&255,'cmp','f_a');expect(item['expected_ax']>>8,'cpx','f_x')
  equates=Path(str(original)+'.asm').read_text()
  for symbol,value in item['pointer_words'].items():
   addr=int(re.search(r'(?m)^'+symbol+r' = \$([0-9a-f]+)$',equates)[1],16)
   for byte in(0,1):code.append(f'    lda ${addr+byte:04x}');expect(value>>(8*byte)&255,'cmp',symbol+str(byte))
  cases.append(dict(complete_original_main=True,all_source_assertions_independently_validated_in_native_certificate=True,expected_final_ax=item['expected_ax'],expected_pointer_words=item['pointer_words']))
 elif item.get('kind')=='relative':
  tuples=[(0,0,0),(65535,1,1),(32768,32767,2),(33025,65280,3),(255,256,3),(256,255,2),(65534,65535,1),(1,32768,0),(65535,65535,3)]
  for i,(a,b,n)in enumerate(tuples):
   values=(a&255,a>>8,b&255,b>>8,n)
   for offset,value in enumerate(values):code.extend([f'    lda #{value}',f'    sta ${0xc100+offset:04x}'])
   code.append(f'    jsr ${lab["main"]:04x}');expected=(a+b+b+a)&65535
   for _ in range(n):expected=(expected+b-a)&65535
   for byte in(0,1):code.append(f'    lda ${0xc110+byte:04x}');expect(expected>>(8*byte)&255,'cmp',f'rel_{i}_{byte}')
   cases.append(dict(a=a,b=b,depth=n,expected_word=expected,complete_original_main=True))
 elif item.get('kind')in('affine_sum','mixed_compare'):
  equates=Path(str(original)+'.asm').read_text();kind=item['kind']
  tuples=[(0,0),(65535,1),(32768,2),(32767,3),(33025,7),(65534,16),(65280,127),(255,254),(65535,255)]if kind=='affine_sum'else[(0,0),(0,255),(1,0),(127,128),(128,127),(255,255),(256,255),(257,1),(511,255),(32767,255),(32768,0),(33025,255),(65280,128),(65534,254),(65535,255),(65535,0)]
  for i,(word,byte)in enumerate(tuples):
   if stack:=r.get('software_stack'):
    for symbol in('zeropage_stack_sp','zeropage_stack_fp'):
     addr=int(re.search(r'(?m)^'+symbol+r' = \$([0-9a-f]+)$',equates)[1],16)
     for offset,value in((0,stack['base']&255),(1,stack['base']>>8)):code.extend([f'    lda #{value}',f'    sta ${addr+offset:04x}'])
   values={0:byte,2:word&255,3:word>>8}if kind=='affine_sum'else{0:word&255,1:word>>8,2:byte}
   for offset,value in values.items():code.extend([f'    lda #{value}',f'    sta ${0xc100+offset:04x}'])
   code.append(f'    jsr ${lab["benchmark"]:04x}')
   if kind=='affine_sum':expected=b''.join(((word+sum(a*j+b for j in range(byte)))&65535).to_bytes(2,'little')for a,b in[(3,7),(7,509),(256,65535)])
   else:
    mask=lambda a,b:int(a==b)+2*int(a!=b)+4*int(a<b)+8*int(a<=b)+16*int(a>b)+32*int(a>=b)
    expected=bytes([mask(word,byte),mask(byte,word)])
   for offset,value in enumerate(expected):code.append(f'    lda ${0xc110+offset:04x}');expect(value,'cmp',f'a{i}_{offset}')
   cases.append(dict(word=word,byte=byte,expected_bytes=list(expected),original_real_call_prefixes=True))
 elif r:
  equates=Path(str(original)+'.asm').read_text()
  for i,(seed,sample,count)in enumerate(([(0,0,0),(255,63,1),(128,64,2),(127,127,3),(17,128,7),(129,159,16),(254,160,127),(255,0,254),(255,255,255)]if r['workload'].startswith('byte_')else[(0,0,0),(65535,0,1),(32768,0,2),(32767,0,3),(33025,0,7),(65534,0,16),(65280,0,127),(255,0,254),(65535,0,255)])):
   expected=byte_oracle(r['workload'],seed,sample,count)if r['workload'].startswith('byte_')else word_oracle(r['workload'],seed,count,sample);cases.append(dict(seed=seed,sample=sample,count=count,expected=expected))
   if stack:=r.get('software_stack'):
    for symbol in('zeropage_stack_sp','zeropage_stack_fp'):
     m=re.search(r'(?m)^'+symbol+r' = \$([0-9a-fA-F]+)$',equates);assert m;addr=int(m[1],16)
     for offset,value in((0,stack['base']&255),(1,stack['base']>>8)):code.extend([f'    lda #{value}',f'    sta ${addr+offset:04x}'])
   values=(seed,sample,count)if r['workload'].startswith('byte_')else(seed&255,seed>>8,sample,count)if r['workload']=='branch'else(seed&255,seed>>8,count)
   for offset,value in enumerate(values):code.extend([f'    lda #{value}',f'    sta ${0xc100+offset:04x}'])
   code.append(f'    jsr ${lab["benchmark"]:04x}')
   for byte in(0,1):code.append(f'    lda ${0xc110+byte:04x}');expect(expected>>(8*byte)&255,'cmp',str(i)+'_'+str(byte))
 code.extend(['    lda #5','    sta $c120','    rts','failed:','    lda #2','    sta $c120','    rts']);asm=out/(name+'.asm');asm.write_text('\n'.join(code)+'\n');image=out/(name+'.prg')
 q=subprocess.run(['../zeropage-tooling/bin/64tass','--m65xx','--cbm-prg','-o',str(image),str(asm)],capture_output=True,text=True);al=out/(name+'.assemble.log');al.write_text(q.stdout+q.stderr);q.check_returncode();wrapped=image.read_bytes();assert wrapped[2:len(raw)]==bytes(boot[2:])and boot[2:7]==raw[2:7]and boot[11:]==raw[11:]
 plan=out/(name+'.vice.yaml');template=Path('build/opt-after/round143/vice/known-base.vice.yaml').read_text();plan.write_text(re.sub(r'(?m)^    autostart_prg: .+$','    autostart_prg: '+json.dumps(str(image.resolve())),template).replace('zeropage_stack_known_base','zeropage_ram_reload_r219_'+name).replace('assert_border','assert_result').replace('start: 53280','start: 49440').replace('end: 53280','end: 49440').replace('equals_hex: "f5"','equals_hex: "05"'))
 env=dict(os.environ,DEVELOPER_DIR='/Library/Developer/CommandLineTools',PATH='/opt/homebrew/Cellar/vice/3.10/bin:'+os.environ['PATH']);q=subprocess.run(['dotnet','build/vice-harness/ViceTasks.Binary/bin/Debug/net8.0/ViceTasks.Binary.dll','run-plan','--plan',str(plan.resolve()),'--no-tui','--close-vice'],capture_output=True,text=True,env=env);log=out/(name+'.run.log');log.write_text(q.stdout+q.stderr);q.check_returncode();response=json.loads(q.stdout);manifest=Path(response['Manifest']);m=json.loads(manifest.read_text(encoding='utf-8-sig'));assert response['Status']==m['status']=='success'and not m['degraded_steps']and all(s['status']=='ok'for s in m['steps'])
 rows.append(dict(name=name,original=str(original),original_sha256=sha(original),all_original_native_code_data_exact=True,cases=cases,steps=len(m['steps']),manifest=str(manifest)));files.extend([original,load,asm,image,al,plan,log,manifest]);print(name,len(cases),'normal-IRQ oracles green',flush=True)
assert sum(len(r['cases'])for r in rows)==52
(out/'proof.json').write_text(json.dumps(dict(status='green',source_cases=52,steps=sum(r['steps']for r in rows),rows=rows,method='Both actual old/current changed stack sum images, unchanged current static sum/comparison controls, plus current full recursive relative-FP main: five exact original native images/52cases/10normalIRQsteps. Original code/data exact under same-width SYS/external harness; all original source argument prefixes and real calls retained. Independent wrapping word/count/recursive oracles. Peddle uses original unwrapped images for performance; no C64 wallclock/full-app gain claim.',sha256={str(p):sha(p)for p in files}),indent=2)+'\n')
