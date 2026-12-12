"""Correct an audit-only source-name field with all execution inputs fixed."""
import json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
w=Path('build/opt-after/round244');prior=w/'metadata-diagnostic';old=json.load(open(prior/'binding-proof.json'));new=json.load(open(w/'binding-proof.json'))
for a,b in zip(old['rows'],new['rows'],strict=True):
 expected=json.loads(json.dumps(a));assert expected['selected'][0]['source']=='handleKey_key';expected['selected'][0]['source']='glyphFilled_pixel';assert expected==b
for name in ['adverse-proof.json']:
 p=w/name;d=json.load(open(p));assert d==json.load(open(prior/name))
 for path,h in d['sha256'].items():
  if Path(path)==w/'binding-proof.json':assert sha(prior/'binding-proof.json')==h
  else:assert sha(path)==h,path
 d['sha256'][str(w/'binding-proof.json')]=sha(w/'binding-proof.json')
 for path in [Path(__file__),prior/'binding-proof.json',prior/name]:d['sha256'][str(path)]=sha(path)
 d['method']+=' Audit-only selected-source name corrected after an ABI-loop variable shadowing issue; every execution-relevant binding row/plan/image/fault/log and input hash unchanged, saved original binding/proof retained. This is metadata refresh, not a fresh execution claim.'
 p.write_text(json.dumps(d,indent=2)+'\n')
print('Audit source-name correction bound to unchanged actual execution inputs.')
