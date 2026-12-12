"""Adverse controls for true byte widths, exact types and lifetime closure."""
import copy,json,sys
from pathlib import Path
from certify import certify
sys.path.insert(0,'scripts');from optimization_report import digest
sys.path.insert(0,'build/opt-after/round200/bisim');from audit import labels
w=Path('build/opt-after/round203');out=w/'proof';folder=out/'byte_branch';c=json.loads((folder/'certificate.json').read_text());texts=[Path(p+'.asm').read_text()for p in c['images']];labs=[labels(Path(p))for p in c['images']];maps=[json.loads(Path(p+'.zpmap.json').read_text())for p in c['images']];catalog=json.loads((folder/'types.json').read_text());ast=json.loads((out/'byte_branch-ast.json').read_text());rows=[]
def reject(name,t=texts,cat=catalog,raw=ast):
 try:certify(t,labs,maps,cat,raw)
 except(AssertionError,KeyError):rows.append(name);return
 raise AssertionError(('accepted corrupted certificate',name))
cat=copy.deepcopy(catalog);next(f for f in cat['functions']if f['name']=='workload_step')['root_reason']='source_export';reject('public-target',cat=cat)
cat=copy.deepcopy(catalog);next(p for p in cat['parameters']if p['label']=='workload_step_state')['width']=2;reject('widened-duplicate-parameter',cat=cat)
cat=copy.deepcopy(catalog)
for x in cat['parameters']+cat['cells']:
 if x['label']=='workload_step_state':x['type_kind']='i8'
reject('signed-unsigned-same-width-mismatch',cat=cat)
cat=copy.deepcopy(catalog)
for x in cat['parameters']+cat['cells']:
 if x['label']=='workload_step_state':x['type_kind']='bool'
reject('boolean-byte-same-width-mismatch',cat=cat)
raw=copy.deepcopy(ast);f=next(f for f in raw['functions']if f['name']=='workload_step');f['body'][0]['var_decl']['init']={'deref':{'ptr_from_int':{'value':{'int':0xc100}}}};reject('hidden-pointer-effect',raw=raw)
raw=copy.deepcopy(ast);f=next(f for f in raw['functions']if f['name']=='workload_step');f['body']=[{'return_expr':{'call':{'target':'workload_step','args':[{'value':{'ident':'state'}},{'value':{'ident':'input'}}]}}}];reject('recursive-source-closure',raw=raw)
a=c['aliases'][0];lo,hi=a['window'];label=next(line.strip()[:-1]for line in texts[0].splitlines()[lo:hi]if line.strip().endswith(':'));reject('external-control-entry',[t+'\n    jmp '+label+'\n'for t in texts]);reject('address-taken-interior',[t+'\nexternal_label:\n    .word '+label+'\n'for t in texts])
anchor='; zeropage_inline_begin function=workload_step'
for name,code in [('caller-write','    inc workload_run_state'),('hidden-stack','    pha\n    pla'),('mode-effect','    sed'),('unknown-source','; zeropage_future_consumer register=a')]:reject(name,[t.replace(anchor,code+'\n'+anchor)for t in texts])
ls=texts[1].splitlines();i=a['reads'][0][1];assert 'workload_run_state'in ls[i];ls[i]=ls[i].replace('workload_run_state','workload_run_next');reject('wrong-read-root',[texts[0],'\n'.join(ls)])
reject('illegal-byte-high-read',[t.replace('; zeropage_inline_end function=workload_step','    lda workload_step_state+1\n; zeropage_inline_end function=workload_step')for t in texts])
reject('self-alias-cycle',[texts[0],texts[1].replace('label=workload_step_state actual=workload_run_state','label=workload_step_state actual=workload_step_state',1)])
reject('unbalanced-context',[texts[0],texts[1].replace('inline_end function=workload_step','inline_end function=workload_run',1)])
reject('forged-word-width',[texts[0],texts[1].replace('width=1','width=2')])
(out/'static-negatives.json').write_text(json.dumps(dict(status='green',negative_cases=len(rows),rows=rows,method='Independent certificate rejects exact-type/width inconsistencies, public roots, unknown source/control/memory effects, clobbers, high-byte reads from true byte formals, forged widths and cycles.',sha256={str(p):digest(p)for p in[Path(__file__),out/'certify.py',out/'alias_shape.py',folder/'certificate.json']}),indent=2)+'\n');print(len(rows),'static negatives green')
