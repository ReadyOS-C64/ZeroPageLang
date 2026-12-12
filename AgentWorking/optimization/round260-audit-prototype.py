"""Unaccepted address-component reuse feasibility probe, actual retained apps."""
import json,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts')
from call_calibration_measure import labels
from run_call_calibration import sha
w=Path('build/opt-after/round260');out=w/'prototype';out.mkdir(exist_ok=True);rows=[]
for name in('original','idiomatic'):
 source=Path('build/opt-after/round259/applications')/('tictactoe_'+name+'-after.prg');raw=Path(str(source)+'.asm').read_text();lines=raw.splitlines();new=[];skip=set();sites=[]
 for i,line in enumerate(lines):
  if line.strip()=='ldx drawCell_offset+1':
   assert lines[i-1].strip()=='sta (zeropage_ptr_tmp),y'
   assert lines[i+4].strip()=='sta zeropage_ptr_tmp'
   assert lines[i+8].strip()=='ldy #0'
   skip.update([i,i+4,i+8]);sites.append(i+4)
 assert len(sites)==2
 for i,line in enumerate(lines):
  if i not in skip:new.append(line)
 newraw='\n'.join(new)+'\n';marker='; zeropage_section_end owner=function:drawCell kind=code';newraw=newraw.replace(marker,marker+'\n; unaccepted R260 address reuse probe\n    .fill 14,0',1)
 bound=[]
 for phase,text in [('before',raw),('after',newraw)]:
  if phase=='before':
   ls=text.splitlines()
   for site in reversed(sites):ls.insert(site,'r260_redundant_'+str(site)+':')
   text='\n'.join(ls)+'\n'
  plain='for_8_done:\n    lda drawCell_offset\n    sta zeropage_ptr_value\n    lda drawCell_offset+1\n    sta zeropage_ptr_value+1';labeled=plain.replace('    sta zeropage_ptr_value\n','r260_stage_low:\n    sta zeropage_ptr_value\n').replace('    sta zeropage_ptr_value+1','r260_stage_high:\n    sta zeropage_ptr_value+1');assert text.count(plain)==1;text=text.replace(plain,labeled)
  asm=out/(name+'-'+phase+'.asm');asm.write_text(text);prg=out/(name+'-'+phase+'.prg');lab=Path(str(prg)+'.labels');q=subprocess.run(['../zeropage-tooling/bin/64tass','--m65xx','--cbm-prg','--vice-labels','-l',str(lab),'-o',str(prg),str(asm)],capture_output=True,text=True);Path(str(prg)+'.log').write_text(q.stdout+q.stderr);q.check_returncode();assert prg.stat().st_size==source.stat().st_size
  if phase=='before':assert prg.read_bytes()==source.read_bytes()
  bound.append(labels(lab))
 for label,at in bound[0].items():
  if label.startswith('r260_redundant_'):continue
  if bound[1].get(label)!=at:assert bound[0]['drawCell']<at<bound[0]['drawCell_screen']and 0<=at-bound[1][label]<=14,(name,label,at,bound[1].get(label))
 oldplan=Path('build/opt-after/round259/prototype')/(name+'.plan');plan=oldplan.read_text().splitlines()[:-6]
 for labs in bound:plan+=['2',f"{labs['r260_stage_low']} 0",f"{labs['r260_stage_high']} 1"]
 plan+=['2',*[str(bound[0]['r260_redundant_'+str(site)])for site in sites]]
 (out/(name+'.plan')).write_text('\n'.join(plan)+'\n');rows.append(dict(name=name,before=str(out/(name+'-before.prg')),after=str(out/(name+'-after.prg')),plan=str(out/(name+'.plan')),baseline_sha256=sha(source),redundant_write_sites=[bound[0]['r260_redundant_'+str(site)]for site in sites]))
(w/'prototype-images.json').write_text(json.dumps(dict(status='unaccepted feasibility probe',rows=rows),indent=2)+'\n')
raw='#include <set>\n'+Path('build/opt-after/round259/native-final.cpp').read_text();raw=raw.replace(' unsigned origin,limit,pc,op,',' std::set<unsigned>redundantSites;uint64_t redundantWrites=0;\n unsigned origin,limit,pc,op,')
needle='   if(privateScratch[at]){++scratchWriteEvents;';assert raw.count(needle)==1
raw=raw.replace(needle,'   bool redundant=redundantSites.count(pc);if(redundant){if(after||op!=0x85||at!=0xfb||value!=memory[at])valid=false;++redundantWrites;}\n   if(redundant){}else if(privateScratch[at]){++scratchWriteEvents;')
needle=' std::vector<std::pair<unsigned,unsigned>>data;';assert raw.count(needle)==1
raw=raw.replace(needle,' if(!(plan>>n)||n!=2)return 4;for(unsigned i=0;i<n;++i){unsigned pc;if(!(plan>>pc)||!a.redundantSites.insert(pc).second)return 4;}\n'+needle)
raw=raw.replace(' std::printf("{\\"status\\":\\"green\\",',' std::fprintf(stderr,"redundant equal actual P-low writes omitted: %llu/%llu\\n",(unsigned long long)a.redundantWrites,(unsigned long long)b.redundantWrites);\n std::printf("{\\"status\\":\\"green\\",')
(w/'native.cpp').write_text(raw)
q=subprocess.run(['/usr/bin/clang++','-std=c++20','-O2','-Ithird_party/peddle',str(w/'native.cpp'),*[str(Path('third_party/peddle/Peddle')/n)for n in('Peddle.cpp','PeddleDebugger.cpp','PeddleDisassembler.cpp','StrWriter.cpp')],'-o',str(w/'native')],capture_output=True,text=True);(w/'native-build.log').write_text(q.stdout+q.stderr);q.check_returncode()
for row in rows:
 q=subprocess.run([str(w/'native'),row['before'],row['after'],row['plan'],'renderer',str(w/('prototype-'+row['name']+'-renderer.jsonl'))],capture_output=True,text=True);(w/('prototype-'+row['name']+'-renderer.log')).write_text(q.stdout);(w/('prototype-'+row['name']+'-renderer-diagnostics.log')).write_text(q.stderr);q.check_returncode();row['renderer']=json.loads(q.stdout);print(row['name'],row['renderer'],flush=True)
(w/'prototype-results.json').write_text(json.dumps(dict(status='unaccepted feasibility probe',rows=rows,method='Actual R259 apps; only two redundant high-X/low-P/Y packets removed,14Bfixedfill. Actual old dropped STA sites must write equal already-present P-low bytes, no CPU/read substitution; all other ordered writes, raw source CPU/flags/full params/real calls/ownreturn/memory/IO/HW compare. No target gain accepted before normal compiler binding.'),indent=2)+'\n')
