import copy,json,sys
from pathlib import Path
from type_audit import audit
sys.path.insert(0,'scripts');from optimization_report import digest
w=Path('build/opt-after/round213');out=w/'proof';rows=[];files=[Path(__file__),out/'type_audit.py']
for r in json.loads((out/'inventory-proof.json').read_text())['rows']:
 p=Path(r['inventory']);d=json.loads(p.read_text());rows.append(dict(name=r['name'],functions=audit(d)));files.append(p)
base=json.loads((out/'zeropage-stack-nested-source.json').read_text());negative=[]
for name,change in[
 ('narrow_original_parameter',lambda c:c['functions'][0]['params'][0].update(ty={'u8':{}})),
 ('signed_original_parameter',lambda c:c['functions'][0]['params'][0].update(ty={'i16':{}})),
 ('wrong_slot_width',lambda c:c['layouts'][0]['slots'][0].update(size=1)),
 ('wrong_slot_type',lambda c:c['layouts'][0]['slots'][0].update(declared_type={'i16':{}})),
 ('wrong_slot_offset',lambda c:c['layouts'][0]['slots'][1].update(offset=0)),
 ('wrong_whole_frame_size',lambda c:c['layouts'][0].update(size=8)),
 ('exported_helper',lambda c:c['functions'][0].update(exported=True)),
]:
 c=copy.deepcopy(base);change(c)
 try:audit(c)
 except(AssertionError,KeyError):negative.append(name)
 else:raise AssertionError(('adverse accepted',name))
(out/'type-proof.json').write_text(json.dumps(dict(status='green',rows=rows,negative_checks=negative,method='Independent full original frontend AST parameter/local declaration type versus every ABI slot type, width, offset, unique binding and complete frame size. All source functions/policies retained. No eligibility facts imported. Seven corrupted source/frame/public cases reject.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n');print(len(rows),'complete source/type/frame checks;',len(negative),'adverse rejections')
