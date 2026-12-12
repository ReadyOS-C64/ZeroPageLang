"""Cross-check newly understood widths and selected bytes with pinned 64tass."""
from pathlib import Path
import json,subprocess
w=Path('build/opt-after/round262');rows=[]
cases=[('lda $c000-1,x','lda $bfff,x'),('ldx $c000+1,y','ldx $c001,y'),('lda @w $100-1,x','lda @w $ff,x'),('lda $8000-1+2,y','lda $8001,y'),('ldy $0200+255,x','ldy $02ff,x'),('inc $ffff-1,x','inc $fffe,x'),('.byte <$0400,<$0428,>$0400,>$0428','.byte 0,40,4,4'),('.byte <$ffff,>$ffff','.byte 255,255')]
for i,(expr,literal)in enumerate(cases):
 images=[]
 for label,text in [('expression',expr),('literal',literal)]:
  asm=w/'assembler'/str(i)/(label+'.asm');asm.parent.mkdir(parents=True,exist_ok=True);asm.write_text('* = $2000\n'+text+'\n');prg=asm.with_suffix('.prg');q=subprocess.run(['../zeropage-tooling/bin/64tass','--m65xx','--cbm-prg','-o',str(prg),str(asm)],capture_output=True,text=True);asm.with_suffix('.log').write_text(q.stdout+q.stderr);q.check_returncode();images.append(prg.read_bytes())
 assert images[0]==images[1];assert len(images[0])==(6 if i==6 else 4 if i==7 else 5)
 rows.append(dict(expression=expr,canonical=literal,image=list(images[0]),bytes=len(images[0])-2))
(w/'assembler-addresses.json').write_text(json.dumps(dict(status='green',rows=rows,method='Eight actual pinned 64tass expression-vs-literal whole PRG pairs,3Babsolute indexed instructions including forced-wordFF and NMOS modes,4/2numeric low-high table bytes. No opcode effects or source syntax permission inferred from width.'),indent=2)+'\n');print('Eight exact 64tass address/table pairs green',flush=True)
