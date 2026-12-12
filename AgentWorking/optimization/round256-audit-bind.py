"""Independently schedule the four actual packets, reassemble and bind full images."""
import json,re,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from call_calibration_measure import labels
w=Path('build/opt-after/round256');out=w/'binding';out.mkdir(exist_ok=True);rows=[];files=[Path(__file__)]
setup='''    lda drawCell_offset
    sta zeropage_ptr_value
    stx zeropage_ptr_value+1
    clc
    adc drawCell_{base}
    sta zeropage_ptr_tmp
    txa
    adc drawCell_{base}+1
    sta zeropage_ptr_tmp+1
    ldy #0'''
for name in ('original','idiomatic'):
 old=w/'applications'/('tictactoe_'+name+'-before.prg');new=w/'applications'/('tictactoe_'+name+'-after.prg');oldasm=Path(str(old)+'.asm').read_text();newasm=oldasm;instrument_old=oldasm;sites=[]
 for i,(load,base,high)in enumerate([('lda #160','screen',False),('lda drawCell_chosen_color','color',True),('lda #32','screen',False),('lda #15','color',True)]):
  code=setup.format(base=base)
  if high:code='    ldx drawCell_offset+1\n'+code
  packet='    '+load+'\n    pha\n'+code+'\n    pla\n    sta (zeropage_ptr_tmp),y'
  assert newasm.count(packet)==instrument_old.count(packet)==1,(name,i)
  prefix=f'r256_packet_{i}_'
  oldbound=f'{prefix}start:\n    {load}\n{prefix}push:\n    pha\n{code}\n{prefix}pop:\n    pla\n    sta (zeropage_ptr_tmp),y\n{prefix}end:'
  newbound=f'{prefix}start:\n{code}\n{prefix}load:\n    {load}\n    sta (zeropage_ptr_tmp),y\n{prefix}end:'
  instrument_old=instrument_old.replace(packet,oldbound);newasm=newasm.replace(packet,newbound)
  sites.append(dict(prefix=prefix,load=load,base=base))
 # New tail follows the unchanged owner section terminator. All following
 # loaded objects, source frames and helper entries retain original addresses.
 marker='; zeropage_section_end owner=function:drawCell kind=code';assert newasm.count(marker)==1
 newasm=newasm.replace(marker,marker+'\n    .fill 8,0')
 labs=[]
 for phase,assembly,expected in [('before',instrument_old,old),('after',newasm,new)]:
  asm=out/f'{name}-{phase}.asm';asm.write_text(assembly);prg=out/f'{name}-{phase}.prg';lab=Path(str(prg)+'.labels');q=subprocess.run(['../zeropage-tooling/bin/64tass','-a','-B','--vice-labels','--cbm-prg','--labels='+str(lab),'-o',str(prg),str(asm)],capture_output=True,text=True);log=Path(str(prg)+'.log');log.write_text(q.stdout+q.stderr);q.check_returncode();assert prg.read_bytes()==expected.read_bytes(),(name,phase);labs.append(labels(lab));files.extend([asm,prg,lab,log])
 ol,nl=labs
 packetrows=[]
 for i,site in enumerate(sites):
  p=site['prefix'];packetrows.append(dict(id=i,old_start=ol[p+'start'],old_push=ol[p+'push'],old_pop=ol[p+'pop'],old_end=ol[p+'end'],new_start=nl[p+'start'],new_load=nl[p+'load'],new_end=nl[p+'end'],source_value_address=ol['drawCell_chosen_color']if'color' in site['load']else 0,literal_value=0 if'color'in site['load']else int(site['load'].split('#')[1]),ordinary_value='color'in site['load']))
 oldlabels=labels(Path(str(old)+'.labels'));newlabels=labels(Path(str(new)+'.labels'))
 for label,at in oldlabels.items():
  if newlabels.get(label)!=at and packetrows[0]['old_start']<=at<=oldlabels['for_8_done']:
   assert 0<=at-newlabels[label]<=8;continue
  assert newlabels.get(label)==at,(name,label,at,newlabels.get(label))
 # All actual source function entries and full formal/frame labels fixed;
 # private internal branch labels explicitly move within the closed region.
 for label in ('drawCell','drawCell_screen','drawCell_offset','pixelOffset','pixelOffset_base','pixelOffset_pixel','pixelOffset_offset','drawBoard'):
  assert oldlabels[label]==newlabels[label]
 plan=Path('build/opt-after/round255/native-'+name+'.plan').read_text().splitlines()
 # Both phases now already call the accepted R255 entry. The R255 plan's
 # call-site target was the original helper and its C++ checker adjusted it.
 call=json.load(open('build/opt-after/round255/native-plans.json'))['rows'][0 if name=='original'else 1]['call_pc']
 for i,line in enumerate(plan):
  parts=line.split()
  if len(parts)==4 and parts[:2]==[str(call),str(call)]:
   parts[3]=str(oldlabels['zeropage_loop_step_drawCell_pixelOffset_8_entry']);plan[i]=' '.join(parts)
 plan.append(str(len(packetrows)))
 for p in packetrows:plan.append(' '.join(str(p[k])for k in ('old_start','old_push','old_pop','old_end','new_start','new_load','new_end','source_value_address','literal_value')))
 native=w/('native-'+name+'.plan');native.write_text('\n'.join(plan)+'\n');files.append(native)
 rows.append(dict(name=name,packets=packetrows,entire_image_independently_reconstructed=True,new_mutable_bytes=0,loaded_bytes_saved=0,tail_fill_added=8,native_plan=str(native),source_frames_and_formals_fixed=True,actual_call_PCs_and_targets_fixed=True,private_internal_labels_relocated=True))
 files.extend(Path(str(p)+s)for p in (old,new)for s in ('','.asm','.labels','.zpmap.json'))
(w/'native-plans.json').write_text(json.dumps(dict(status='green',rows=rows,method='All real call PCs/targets and four old/current scheduling packets bound by independent whole-image reconstruction.'),indent=2)+'\n')
(w/'binding-proof.json').write_text(json.dumps(dict(status='green',rows=rows,method='Four independently matched exact old pointer packets; delay the original LDA to PLA, remove its PHA, preserve every other instruction, reassemble with eight tail fill bytes. Entire CURRENT normal CLI image independently reconstructed, both before/after actual instruction PCs byte-bound by non-emitting labels. Source frames/formals/function entries and real call PCs/targets fixed; internal branch labels relocate within closed drawCell region. No ABI/source narrowing; no RAM/PRG saving.',sha256={str(p):sha(p)for p in files}),indent=2)+'\n');print('Entire before/current images independently bound,4 actual packets/app,all real call PCs fixed',flush=True)
