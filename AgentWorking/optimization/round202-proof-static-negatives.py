"""Independent rejection controls for source effects, CFG and alias byte paths."""
import copy,json,sys
from pathlib import Path
from certify import certify
sys.path.insert(0,'scripts');from optimization_report import digest
sys.path.insert(0,'build/opt-after/round200/bisim');from audit import labels
w=Path('build/opt-after/round202');out=w/'proof';folder=out/'zeropage-static';c=json.loads((folder/'certificate.json').read_text());texts=[Path(p+'.asm').read_text()for p in c['images']];labs=[labels(Path(p))for p in c['images']];maps=[json.loads(Path(p+'.zpmap.json').read_text())for p in c['images']];catalog=json.loads((folder/'types.json').read_text());ast=json.loads((out/'zeropage-static-ast.json').read_text());rows=[]
def reject(name,t=texts,cat=catalog,raw=ast):
 try:certify(t,labs,maps,cat,raw)
 except(AssertionError,KeyError):rows.append(name);return
 raise AssertionError(('accepted corrupted certificate',name))
cat=copy.deepcopy(catalog);next(f for f in cat['functions']if f['name']=='workload_update')['root_reason']='source_export';reject('public-target',cat=cat)
cat=copy.deepcopy(catalog);next(p for p in cat['parameters']if p['label']=='workload_update_state')['width']=1;reject('narrowed-formal',cat=cat)
raw=copy.deepcopy(ast);f=next(f for f in raw['functions']if f['name']=='workload_update');f['body'][0]['var_decl']['init']={'deref':{'ptr_from_int':{'value':{'int':0xc100}}}};reject('hidden-pointer-effect',raw=raw)
raw=copy.deepcopy(ast);f=next(f for f in raw['functions']if f['name']=='workload_mix');f['body']=[{'return_expr':{'call':{'target':'workload_mix','args':[{'value':{'ident':'word'}},{'value':{'ident':'salt'}}]}}}];reject('recursive-source-closure',raw=raw)
label='zeropage_shift_high_zero_0_done';reject('external-control-entry',[t+'\n    jmp '+label+'\n'for t in texts]);reject('address-taken-interior',[t+'\nexternal_label:\n    .word '+label+'\n'for t in texts])
anchor='; zeropage_inline_begin function=workload_update'
for name,code in [('caller-write','    inc workload_run_state'),('hidden-stack','    pha\n    pla'),('mode-effect','    sed'),('unknown-source','; zeropage_future_consumer register=a')]:reject(name,[t.replace(anchor,code+'\n'+anchor)for t in texts])
reject('wrong-read-root',[texts[0],texts[1].replace('    adc workload_run_state\n','    adc workload_run_i\n',1)])
reject('high-read-under-low-mask',[t.replace('; zeropage_inline_end function=workload_update','    lda workload_update_input+1\n; zeropage_inline_end function=workload_update')for t in texts])
reject('alias-cycle',[texts[0],texts[1].replace('label=workload_update_input actual=workload_run_i','label=workload_update_input actual=workload_mix_salt',1)])
reject('unbalanced-context',[texts[0],texts[1].replace('inline_end function=workload_mix','inline_end function=workload_update',1)])
(out/'static-negatives.json').write_text(json.dumps(dict(status='green',negative_cases=len(rows),rows=rows,method='Independent certificate rejects public/narrowed targets, pointer and recursive source effects, outside control/address entries, caller clobbers, hardware/mode/unknown effects, wrong actual root, high reads under a low mask, cyclic alias metadata and unbalanced logical context.',sha256={str(p):digest(p)for p in[Path(__file__),out/'certify.py',out/'alias_shape.py',folder/'certificate.json']}),indent=2)+'\n');print(len(rows),'static negatives green')
