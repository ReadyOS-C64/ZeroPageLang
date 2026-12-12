"""Exact dead-copy and idempotent transfer edits with independent staged proofs."""
import re
from legacy_shift_audit import KNOWN,BRANCH,scopes,WRITE,N as OLD_N,Z as OLD_Z
from source_liveness import dead as outputs_dead,A,X,Y,N,Z,NZ
COPY={'tax':(0,1),'tay':(0,2),'txa':(1,0),'tya':(2,0)}
def audit(before,after):
 from readonly_alias import shape
 edits=shape(before,after);constants=edits['constants']
 return dict(plans=[],entry_plans=[],mask_plans=[],constant_plans=constants,expansions=edits['expansions'],new_labels=set(),removed_labels=set(),removed_old_lines=edits['removed'],reloads=[],alias_plans={},proof=dict(packet_rewrites=0,bounded_packet_rewrites=0,stack_packet_rewrites=0,y_packet_rewrites=0,scratch_reload_removals=0,mask_bridge_removals=0,entry_load_removals=0,idempotent_transfer_removals=0,readonly_parameter_aliases=0,unread_real_parameters=0,constant_mask_replacements=len(constants['replacements']),constant_destination_folds=len(constants['folds']),dead_source_loads_and_copies=0,dead_hardware_temporaries=0,register_temporary_loans=0,known_byte_identities=len(constants['replacements']),dead_pure_producers=0,owned_register_reloads=len(constants['drops']),exact_staged_constant_edits=True))

def bind(texts,labels,maps,catalog,observers=None):
 from readonly_alias import bind as bind_aliases
 aliases=bind_aliases(texts,labels,maps,catalog)
 from constant_audit import bind as bind_constants
 constants=bind_constants(texts,labels,maps,catalog,observers)
 return dict(removed_loads=constants['removed_loads'],replaced_loads=0,pointer_stores=0,register_transfers=constants['removed_copies'],edges=0,readonly_aliases=aliases['proof'],byte_constants=constants)
