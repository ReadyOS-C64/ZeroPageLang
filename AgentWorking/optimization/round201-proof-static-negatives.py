"""Reject live CPU/source outputs and unproven owned-byte reloads."""
import json,sys
from pathlib import Path
from bind import dead_audit,reload_audit,labels
sys.path.insert(0,'scripts');from optimization_report import digest
out=Path('build/opt-after/round201/proof');c=json.loads((out/'certificate.json').read_text());old=Path(c['images'][0]+'.asm').read_text();mid=Path(c['middle']).read_text();new=Path(c['images'][1]+'.asm').read_text();catalog=json.loads((out/'source-types.json').read_text());lab=[labels(out/'middle.prg'),labels(out/'new.prg')];maps=[json.loads((out/'middle-sections.json').read_text()),json.loads(Path(c['images'][1]+'.zpmap.json').read_text())];rows=[]
def reject(name,f):
 try:f()
 except(AssertionError,KeyError):rows.append(name);return
 raise AssertionError(('accepted invalid proof',name))
begin='; zeropage_inline_begin function=workload_update';mark='; zeropage_private_parameter_store caller=workload_run owner=workload_update binding=input label=workload_update_input byte=0 register=a\n';reject('live-source-A',lambda:dead_audit.shape(old.replace(begin,mark+begin),mid.replace(begin,mark+begin)))
for name,reader in [('unknown-reader','; zeropage_future_consumer register=a'),('physical-php','    php'),('physical-store','    sta workload_update_input'),('physical-call','    jsr workload_run')]:reject(name,lambda reader=reader:dead_audit.shape(old.replace(begin,reader+'\n'+begin),mid.replace(begin,reader+'\n'+begin)))
reject('deleted-memory-read-is-not-pure',lambda:dead_audit.shape(mid,new))
anchor='    ; zeropage_private_local_store owner=workload_update binding=delta label=workload_update_delta byte=0 register=a'
for name,reader in [('live-NZ-php','    php'),('unknown-NZ-source','; zeropage_future_consumer register=z')]:reject(name,lambda reader=reader:reload_audit.bind((mid.replace(anchor,reader+'\n'+anchor,1),new.replace(anchor,reader+'\n'+anchor,1)),lab,maps,catalog))
for name,clobber in [('overlapping-write','    inc workload_update_input'),('different-actual-A','    txa')]:reject(name,lambda clobber=clobber:reload_audit.bind((mid.replace(begin,clobber+'\n'+begin,1),new.replace(begin,clobber+'\n'+begin,1)),lab,maps,catalog))
(out/'static-negatives.json').write_text(json.dumps(dict(status='green',negative_cases=len(rows),rows=rows,method='Independent staged CPU def/use rejects newly live source/physical consumers or a memory deletion disguised as pure. Owned reload proof rejects NZ readers, unknown source observations, overlapping writes and a different actual register value.',sha256={str(p):digest(p)for p in[Path(__file__),Path(dead_audit.__file__),Path(reload_audit.__file__),out/'certificate.json']}),indent=2)+'\n');print(len(rows),'static negatives green')
