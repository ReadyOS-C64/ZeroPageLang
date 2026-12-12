"""Independent rejection controls for unread physical storage and complete logical values."""
import copy,json,sys
from pathlib import Path
from certify import certify
sys.path.insert(0,'scripts');from optimization_report import digest
sys.path.insert(0,'build/opt-after/round200/bisim');from audit import labels
w=Path('build/opt-after/round204');out=w/'proof';folder=out/'zeropage-xor-addition-static';c=json.loads((folder/'certificate.json').read_text());texts=[Path(p+'.asm').read_text()for p in c['images']];labs=[labels(Path(p))for p in c['images']];maps=[json.loads(Path(p+'.zpmap.json').read_text())for p in c['images']];catalog=json.loads((folder/'types.json').read_text());ast=json.loads((out/'zeropage-xor-addition-static-ast.json').read_text());rows=[]
def reject(name,t=texts,cat=catalog,raw=ast):
 try:certify(t,labs,maps,cat,raw)
 except(AssertionError,KeyError):rows.append(name);return
 raise AssertionError(('accepted corrupted certificate',name))
cat=copy.deepcopy(catalog);next(f for f in cat['functions']if f['name']=='workload_step')['root_reason']='source_export';reject('public-target',cat=cat)
cat=copy.deepcopy(catalog);next(p for p in cat['parameters']if p['label']=='workload_step_input')['width']=1;reject('narrowed-duplicate-formal',cat=cat)
cat=copy.deepcopy(catalog)
for x in cat['parameters']+cat['cells']:
 if x['label']=='workload_step_input':x['width']=1
reject('narrowed-both-type-catalogs',cat=cat)
cat=copy.deepcopy(catalog)
for x in cat['parameters']+cat['cells']:
 if x['label']=='workload_step_input':x['type_kind']='i16'
reject('forged-signed-kind-against-raw-source',cat=cat)
raw=copy.deepcopy(ast);f=next(f for f in raw['functions']if f['name']=='workload_step');f['body'][0]['var_decl']['init']={'deref':{'ptr_from_int':{'value':{'int':0xc100}}}};reject('hidden-pointer-effect',raw=raw)
raw=copy.deepcopy(ast);f=next(f for f in raw['functions']if f['name']=='workload_step');f['body']=[{'return_expr':{'call':{'target':'workload_step','args':[{'value':{'ident':'state'}},{'value':{'ident':'input'}}]}}}];reject('recursive-source-closure',raw=raw)
anchor='; zeropage_inline_begin function=workload_step'
inside=[t.replace(anchor,'unread_interior:\n'+anchor)for t in texts];reject('outside-control-entry',[t+'\n    jmp unread_interior\n'for t in inside]);reject('address-taken-interior',[t+'\nexternal_label:\n    .word unread_interior\n'for t in inside])
for name,code in [('formal-low-read','    lda workload_step_input'),('formal-high-read','    ldx workload_step_input+1'),('formal-rmw','    inc workload_step_input'),('formal-extra-store','    sta workload_step_input'),('hidden-stack','    pha\n    pla'),('mode-effect','    sed'),('unknown-source','; zeropage_future_consumer register=a')]:reject(name,[t.replace(anchor,code+'\n'+anchor)for t in texts])
reject('wrong-high-register',[texts[0],texts[1].replace('label=workload_step_input byte=1 register=x','label=workload_step_input byte=1 register=y')])
reject('wrong-logical-caller',[texts[0],texts[1].replace('caller=workload_run owner=workload_step binding=input','caller=workload_root owner=workload_step binding=input')])
reject('forged-byte-width',[texts[0],texts[1].replace('label=workload_step_input width=2','label=workload_step_input width=1')])
reject('unbalanced-context',[texts[0],texts[1].replace('inline_end function=workload_step','inline_end function=workload_run')])
(out/'static-negatives.json').write_text(json.dumps(dict(status='green',negative_cases=len(rows),rows=rows,method='Independent proof rejects public/narrowed formals, hidden pointer/recursive source effects, outside entry/address use, any formal read/RMW/extra store, HW/mode/unknown source effects, corrupt high publication/type width/caller and unbalanced context.',sha256={str(p):digest(p)for p in[Path(__file__),out/'certify.py',out/'unread_shape.py',folder/'certificate.json']}),indent=2)+'\n');print(len(rows),'static negatives green')
