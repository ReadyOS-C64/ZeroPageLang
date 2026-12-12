import unittest
from local_alias_proof import *
class ProofTests(unittest.TestCase):
 def objects(self):return [Object('neighbor','F_neighbor',1,1,1,address=0x1001),Object('cell','F_cell',1,0,1,address=0x1000),Object('array','G_array',2,0,9,address=0x2000)]
 def reasons(self,accesses,**kw):return [x['reason']for x in decide(self.objects(),['cell'],accesses,set(range(2,0x90)),**kw)[0].reasons]
 def test_crossbase_neighbor_and_full_word_last_byte(self):
  self.assertIn('cross_base_canonical_alias',self.reasons([Access('neighbor-minus-one','direct','neighbor',-1,-1)]))
  roots=[Object('base','base',1,0,1),Object('word','word',1,1,2)]
  self.assertIn('cross_base_canonical_alias',[r['reason']for r in decide(roots,['word'],[Access('word-crossing','direct','base',0,0,2)],set())[0].reasons])
 def test_wrapping_access_is_declined_without_truncating_input(self):
  self.assertIn('effective_address_16bit_wrap',self.reasons([Access('word-at-FFFF','absolute',width=2,absolute_base=65535)]))
  self.assertIn('effective_address_8bit_wrap',self.reasons([Access('ZP-X-wrap','zp_indexed',low=0,high=2,absolute_base=255)]))
 def test_bounded_copy_uses_complete_root_and_exact_byte_count(self):
  self.assertEqual([],self.reasons([Access('copy9','indexed','array',0,8,1,certificate='closed-copy-loop')]))
  self.assertIn('unproved_out_of_object_extent',self.reasons([Access('copy10','indexed','array',0,9,1,certificate='closed-copy-loop')]))
  self.assertIn('missing_index_bound_certificate',self.reasons([Access('unproved-small','indexed','array',0,8)]))
 def test_unknown_public_pointer_pins_whole_image(self):
  self.assertIn('unknown_pointer_or_memory_domain',self.reasons([Access('public-pointee','unknown')]))
 def test_layout_observer_guard_is_not_limited_to_same_owner(self):
  self.assertIn('layout_observer',self.reasons([],layout_observer=True))
 def test_fixed_external_ranges_require_old_and_future_disjointness(self):
  self.assertEqual([],self.reasons([Access('C100','absolute',absolute_base=0xc100)]))
  self.assertIn('possible_new_zero_page_alias',self.reasons([Access('low-workspace','absolute',absolute_base=0x20)]))
  self.assertIn('existing_absolute_alias',self.reasons([Access('old-cell','absolute',absolute_base=0x1000)]))
 def test_finite_call_return_union_and_unknown_native_roots(self):
  r=origin_closure({'main':Origins({Origin('game','main_game')}),'trial':Origins({Origin('trial','trial')}),'public':Origins(unknown=True)},[('main','callee'),('trial','callee'),('callee','returned')]);self.assertEqual(2,len(r['returned'].finite));self.assertFalse(r['returned'].unknown)
  r=origin_closure({'main':r['main'],'public':Origins(unknown=True)},[('main','callee'),('public','callee')]);self.assertTrue(r['callee'].unknown)
 def test_unbounded_writes_can_clobber_pointer_cells(self):
  r=origin_closure({'main':Origins({Origin('game','main_game')})},[('main','callee')],unknown_memory_write=True);self.assertTrue(r['callee'].unknown)
 def test_direct_owned_slots_and_escaped_slots_remain_distinct(self):
  self.assertEqual([],self.reasons([Access('owned','direct','cell')]))
  self.assertIn('source_address_escape',self.reasons([Access('owned','direct','cell')],escaped=['cell']))

class ActualSourceJoinTests(unittest.TestCase):
 def setUp(self):
  import pathlib,json
  self.base=pathlib.Path(__file__).parent/'cases';self.json=json
 def load(self,case,name):return self.json.load(open(self.base/case/name))
 def test_actual_core_conditional_origins_for_ranges_tables_and_boolean_guard(self):
  o=self.load('core_scalars','alias-decisions.json')['pointer_origins'];self.assertEqual(13,len(o['domains']));self.assertFalse(any(x['unknown']for x in o['domains']));self.assertEqual(2,len({v['root']for d in o['domains']for v in d['finite']}))
  r=self.load('core_scalars','source-bound-joins.json');self.assertEqual(7,len(r['for_source_certificates']));self.assertEqual(1,len(r['guard_implications']));self.assertEqual(3,r['unresolved_source_access_records']);self.assertFalse(r['eligibility_authorized'])
  self.assertTrue(all(x['index_interval']['max']==255 for x in r['unresolved']));self.assertEqual(70,r['conditionally_contained_records'])
 def test_actual_generated_copy_certificate_rejects_alternate_entry(self):
  from audit import lines_and_copy_certificates
  code='ldx #0\ncopy:\nlda source,x\nsta target,x\ninx\ncpx #9\nbne copy\n'
  self.assertEqual(2,len(lines_and_copy_certificates(code)[1]));self.assertEqual(0,len(lines_and_copy_certificates(code+'jmp copy\n')[1]));self.assertEqual(0,len(lines_and_copy_certificates(code.replace('inx','extra:\ninx'))[1]))
 def test_actual_public_unknown_input_is_not_removed_by_known_main_origin(self):
  r=self.load('public_unknown','alias-decisions.json');self.assertEqual(1,r['actual_parameter_claims']);self.assertEqual(0,r['proved_existing_parameter_cells']);domains=r['pointer_origins']['domains'];self.assertTrue(any(x['owner']=='worker'and x['unknown']for x in domains))
 def test_actual_literal_word_wrap_remains_a_valid_but_unproved_footprint(self):
  r=self.load('literal_wrap','source-bound-joins.json');self.assertTrue(any(a['wraps_16bit']and a['width_from_actual_pointer_descriptor']==2 for n in r['unresolved']for a in n.get('finite_absolute_targets',[])))
 def test_actual_counter_summary_does_not_hide_cross_field_alias(self):
  r=self.load('core_scalars','counter-frontier.json')['rows'][0];self.assertEqual(10,r['maximum_prefix_if_no_alias_clobber']);self.assertFalse(r['authorization']);self.assertTrue(any(x['first_index_overlapping_counter']==10 and x['inside_complete_root']for x in r['cross_field_counter_overlaps']))

 def test_actual_emitter_field_views_have_whole_root_parent_and_exact_canonical_offsets(self):
  inventory=self.load('core_scalars','typed-static-facts.json');model=self.load('core_scalars','actual-canonical-model.json');binding={b['label']:b for b in model['bindings']};self.assertEqual(24,len(inventory['fields']))
  for f in inventory['fields']:
   r=inventory['roots'][f['parent_root_index']];self.assertEqual(r['owner'],f['owner']);self.assertLessEqual(f['byte_offset_from_root']+f['width'],r['width']);self.assertEqual(f['byte_offset_from_root'],binding[f['label']]['offset']-binding[r['label']]['offset']);self.assertNotIn(f['label'],{c['label']for c in inventory['cells']})

if __name__=='__main__':unittest.main()
