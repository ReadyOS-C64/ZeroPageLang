import json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from call_calibration_measure import labels
w=Path('build/opt-after/round255');rows=[]
for name in('original','idiomatic'):
 old=w/'applications'/('tictactoe_'+name+'-before.prg');new=w/'applications'/('tictactoe_'+name+'-after.prg');lab=labels(Path(str(new)+'.labels'));ol=labels(Path(str(old)+'.labels'));image=old.read_bytes();lo=ol['for_8_body'];hi=ol['zeropage_regional_inline_drawCell_glyphFilled_entry'];packet=b'\x20'+ol['pixelOffset'].to_bytes(2,'little');sites=[pc for pc in range(lo,hi)if image[pc-0x801+2:pc-0x801+5]==packet];assert len(sites)==1
 plan=Path('build/opt-after/round254/native-'+name+'.plan').read_text().splitlines();p=lab['zeropage_regional_inline_drawCell_glyphFilled_entry'];d=lab['zeropage_regional_inline_drawCell_glyphFilled_done'];count=int(plan[0]);idx=1
 for _ in range(count):params=int(plan[idx].split()[3]);idx+=params+1
 idx+=1;code_ranges=int(plan[idx]);idx+=1+code_ranges;scratch=int(plan[idx]);idx+=1+scratch;plan[idx]=f'0 21 {p} {d}'
 for at in range(idx+3,idx+3+int(plan[idx+2])):
  parts=plan[at].split();parts[0]=parts[1];plan[at]=' '.join(parts)
 prefix='zeropage_loop_step_drawCell_pixelOffset_8_';entry=lab[prefix+'entry'];end=lab[prefix+'steps']+9;native=w/('native-'+name+'.plan');native.write_text('\n'.join(plan)+'\n'+f"{entry} {end} {lab['pixelOffset_offset']} {sites[0]}\n");rows.append(dict(name=name,entry=entry,end=end,call_pc=sites[0],cache=lab['pixelOffset_offset'],native_plan=str(native)))
(w/'native-plans.json').write_text(json.dumps(dict(status='green',rows=rows),indent=2)+'\n')
