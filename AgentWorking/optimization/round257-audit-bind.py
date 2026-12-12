"""Independent whole-image reconstruction and exact actual publication sites."""
import json,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from call_calibration_measure import labels
w=Path('build/opt-after/round257');out=w/'binding';out.mkdir(exist_ok=True);rows=[];files=[Path(__file__)]
for name in ('original','idiomatic'):
 old=w/'applications'/('tictactoe_'+name+'-before.prg');new=w/'applications'/('tictactoe_'+name+'-after.prg');raw=Path(str(old)+'.asm').read_text();start=raw.index('drawCell:\n');end=raw.index('; zeropage_section_end owner=function:drawCell kind=code',start);body=raw[start:end];pair='    sta zeropage_ptr_value\n    stx zeropage_ptr_value+1\n';assert body.count(pair)==4
 instrument=body
 for i in range(4):instrument=instrument.replace(pair,f'r257_old_low_{i}:\n    sta zeropage_ptr_value\nr257_old_high_{i}:\n    stx zeropage_ptr_value+1\n',1)
 before=raw[:start]+instrument+raw[end:]
 flush='''for_8_done:
    lda drawCell_offset
r257_new_low:
    sta zeropage_ptr_value
    lda drawCell_offset+1
r257_new_high:
    sta zeropage_ptr_value+1
    lda #9
    cmp #9'''
 after=raw[:start]+body.replace(pair,'').replace('for_8_done:',flush)+raw[end:];marker='; zeropage_section_end owner=function:drawCell kind=code';after=after.replace(marker,marker+'\n    .fill 8,0')
 bound=[]
 for phase,asmtext,expected in [('before',before,old),('after',after,new)]:
  asm=out/f'{name}-{phase}.asm';asm.write_text(asmtext);prg=out/f'{name}-{phase}.prg';lab=Path(str(prg)+'.labels');q=subprocess.run(['../zeropage-tooling/bin/64tass','--m65xx','--cbm-prg','--vice-labels','-l',str(lab),'-o',str(prg),str(asm)],capture_output=True,text=True);log=Path(str(prg)+'.log');log.write_text(q.stdout+q.stderr);q.check_returncode();assert prg.read_bytes()==expected.read_bytes(),(name,phase);bound.append(labels(lab));files.extend([asm,prg,lab,log])
 assert new.read_bytes()==(w/'prototype'/(name+'.prg')).read_bytes()
 ol,nl=bound;oldlabels=labels(Path(str(old)+'.labels'));newlabels=labels(Path(str(new)+'.labels'));first=ol['r257_old_low_0']
 for label,at in oldlabels.items():
  if newlabels.get(label)!=at and first<=at<=oldlabels['for_8_done']:
   assert 0<=at-newlabels[label]<=24;continue
  assert newlabels.get(label)==at,(name,label,at,newlabels.get(label))
 maps=[json.load(open(str(p)+'.zpmap.json'))for p in(old,new)];assert len(maps[0]['sections'])==len(maps[1]['sections'])
 for a,b in zip(maps[0]['sections'],maps[1]['sections'],strict=True):assert a==b,(name,a,b)

 oldsites=[(ol[f'r257_old_{byte}_{i}'],0 if byte=='low'else 1)for i in range(4)for byte in ('low','high')];newsites=[(nl['r257_new_low'],0),(nl['r257_new_high'],1)]
 value=ol['zeropage_ptr_value'];offset=ol['drawCell_offset'];assert value==nl['zeropage_ptr_value']and offset==nl['drawCell_offset']
 for image,sites,highop in [(old.read_bytes(),oldsites,0x8e),(new.read_bytes(),newsites,0x8d)]:
  for pc,byte in sites:assert image[pc-0x801+2:pc-0x801+5]==bytes([0x8d if byte==0 else highop])+(value+byte).to_bytes(2,'little')
 inventory=json.load(open('build/opt-after/round256/source-inventory-'+name+'.json'));owner=next(i for i,f in enumerate(inventory['functions'])if f['name']=='drawCell')
 plan=Path('build/opt-after/round256/native-'+name+'.plan').read_text().splitlines();assert plan[-5]=='4';plan=plan[:-5]+['0',f"{value} {offset} {owner} {ol['for_8_body']} {ol['drawCell_for_8_index']} 9",str(len(oldsites)),*[f'{pc} {byte}'for pc,byte in oldsites],str(len(newsites)),*[f'{pc} {byte}'for pc,byte in newsites]];native=w/('native-'+name+'.plan');native.write_text('\n'.join(plan)+'\n')
 rows.append(dict(name=name,entire_image_independently_reconstructed=True,prototype_image_exact=True,new_mutable_bytes=0,loaded_bytes_saved=0,tail_fill_added=8,removed_code_bytes=24,exit_code_bytes=16,old_write_sites=oldsites,new_write_sites=newsites,value_address=value,source_word_address=offset,owner_id=owner,body_pc=ol['for_8_body'],counter_address=ol['drawCell_for_8_index'],trip_count=9,source_frames_and_formals_fixed=True,actual_call_PCs_and_targets_fixed=True,all_other_sections_exact=True,private_internal_labels_relocated=True,native_plan=str(native)))
 files.extend([native,*[Path(str(p)+s)for p in(old,new)for s in('','.asm','.labels','.zpmap.json')]])
(w/'native-plans.json').write_text(json.dumps(dict(status='green',rows=rows),indent=2)+'\n')
(w/'binding-proof.json').write_text(json.dumps(dict(status='green',rows=rows,method='Independent actual R256 assembly: remove four exact STA/STX scratch pairs, add complete16B word publication/guard-state restoration at original loop exit, append8B fill. Reassembly reconstructs ENTIRE current normal CLI PRGs and independent earlier prototype. Every real original callPC/target, original source frame/formal/function entry and every other section descriptor exact. Only caller internal branch/RTS PCs shift within its fixed mapped span; all actual old8/new2 publication PCs byte-bound by non-emitting labels. No source/ABI/width/arena/ZP or loaded-size change.',sha256={str(p):sha(p)for p in files}),indent=2)+'\n');print('Both complete current images independently reconstructed; old8/new2write PCs bound; all source storage/calls fixed',flush=True)
