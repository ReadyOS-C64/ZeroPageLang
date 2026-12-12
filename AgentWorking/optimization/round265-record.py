"""Freeze prototype evidence without claiming a compiler optimization."""
import hashlib,json,shutil
from pathlib import Path
w=Path('build/opt-after/round265');dest=Path('AgentWorking/optimization')
def sha(p):return hashlib.sha256(Path(p).read_bytes()).hexdigest()
old=json.loads((dest/'round264-literal-stack-guards.json').read_text());checked={}
for p,h in old['sha256'].items():
 q=Path(p)
 if (q.suffix in ('.zig','.asm') and str(q).startswith('src/') and '/build/' not in str(q)) or str(q).endswith('/zig-out/bin/zp64c'):
  assert sha(q)==h,(p,'production changed');checked[p]=h
assert len([p for p in checked if p.startswith('src/')])==262,len(checked)
assert sha('zig-out/bin/zp64c')==old['compiler_after_sha256']
rows=[]
for kind in ['original','idiomatic']:
 for mode in ['renderer','startup','keys','kernels']:
  log=w/f'{kind}-{mode}{"-final" if mode in ("renderer","startup") else ""}.log'
  d=[json.loads(l) for l in log.read_text().splitlines() if l.startswith('{')][-1];assert d['status']=='green';rows.append(dict(name=kind,mode=mode,log=str(log),**d))
assert sum(r['pairs'] for r in rows)==1230374
images=json.loads((w/'prototype-images.json').read_text())
for r in images['rows']:
 p=Path('build/opt-after/round264/applications')/('tictactoe_'+r['name']+'-after.prg')
 assert sha(p)==sha(r['before']) and r['prg_bytes'][0]-r['prg_bytes'][1]==201
assert 'unattributed hardware byte' in (w/'adverse/hardware-provenance-metadata.log').read_text()
files=[p for p in w.rglob('*') if p.is_file() and p.name!='record.py' and 'pre-source' not in p.parts]
snapshots={}
for name in ['native.cpp','prototype.py','adverse.py','vice.py','record.py']:
 src=w/name;out=dest/('round265-'+name);shutil.copy2(src,out);snapshots[str(out)]=sha(out)
record=dict(format=1,round=265,status='verified assembly prototype; not installed',goal_status='active',compiler_before_sha256=old['compiler_after_sha256'],compiler_after_sha256=old['compiler_after_sha256'],installed_target_delta=dict(bytes=0,cycles=0,working_bytes=0),prior_record='AgentWorking/optimization/round264-literal-stack-guards.json',images=[{k:v for k,v in r.items()if k not in ('instructions','functions','objects','original_code_labels_removed')}for r in images['rows']],native_rows=rows,current_native_pairs=1230374,current_prototype_vice=json.loads((w/'vice/proof.json').read_text()),actual_operand_faults=json.loads((w/'adverse/proof.json').read_text()),verifier_metadata_control=dict(status='rejected',exit_code=5,log=str(w/'adverse/hardware-provenance-metadata.log'),scope='Fault in after-phase last-writer site metadata only; actual CPU/image/ordered events unmodified. Separate from real opcode faults.'),claims=dict(compiler_pass_installed=False,general_relocation_permission=False,normal_cli_after_compiler=False,fresh_unit_host_corpus_run=False,existing_source_and_installed_compiler_identity=True,removed_glyph_direct_entry_cases_per_app=131072,remaining_original_kernel_domain_per_app=610275,mutable_ram_or_arena_or_zp_savings=0,padding_analysis='Predictions only, not assembled measured gains'),production_sha256=checked,sha256={**{str(p):sha(p)for p in files},**snapshots})
path=dest/'round265-relocation-size-prototype.json';path.write_text(json.dumps(record,indent=2)+'\n');print(path,'prototype pairs',record['current_native_pairs'],'production files',len(checked))
