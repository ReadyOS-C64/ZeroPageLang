"""Private source-effect tests; mutated ASTs are negatives, not compiled-source proofs."""
import copy,json,tempfile,unittest
from pathlib import Path
from effect_trace import Trace,tag
BASE=Path(__file__).resolve().parents[1]/'alias-proof/cases'
class Effects(unittest.TestCase):
 def trace(self):return Trace(BASE/'core_default')
 def assert_declines(self,t,reason):
  r=t.run();self.assertEqual(r['status'],'not-proven');self.assertTrue(any(reason in f['reason']for f in r['failures']),r['failures'])
 def test_three_actual_policy_images(self):
  for name in ('core_default','core_scalars','core_scratch'):
   with self.subTest(policy=name):
    r=Trace(BASE/name).run();self.assertFalse(r['allocation_authorized']);self.assertFalse(r['failures']);self.assertEqual(sorted(r['maximum_index_by_site'].values()),[9,10,10]);self.assertEqual(r['overlap_kills'],1);self.assertEqual(r['constructor_resets'],9);self.assertEqual(r['abstract_counter_array_evaluations'],189)
 def test_terminal_overlap_is_not_an_invariant(self):
  r=self.trace().run();events=r['events'];k=next(i for i,e in enumerate(events)if e['kind']=='overlap_kill');end=next(i for i in range(k+1,len(events))if events[i]['kind']=='constructor_reset');self.assertEqual(events[k]['byte_span'],[40,60]);self.assertIsNone(events[k]['counter_after']);self.assertIsNone(events[end]['counter_before']);self.assertFalse(any(e['kind']=='array_access'and e['counter_index']for e in events[k+1:end]));self.assertEqual(events[end]['counter_after'],[0,0])
 def test_extra_effectful_call_before_reset_declines(self):
  t=self.trace();r=t.run();kill=next(e for e in r['events']if e['kind']=='overlap_kill');enters=[e for e in r['events']if e['event']<kill['event']and e['kind']=='call_enter'and len(e['call_context'])==1];last=enters[-1];reset=next(e for e in r['events']if e['event']>kill['event']and e['kind']=='constructor_reset');entry=last['call_context'][0];body=t.fn[entry]['body'];source=int(last['site'].split('.')[1]);dest=int(reset['site'].split('.')[1]);body.insert(dest,copy.deepcopy(body[source]));t.events=[];t.failures=[];t.seq=0;self.assert_declines(t,'counter index after overlap-kill')
 def test_later_index_in_same_callee_declines(self):
  t=self.trace();r=t.run();kill=next(e for e in r['events']if e['kind']=='overlap_kill');owner=kill['call_context'][-1];body=t.fn[owner]['body'];source=int(kill['site'].split('.')[1]);site=owner+'.'+str(len(body));body.append(copy.deepcopy(body[source]));t.records[site]=copy.deepcopy(t.records[kill['site']]);t.events=[];t.failures=[];t.seq=0;self.assert_declines(t,'counter index after overlap-kill')
 def test_nonzero_constructor_does_not_reset(self):
  t=self.trace();p=copy.deepcopy(t.p);ctor=t.spec['constructor_resets'][0];f=next(f for f in p['functions']if f['name']==ctor)
  for field in f['body'][-1]['return_expr']['struct_literal']['fields']:
   if field['name']==t.spec['counter_field']:field['value']={'value':{'int':1}}
  self.assert_declines(Trace(t.d,p),'unproved whole tracked-root assignment')
 def test_unknown_native_domain_rejected(self):
  t=self.trace()
  with tempfile.TemporaryDirectory()as tmp:
   for name in ('retained-typed-program.json','typed-static-facts.json','source-bound-joins.json','counter-frontier.json','alias-decisions.json','actual-canonical-model.json'):
    data=json.loads((t.d/name).read_text())
    if name=='alias-decisions.json':data['pointer_origins']['domains'][0]['unknown']=True
    Path(tmp,name).write_text(json.dumps(data))
   with self.assertRaisesRegex(ValueError,'unknown/public/native'):Trace(tmp)
 def test_recursive_effect_closure_declines(self):
  t=self.trace();name=next(n for n in t.relevant if n!=t.root['owner']);t.fn[name]['body'].append({'call':{'target':name,'args':[]}});self.assert_declines(t,'recursive effect closure')
 def test_unknown_statement_declines(self):
  t=self.trace();t.fn[t.root['owner']]['body'].append({'future_statement':{}});self.assert_declines(t,'unsupported statement effect')
 def test_unbounded_effect_loop_declines(self):
  t=self.trace();t.fn[t.root['owner']]['body'].append({'while_stmt':{'condition':{'value':{'bool':True}},'body':[]}});self.assert_declines(t,'unbounded loop')
 def test_unsigned_wrap_widens_instead_of_assuming_monotone(self):
  t=self.trace();owner=next(f['name']for f in t.fn.values()if any(t.counter_target(f['name'],s.get('assign',{}).get('name',''))for s,_ in t.statement_paths(f['body'],f['name'])));s=next(s for s,_ in t.statement_paths(t.fn[owner]['body'],owner)if tag(s)=='assign'and t.counter_target(owner,s['assign']['name']));e=s['assign']['value'];self.assertEqual(t.value(owner,e,(0,254)),(1,255));self.assertIsNone(t.value(owner,e,(0,255)));self.assertIsNone(t.merge(None,(0,10)))
 def test_fixed_alias_overlap_kills_before_next_index(self):
  t=self.trace();owner=next(r['owner']for r in t.bounds['accesses']if r['mode']=='field_write'and r['spans'][0]['byte_min']>t.coff);row=next(r for r in t.bounds['accesses']if r['owner']==owner and r['mode']=='field_write'and r['spans'][0]['byte_min']>t.coff);site=row['source_site'];t.records[site][0]['spans'][0]['byte_min']=t.coff;t.records[site][0]['spans'][0]['byte_end_max']=t.coff+1;self.assert_declines(t,'counter index after overlap-kill')
if __name__=='__main__':unittest.main(verbosity=2)
