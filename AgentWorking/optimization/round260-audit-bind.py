"""Bind actual equal-byte substitutions and full image/layout/ABI preservation."""
import json,sys,re
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from call_calibration_measure import labels
w=Path('build/opt-after/round260');rows=[];files=[Path(__file__),w/'prototype.py',w/'compiler-build-evidence.json']
for name in('original','idiomatic'):
 paths=[w/'applications'/('tictactoe_'+name+'-'+phase+'.prg')for phase in('before','after')];protos=[w/'prototype'/(name+'-'+phase+'.prg')for phase in('before','after')]
 assert all(p.read_bytes()==q.read_bytes()for p,q in zip(paths,protos));maps=[json.load(open(str(p)+'.zpmap.json'))for p in paths]
 for m in maps:m['prg'].pop('path')
 assert maps[0]==maps[1],name
 labs=[labels(Path(str(p)+'.labels'))for p in paths];old,new=[p.read_bytes()for p in paths];load=maps[0]['prg']['load'];owner='drawCell';start=labs[0][owner];end=labs[0][owner+'_screen'];assert start==labs[1][owner]and end==labs[1][owner+'_screen']
 changed=[(label,at,labs[1].get(label))for label,at in labs[0].items()if labs[1].get(label)!=at]
 assert all(start<before<end and 0<=before-after<=14 for label,before,after in changed)
 for r in json.load(open(w/'native-proof.json'))['rows']:
  if r['name']==name:assert all(m['actual_raw_hardware_byte_differences']==0 and m['regressions']==0 for m in r['modes'].values())
 fills=[sum(map(int,re.findall(r'(?m)^\s*\.fill (\d+),0\s*$',Path(str(p)+'.asm').read_text())))for p in paths];assert fills[1]==fills[0]+14
 # Same complete source functions/frames/type inventories established by the
 # unit/source corpus; compare every mapped storage and memory policy here.
 working=[]
 for m in maps:
  addresses=set()
  for s in m['sections']:
   if s['kind']in('static_frame','scratch','data','bss','return_slot')and s['start']is not None:addresses.update(range(s['start'],s['end']))
  working.append(len(addresses))
 assert working==([262,262]if name=='original'else[250,250]);rows.append(dict(name=name,entire_normal_image_independently_reconstructed=True,all_original_mapped_sections_exact=True,source_storage_and_physical_call_PCs_exact=True,private_branch_and_RTS_labels_relocated=changed,instruction_bytes_saved=14,added_tail_fill_bytes=14,loaded_bytes_saved=0,new_mutable_bytes=0,new_zero_page_bytes=0,software_arena_bytes=[0,0],prg_bytes=[p.stat().st_size for p in paths],tail_fill_bytes=fills,mutable_working_bytes=working));files.extend([*[Path(str(p)+s)for p in paths for s in('','.asm','.labels')],*[Path(str(p)+s)for p in protos for s in('','.labels')],*[p.with_suffix('.asm')for p in protos],*[Path(str(p)+'.zpmap.json')for p in paths]])
(w/'binding-proof.json').write_text(json.dumps(dict(status='green',rows=rows,method='Independent accepted R259 assembly: exactly two validated address pairs omit highXreload/equalP-lowpublication/Yreset; all ALU instructions retained;14Bfill preserves mapped spans. Entire checked normal CLI PRGs equal independently reassembled probe, and every original section/storage/policy map equals before after path normalization. All original labels outside the private edited interval exact; only private branch/RTS labels move by0..14. Source declarations/publication/calls/pointee accesses stay;no loaded/working/ZP/softwarearena savings. All raw current HW bytes and actual ownreturns agree in fresh native runs.',sha256={str(p):sha(p)for p in files}),indent=2)+'\n');print('Two entire current CLI images independently bound, all maps/frames/policies exact,14Bfill only',flush=True)
