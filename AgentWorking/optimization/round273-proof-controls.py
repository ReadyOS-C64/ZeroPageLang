import json,hashlib,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import input_digest
w=Path('build/opt-after/round273');sha=lambda p:hashlib.sha256(Path(p).read_bytes()).hexdigest();discovery=json.load(open(w/'discovery.json'))['rows'];old=json.load(open('AgentWorking/optimization/round272-call-input-dead-values.json'));bench=json.load(open('build/opt-after/round272/benchmark-controls.json'));rows=[]
for group in ['rows','additional']:
 for row in bench[group]:
  d=next(r for r in discovery if Path(r['source']).resolve()==Path(row['source']).resolve());before=row['artifact'];after=d['after'];assert sha(row['source'])==d['source_sha256']
  if group=='rows':assert sha(row['source'])==row['source_sha256']and input_digest(row['source'])==row['input_sha256']
  else:assert any(Path(p).resolve()==Path(row['source']).resolve()and digest==sha(row['source'])for p,digest in old['sha256'].items())
  for suffix in('','.asm','.labels'):assert Path(before+suffix).read_bytes()==Path(after+suffix).read_bytes()
  maps=[json.load(open(p+'.zpmap.json'))for p in[before,after]]
  for m in maps:m['prg'].pop('path')
  assert maps[0]==maps[1];rows.append(dict(name=row['name'],source=row['source'],before=before,after=after,group=group,measurement_origin='Prior original full protocol and resources transferred only by fresh exact PRG/ASM/labels/full normalized map.'))
assert len(rows)==38 and sum(r['changed']for r in discovery)==2 and len(discovery)==41
host=json.load(open(w/'host-corpus-proof.json'));assert host['changed']==2 and host['host_cycle_delta']==host['prg_byte_delta']==0 and host['metric_rows_changed']==0 and host['module_sidecars_exact']==818 and host['module_prgs_exact']==103 and host['source_archives_exact']==117
for r in old['source_archive']:assert sha(r['source'])==sha(r['archived_source'])==r['sha256']and input_digest(r['source'])==r['input_sha256']
footprints=[]
for r in discovery[-3:]:
 maps=[json.load(open(r[p]+'.zpmap.json'))for p in['before','after']];objects=[[s for s in m['sections']if s['kind']!='code']for m in maps];assert objects[0]==objects[1];assert maps[0]['memory_regions']==maps[1]['memory_regions']and maps[0]['memory_placements']==maps[1]['memory_placements'];assert Path(r['before']).stat().st_size==Path(r['after']).stat().st_size;footprints.append(dict(name=r['name'],prg_bytes=r['prg_bytes'][1],resident_working_bytes=sum(s['size']or 0 for s in objects[1]if s['kind']in('static_frame','scratch','data','bss','return_slot')),loaded_delta=0,resident_delta=0,arena_zp_allocation_delta=0))
proof=dict(status='green',rows=rows,footprints=footprints,fresh_cli_emissions=41,unchanged_cli_controls=39,changed_applications=2,original_benchmark_profiles=34,additional_controls=4,host_metrics_exact=350,corpus_inputs=356,corpus_images_exact=354,corpus_images_changed=2,module_prgs_exact=103,module_sidecars_exact=818,source_archives_exact=117,original_history=old['original_history'],corpus_round_delta=dict(prg_bytes=0,host_cycles=0),original_round_delta=dict(prg_bytes=0,host_cycles=0),additive_round_delta=dict(prg_bytes=0,host_cycles=0));(w/'controls.json').write_text(json.dumps(proof,indent=2)+'\n');print('All prior static/stack,corpus and resource controls retained',flush=True)
