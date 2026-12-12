"""Bounded recurrence experiment; not a production compiler or accepted optimization."""
import json,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
w=Path('build/opt-after/round255');folder=w/'expected';folder.mkdir(exist_ok=True)
for name in('original','idiomatic'):
 old=Path('build/opt-after/round254/applications')/('tictactoe_'+name+'-after.prg');text=Path(str(old)+'.asm').read_text();start=text.index('pixelOffset:\n');end=text.index('; zeropage_section_begin owner=function:pixelOffset kind=static_frame',start);padding='; fixed-extent selector word addition\n    .fill 42,0\n; fixed-extent leaf RAM reloads\n    .fill 30,0\n';assert text[start:end].count(padding)==1
 variant='''; zeropage_section_begin owner=compiler:loop_step_pixelOffset kind=code lifetime=static address=near
zeropage_loop_step_drawCell_pixelOffset_8_entry:
    lda #9
    clc
    adc #1
    cmp #10
    bne zeropage_loop_step_drawCell_pixelOffset_8_slow
    ldx pixelOffset_pixel
    beq zeropage_loop_step_drawCell_pixelOffset_8_seed
    lda @w zeropage_loop_step_drawCell_pixelOffset_8_steps,x
    clc
    adc pixelOffset_offset
    sta pixelOffset_offset
    lda pixelOffset_offset+1
    adc #0
    tax
    stx pixelOffset_offset+1
    lda pixelOffset_offset
    rts
zeropage_loop_step_drawCell_pixelOffset_8_seed:
    ldx pixelOffset_base+1
    lda pixelOffset_base
    sta pixelOffset_offset
    stx pixelOffset_offset+1
    rts
zeropage_loop_step_drawCell_pixelOffset_8_slow:
    jmp pixelOffset
; zeropage_section_end owner=compiler:loop_step_pixelOffset kind=code
; zeropage_section_begin owner=compiler:loop_step_pixelOffset kind=rodata lifetime=static address=near
zeropage_loop_step_drawCell_pixelOffset_8_steps:
    .byte 0,1,1,38,1,1,38,1,1
; zeropage_section_end owner=compiler:loop_step_pixelOffset kind=rodata
    .fill 10,0
'''
 assert text.count('    jsr pixelOffset\n')==1;text=text.replace('    jsr pixelOffset\n','    jsr zeropage_loop_step_drawCell_pixelOffset_8_entry\n').replace(padding,variant);asm=folder/(name+'.asm');out=folder/(name+'.prg');asm.write_text(text);q=subprocess.run(['../zeropage-tooling/bin/64tass','--m65xx','--cbm-prg','--vice-labels','-l',str(out)+'.labels','-o',str(out),str(asm)],capture_output=True,text=True);Path(str(out)+'.log').write_text(q.stdout+q.stderr);q.check_returncode();assert out.stat().st_size==old.stat().st_size;print(name,'candidate equal loaded size',out.stat().st_size,flush=True)
