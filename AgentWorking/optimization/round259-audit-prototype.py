"""Unaccepted native feasibility probe; independently reconstruct only8equal ADC operands."""
import json,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from call_calibration_measure import labels
from run_call_calibration import sha
w=Path('build/opt-after/round259');out=w/'prototype';out.mkdir(exist_ok=True);rows=[]
for name in('original','idiomatic'):
 source=Path('build/opt-after/round258/applications')/('tictactoe_'+name+'-after.prg');raw=Path(str(source)+'.asm').read_text();start=raw.index('drawCell:\n');end=raw.index('; zeropage_section_end owner=function:drawCell kind=code',start);body=raw[start:end];newbody=body
 for target,value in [('drawCell_screen',0),('drawCell_screen+1',4),('drawCell_color',0),('drawCell_color+1',216)]:
  old='    adc '+target+'\n';assert newbody.count(old)==2;newbody=newbody.replace(old,'    adc #'+str(value)+'\n')
 after=raw[:start]+newbody+raw[end:];marker='; zeropage_section_end owner=function:drawCell kind=code';after=after.replace(marker,marker+'\n; unaccepted R259 feasibility probe\n    .fill 8,0',1)
 labeltext='for_8_done:\n    lda drawCell_offset\nr259_stage_low:\n    sta zeropage_ptr_value\n    lda drawCell_offset+1\nr259_stage_high:\n    sta zeropage_ptr_value+1';plain='for_8_done:\n    lda drawCell_offset\n    sta zeropage_ptr_value\n    lda drawCell_offset+1\n    sta zeropage_ptr_value+1';assert raw.count(plain)==after.count(plain)==1;bound=[]
 for phase,text in [('before',raw),('after',after)]:
  asm=out/(name+'-'+phase+'.asm');asm.write_text(text.replace(plain,labeltext));prg=out/(name+'-'+phase+'.prg');lab=Path(str(prg)+'.labels');q=subprocess.run(['../zeropage-tooling/bin/64tass','--m65xx','--cbm-prg','--vice-labels','-l',str(lab),'-o',str(prg),str(asm)],capture_output=True,text=True);Path(str(prg)+'.log').write_text(q.stdout+q.stderr);q.check_returncode();assert prg.stat().st_size==source.stat().st_size
  if phase=='before':assert prg.read_bytes()==source.read_bytes()
  bound.append(labels(lab))
 for label,at in bound[0].items():
  if bound[1].get(label)!=at:assert bound[0]['drawCell']<at<bound[0]['drawCell_screen'] and 0<=at-bound[1][label]<=8,(name,label,at,bound[1].get(label))
 oldplan=Path('build/opt-after/round257/native-'+name+'.plan').read_text().splitlines();oldbind=next(r for r in json.load(open('build/opt-after/round257/binding-proof.json'))['rows']if r['name']==name);stage=' '.join(map(str,[oldbind[k]for k in('value_address','source_word_address','owner_id','body_pc','counter_address','trip_count')]));at=oldplan.index(stage);assert oldplan[at-1]=='0';plan=oldplan[:at+1]
 for labs in bound:plan+=['2',f"{labs['r259_stage_low']} 0",f"{labs['r259_stage_high']} 1"]
 (out/(name+'.plan')).write_text('\n'.join(plan)+'\n');rows.append(dict(name=name,before=str(out/(name+'-before.prg')),after=str(out/(name+'-after.prg')),plan=str(out/(name+'.plan')),baseline_sha256=sha(source)))
(w/'prototype-images.json').write_text(json.dumps(dict(status='unaccepted feasibility probe',rows=rows),indent=2)+'\n')
raw=Path('build/opt-after/round257/native.cpp').read_text();assert raw.count('op!=(byte==0||after?0x8d:0x8e)')==1;raw=raw.replace('op!=(byte==0||after?0x8d:0x8e)','op!=0x8d').replace('stageByte^=1;++stageWrites;ZeroPagePeddleMachine::write(at,value);return;','stageByte^=1;++stageWrites;').replace('n!=(s==&a?8:2)','n!=2').replace('a.stageWrites!=36*a.stageGroups','a.stageWrites!=2*a.stageGroups');(w/'native.cpp').write_text(raw)
cmd=['/usr/bin/clang++','-std=c++20','-O2','-Ithird_party/peddle',str(w/'native.cpp'),*[str(Path('third_party/peddle/Peddle')/n)for n in('Peddle.cpp','PeddleDebugger.cpp','PeddleDisassembler.cpp','StrWriter.cpp')],'-o',str(w/'native')];q=subprocess.run(cmd,capture_output=True,text=True);(w/'native-build.log').write_text(q.stdout+q.stderr);q.check_returncode()
for row in rows:
 args=[str(w/'native'),row['before'],row['after'],row['plan'],'renderer',str(w/('prototype-'+row['name']+'-renderer.jsonl'))];q=subprocess.run(args,capture_output=True,text=True);(w/('prototype-'+row['name']+'-renderer.log')).write_text(q.stdout);(w/('prototype-'+row['name']+'-renderer-diagnostics.log')).write_text(q.stderr);q.check_returncode();result=json.loads(q.stdout);assert result['status']=='green';row['renderer']=result;print(row['name'],result,flush=True)
(w/'prototype-results.json').write_text(json.dumps(dict(status='unaccepted feasibility probe',rows=rows,method='Actual accepted R258 complete app images, exactly8ADCs changed from owned full pointer formal bytes to their closed source constant values,8Bfixedfill. Native full source/call/typed formal/rawCPU/flags/orderedwrites/IO/finalRAM/HW/realJSR/RTS checker. Both phases already contain R257, so each has2actual scratch publications; these writes are now also journaled instead of filtered. No new mode or flag masks. Prototype is not a normal compiler emission or accepted round.'),indent=2)+'\n')
