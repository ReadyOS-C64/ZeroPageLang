"""Explicit original-assembly packing profitability probe, not normal compiler gain."""
import json,re,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from call_calibration_measure import labels
w=Path('build/opt-after/round252');out=w/'prototype';out.mkdir(exist_ok=True);rows=[]
for name in('original','idiomatic'):
 old=Path('build/opt-after/round251/applications')/('tictactoe_'+name+'-after.prg');text=Path(str(old)+'.asm').read_text();lab=labels(Path(str(old)+'.labels'));start=text.index('; zeropage_section_end owner=function:glyphFilled kind=code');end=text.index('; zeropage_section_begin owner=function:glyphFilled kind=static_frame',start);tail=text[start:end];fills=list(re.finditer(r'(?m)^    \.fill (\d+),0$',tail));budget=sum(int(m[1])for m in fills);assert budget==73
 # Actual final global word-lookup pair, independently found from emitted names.
 candidates=re.findall(r'(?m)^(zeropage_lookup_\d+_lo):\n(    \.byte [^\n]+)\n(zeropage_lookup_\d+_hi):\n(    \.byte [^\n]+)',text);low,lo,high,hi=candidates[-1];assert len(lo.split(','))==len(hi.split(','))==8
 first=text.index(low+':\n'+lo);last=first+len(low+':\n'+lo+'\n'+high+':\n'+hi+'\n');payload=text[first:last];text=text[:first]+text[last:]
 packed='zeropage_packed_rodata_0';packet=f'; packed_rodata_begin name={packed} budget={budget}\n{packed}:\n    .fill (($20 - (* & $1f)) & $1f),0\n; zeropage_section_begin owner=compiler:{packed} kind=rodata lifetime=static address=near\n{packed}_guard:\n    .byte 0\n'+payload+f'; zeropage_section_end owner=compiler:{packed} kind=rodata\n    .fill {budget} - (* - {packed}),0\n; packed_rodata_end name={packed}\n'
 start=text.index('; zeropage_section_end owner=function:glyphFilled kind=code');end=text.index('; zeropage_section_begin owner=function:glyphFilled kind=static_frame',start);tail=text[start:end];tail=re.sub(r'(?m)^    \.fill \d+,0\n','',tail);text=text[:start]+tail+packet+text[end:]
 src=out/(name+'.asm');dest=out/(name+'.prg');src.write_text(text);q=subprocess.run(['../zeropage-tooling/bin/64tass','--m65xx','--cbm-prg','--vice-labels','-l',str(dest)+'.labels','-o',str(dest),str(src)],capture_output=True,text=True);Path(str(dest)+'.log').write_text(q.stdout+q.stderr);q.check_returncode();newlab=labels(Path(str(dest)+'.labels'));assert old.stat().st_size-dest.stat().st_size==16
 for k,v in lab.items():
  if k not in(low,high):assert newlab[k]==v,(name,k,v,newlab[k])
 assert newlab[packed+'_guard']%32==0 and newlab[low]==newlab[packed+'_guard']+1 and newlab[high]==newlab[low]+8
 assert newlab[high]+7-newlab[packed] < budget and newlab[low]//256==(newlab[high]+7)//256
 a,b=old.read_bytes(),dest.read_bytes();origin=int.from_bytes(a[:2],'little');image=lambda raw,at,n:raw[at-origin+2:at-origin+2+n]
 for label in(low,high):assert image(a,lab[label],8)==image(b,newlab[label],8)
 rows.append(dict(name=name,before=str(old),after=str(dest),tables=[low,high],table_bytes=16,before_size=len(a),after_size=len(b),before_addresses=[lab[low],lab[high]],after_addresses=[newlab[low],newlab[high]],budget=budget,payload=packet,asm_sha256=sha(src),image_sha256=sha(dest)));print(name,'actual packed probe',len(a),'->',len(b),'all original non-table labels fixed',flush=True)
(out/'images.json').write_text(json.dumps(dict(status='experimental',rows=rows,method='Explicit assembly-only relocation of final word-lookup pair into73old glyph tail bytes.32byte aligned prefix prevents indexed page penalties. All original functions/frames/non-table labels fixed,16fewer loaded bytes. Original full-source/native guard/immutability/new normal CLI proof still required before accepting compiler optimization.'),indent=2)+'\n')
