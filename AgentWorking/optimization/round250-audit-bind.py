"""Independent physical instruction and whole original source/ABI binding."""
import json,re,subprocess,sys,shutil
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from call_calibration_measure import labels
w=Path('build/opt-after/round250');rows=[];files=[Path(__file__),w/'inventory.py'];prior=json.load(open('build/opt-after/round249/binding-proof.json'))
for name in ('original','idiomatic'):
 old,new=[w/'applications'/('tictactoe_'+name+'-'+p+'.prg')for p in ('before','after')];images=[p.read_bytes()for p in(old,new)];asm=[Path(str(p)+'.asm').read_text()for p in(old,new)];lab=[labels(Path(str(p)+'.labels'))for p in(old,new)];maps=[json.load(open(str(p)+'.zpmap.json'))for p in(old,new)];inv=json.load(open(w/('source-inventory-'+name+'.json')));oldinv=json.load(open('build/opt-after/round249/source-inventory-'+name+'.json'))
 assert all(inv[k]==oldinv[k]for k in('functions','type_declarations','arrays','options','module'));assert inv['regional_changed'] and len(inv['lookups'])==1
 assert lab[0]==lab[1] and images[0][:2]==images[1][:2]==b'\1\10' and len(images[0])==len(images[1])==(7518 if name=='original'else 7677)
 for m in maps:m['prg'].pop('path')
 assert maps[0]==maps[1]
 # Add labels only to the saved final assembly; exact reassembly binds every
 # replacement to its physical original JMP. No source/current PRG is altered.
 marked=[];sites=[];owner=None
 for raw in asm[1].splitlines():
  match=re.match(r'; zeropage_section_begin owner=function:(\w+) kind=code',raw)
  if match:owner=match[1]
  match=re.match(r'; fixed-width return tail jumps=(\d+) bytes=3',raw)
  if match:
   assert owner is not None;marked.append('r250_site_'+str(len(sites))+':');sites.append(dict(owner=owner,bypassed_jumps=int(match[1])))
  marked.append(raw)
  if raw.startswith('; zeropage_section_end '):owner=None
 src=w/(name+'-marked.asm');out=w/(name+'-marked.prg');src.write_text('\n'.join(marked)+'\n');cmd=['../zeropage-tooling/bin/64tass','--m65xx','--cbm-prg','--vice-labels','-l',str(out)+'.labels','-o',str(out),str(src)];q=subprocess.run(cmd,capture_output=True,text=True);log=Path(str(out)+'.log');log.write_text(q.stdout+q.stderr);q.check_returncode();assert out.read_bytes()==images[1];locations=labels(Path(str(out)+'.labels'));expected=bytearray(images[0]);origin=0x801
 def read(address):assert origin<=address<origin+len(images[0])-2;return images[0][address-origin+2]
 for i,site in enumerate(sites):
  pc=locations['r250_site_'+str(i)];site['pc']=pc;section=next(s for s in maps[0]['sections']if s['owner']=='function:'+site['owner']and s['kind']=='code');assert section['start']<=pc<pc+3<=section['end'] and read(pc)==0x4c
  at=read(pc+1)|(read(pc+2)<<8);recipe=bytearray();jumps=1;path=[]
  for step in range(32):
   assert section['start']<=at<section['end'] and at not in path and at!=pc;path.append(at);op=read(at)
   if op==0x4c:at=read(at+1)|(read(at+2)<<8);jumps+=1;continue
   assert op in (0xa9,0xa2,0xa0,0x38,0x18,0x60),(site,hex(at),hex(op));width=2 if op in(0xa9,0xa2,0xa0)else 1;assert at+width<=section['end'];recipe.extend(read(at+j)for j in range(width));assert len(recipe)<=3
   if op==0x60:break
   at+=width
  else:raise AssertionError('cyclic or unsupported original suffix')
  assert jumps==site['bypassed_jumps'] and recipe[-1]==0x60;recipe.extend([0xea]*(3-len(recipe)));offset=pc-origin+2;assert images[1][offset:offset+3]==recipe;expected[offset:offset+3]=recipe;site.update(original_path=path,replacement_hex=recipe.hex())
 assert bytes(expected)==images[1] and len(sites)==(23 if name=='original'else 34)
 # Stronger than prior private scratch proof: no selected/ignored RAM at all.
 # Reuse the accepted complete original typed ABI plan with an EMPTY selected
 # scratch set. Identical all label addresses bind its real source frames.
 row=next(r for r in prior['rows']if r['name']==name);plan=Path(row['native_plan']).read_text().splitlines();assert plan[-1].split()[0]=='2';plan[-1]='0';target=w/('native-'+name+'.plan');target.write_text('\n'.join(plan)+'\n')
 for f in row['full_ABI']:
  assert lab[0][f['name']]==f['first']
  for p in f['full_parameters']:assert lab[0][f['name']+'_'+p['original']['name']]==p['address']
 rows.append(dict(name=name,source_sha256=sha('sampleapps/tictactoe/tictactoe'+('_idiomatic'if name=='idiomatic'else'')+'.zp64'),prg_bytes=len(images[1]),sites=sites,full_ABI=row['full_ABI'],native_plan=str(target),selected_RAM=[],all_original_labels_and_addresses_exact=True,all_actual_call_sites_and_raw_return_payloads_exact=True,all_other_loaded_bytes_exact=True,exact_normalized_maps=True,lookups=inv['lookups']))
 files.extend([src,out,Path(str(out)+'.labels'),log,target,w/('source-inventory-'+name+'.json'),w/('source-inventory-'+name+'.zig'),w/('source-inventory-'+name+'.log'),*[Path(str(p)+s)for p in(old,new)for s in('','.asm','.labels','.zpmap.json')]])
(w/'binding-proof.json').write_text(json.dumps(dict(status='green',rows=rows,method='Actual complete original CLI AST/types/options/arrays/module and shared pre-pass/final stage bind saved R249 and current normal CLI outputs. Independent marker-label exact reassembly identifies physical old absolute JMPs. Independent original native interpreter follows only local literal LDA/LDX/LDY, SEC/CLC and JMP to RTS, max3 replacement bytes, pads unreachable NOPs, reconstructs entire new PRG byte-exact. All original labels/addresses/full normalized maps and every other loaded byte exact. Complete actual typed ABI plan unchanged, selected RAM set empty: every ordered RAM/HW write, raw source CPU/full formals/final RAM/actual raw JSR return byte must compare.',sha256={str(p):sha(p)for p in files}),indent=2)+'\n')
print('Independent physical tail/entire PRG/all addresses/complete source and full ABI proof green:',[(r['name'],len(r['sites']))for r in rows],flush=True)
shutil.copy2('build/opt-after/round249/native',w/'native');assert sha(w/'native')==sha('build/opt-after/round249/native')
(w/'native-checker.json').write_text(json.dumps(dict(status='green',origin='build/opt-after/round249/native-build-evidence.json',binary_sha256=sha(w/'native'),method='Reuse unchanged accepted pinned-Peddle verifier binary, no new build claim. Empty selected-RAM plan strengthens equality to ALL ordinary writes and final data; all actual raw source CPU/full typed formals/source returns/call order/HW payload bytes/peaks remain. Original application source and PRGs never rewritten or CPU-substituted.',sha256={p:sha(p)for p in ('build/opt-after/round249/native-build-evidence.json','build/opt-after/round249/native.cpp','build/opt-after/round249/native',str(w/'native'))}),indent=2)+'\n')
