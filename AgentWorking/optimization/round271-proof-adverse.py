import json,subprocess,hashlib
from pathlib import Path
w=Path('build/opt-after/round271');out=w/'adverse';out.mkdir(exist_ok=True);row=json.load(open(w/'binding-proof.json'))['rows'][0];source=Path(row['normal_images'][1]+'.asm').read_text();prefix='zeropage_loop_inline_drawCell_pixelOffset_8_';start=source.index(prefix+'entry:');end=source.index(prefix+'done:',start);scope=source[start:end];faults=[('guard_adc','    adc #1\n','    adc #2\n','adverse-early'),('guard_cmp','    cmp #10\n','    cmp #11\n','adverse-early'),('seed_high','    ldx pixelOffset_base+1\n','    ldx pixelOffset_base\n','adverse-early'),('fast_join','    jmp '+prefix+'done\n','    jmp '+prefix+'seed\n','adverse-early'),('cold_call','    jsr pixelOffset\n','    jmp pixelOffset\n','adverse-deci'),('stride','    .byte 0,1,1,38,1,1,38,1,1','    .byte 0,1,1,37,1,1,38,1,1','adverse-early')]
sha=lambda p:hashlib.sha256(Path(p).read_bytes()).hexdigest()
def assemble(name,text,reference):
 asm=out/(name+'.asm');asm.write_text(text);image=out/(name+'.prg');q=subprocess.run(['../zeropage-tooling/bin/64tass','--m65xx','--cbm-prg','--vice-labels','-l',str(image)+'.labels','-o',str(image),str(asm)],capture_output=True,text=True);Path(str(image)+'.log').write_text(q.stdout+q.stderr);q.check_returncode();assert image.stat().st_size==Path(reference).stat().st_size;return image
records=[]
for name,a,b,mode in faults:
 if name=='stride':assert source.count(a)==1;changed=source.replace(a,b)
 else:assert a in scope;changed=source[:start]+scope.replace(a,b,1)+source[end:]
 image=assemble(name,changed,row['after']);assert image.read_bytes()!=Path(row['after']).read_bytes();q=subprocess.run([str(w/'native'),row['before'],str(image),row['plan'],mode],capture_output=True,text=True);(out/(name+'.log')).write_text(q.stdout+q.stderr);assert q.returncode==5 and 'native failure' in q.stderr;records.append(dict(name=name,mode=mode,image=str(image),sha256=sha(image),rejected=True));print(name,'real opcode fault rejected',flush=True)
base=(w/'native.cpp').read_text();noguard=base.replace('if(at>=0x100&&at<0x200){std::fprintf(stderr,"explicit raw hardware observer','if(false&&at>=0x100&&at<0x200){std::fprintf(stderr,"explicit raw hardware observer');assert noguard!=base
# A real equal-value native hardware observer in both programs: index227 equals
# the untouched0105 initial byte for this retained SP241 case. No CPU repair.
images=[]
for phase in ['before','after']:
 raw=Path(row['normal_images'][0 if phase=='before'else 1]+'.asm').read_text();assert '    lda drawCell_index\n'in raw;raw=raw.replace('    lda drawCell_index\n','    lda $0105\n',1);images.append(assemble('observer-'+phase,raw,row[phase]))
q=subprocess.run([str(w/'native'),*map(str,images),row['plan'],'adverse-observer'],capture_output=True,text=True);(out/'observer-rejection.log').write_text(q.stdout+q.stderr);assert q.returncode==5 and 'explicit raw hardware observer'in q.stderr
for name,text in [('observer-disabled',noguard),('metadata-fault',base.replace('  // Rebuild each last writer', '''  for(unsigned i=0;i<256;++i)if(b.last[i].kind==1){b.last[i].site^=1;break;}
  std::fprintf(stderr,"metadata fault with raw CPU equality %u\\n",a.cpu()==b.cpu());
  // Rebuild each last writer'''))]:
 cpp=out/(name+'.cpp');cpp.write_text(text);binary=out/name;cmd=['/usr/bin/clang++','-std=c++20','-O2','-Ithird_party/peddle',str(cpp),*[str(Path('third_party/peddle/Peddle')/n)for n in ['Peddle.cpp','PeddleDebugger.cpp','PeddleDisassembler.cpp','StrWriter.cpp']],'-o',str(binary)];q=subprocess.run(cmd,capture_output=True,text=True);(out/(name+'.build.log')).write_text(q.stdout+q.stderr);q.check_returncode();args=[*map(str,images),row['plan'],'adverse-observer']if name=='observer-disabled'else[row['before'],row['after'],row['plan'],'adverse-early'];q=subprocess.run([str(binary),*args],capture_output=True,text=True);(out/(name+'.log')).write_text(q.stdout+q.stderr)
 if name=='observer-disabled':q.check_returncode();assert json.loads(q.stdout)['pairs']==1
 else:assert q.returncode==5 and 'metadata fault with raw CPU equality 1'in q.stderr
 print(name,'control green'if name=='observer-disabled'else'rejected with equal CPU',flush=True)
(out/'proof.json').write_text(json.dumps(dict(status='green',actual_opcode_faults=records,equal_value_hardware_observer_rejections=1,guard_disabled_controls=1,separate_equal_cpu_provenance_faults=1,native_engine_sha256=sha(w/'native'),method='Six independently assembled actual native faults, real source-bound before/after operands including equal-value early HW read rejected while only that guard-disabled control passes; separate metadata-only last-writer fault leaves raw CPU and bytes intact and fails the independently rebuilt own hardware journal. Mutants/controls never enter performance totals.'),indent=2)+'\n')
