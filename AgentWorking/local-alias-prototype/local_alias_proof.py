"""Read-only proof sketch. Inputs are owned typed/canonical/access facts, not labels-as-types.
No target code or allocations are changed. A missing proof yields not_proven.
"""
from dataclasses import dataclass, field
from typing import Optional

@dataclass(frozen=True)
class Object:
    identity:str
    label:str
    frame:int
    offset:int
    size:int
    domain:int=1
    valid:bool=True
    address:Optional[int]=None

@dataclass(frozen=True)
class Access:
    site:str
    kind:str # direct, indexed, absolute, zp_indexed, unknown
    root:Optional[str]=None
    low:int=0
    high:int=0
    width:int=1
    absolute_base:Optional[int]=None
    certificate:Optional[str]=None

@dataclass
class Decision:
    identity:str
    reasons:list=field(default_factory=list)
    @property
    def proved(self):return not self.reasons

@dataclass(frozen=True)
class Origin:
    root:str
    alias:str

@dataclass
class Origins:
    finite:set=field(default_factory=set)
    unknown:bool=False
    def merge(self,other):
        before=(frozenset(self.finite),self.unknown)
        self.finite|=other.finite;self.unknown|=other.unknown
        return before!=(frozenset(self.finite),self.unknown)

def origin_closure(seeds,edges,unknown_memory_write=False):
    """Finite-set interprocedural/copy closure; unknown writes invalidate domains.
    Call/return/assignment edges must come from typed source producer. Unknown
    public arguments are seeded unknown, even if main also supplies a known root.
    """
    result={k:Origins(set(v.finite),v.unknown)for k,v in seeds.items()}
    for a,b in edges:result.setdefault(a,Origins());result.setdefault(b,Origins())
    changed=True
    while changed:
        changed=False
        for source,dest in edges:changed|=result[dest].merge(result[source])
    if unknown_memory_write:
        for domain in result.values():domain.unknown=True
    return result

def overlap(a,b,c,d):return a<d and c<b

def decide(objects,candidates,accesses,pool,layout_observer=False,escaped=()):
    """Full-width source-root/canonical proof with a conservative future ZP mask.
    Bounded rooted accesses must stay inside their complete object. Unknown or
    out-of-object footprints pin globally; before-only nonoverlap cannot justify
    relocation. A finite absolute footprint needs both old-address and future-
    pool nonoverlap. Future unique whole-cell ownership remains a policy invariant.
    """
    roots={r.identity:r for r in objects};out=[]
    for identity in candidates:
        candidate=roots[identity];d=Decision(identity)
        if not candidate.valid or candidate.size not in (1,2):d.reasons.append({'reason':'invalid_candidate_storage'})
        if layout_observer:d.reasons.append({'reason':'layout_observer'})
        if identity in escaped:d.reasons.append({'reason':'source_address_escape'})
        for a in accesses:
            reason=None
            if a.width<1 or a.low>a.high:reason='invalid_access_extent'
            elif a.kind=='unknown':reason='unknown_pointer_or_memory_domain'
            elif a.kind not in ('direct','indexed','absolute','zp_indexed'):reason='unsupported_access_mode'
            elif a.kind in ('absolute','zp_indexed'):
                if a.absolute_base is None:reason='unknown_absolute_base'
                else:
                    lo=a.absolute_base+a.low;end=a.absolute_base+a.high+a.width
                    if lo<0 or end>65536:reason='effective_address_16bit_wrap'
                    elif a.kind=='zp_indexed'and (lo<0 or end>256):reason='effective_address_8bit_wrap'
                    elif any(lo<=p<end for p in pool):reason='possible_new_zero_page_alias'
                    elif candidate.address is None:reason='unknown_before_physical_layout'
                    elif overlap(lo,end,candidate.address,candidate.address+candidate.size):reason='existing_absolute_alias'
            elif a.root not in roots:reason='missing_canonical_root'
            else:
                root=roots[a.root];lo=root.offset+a.low;end=root.offset+a.high+a.width
                if not root.valid:reason='invalid_access_storage'
                elif root.frame==candidate.frame and overlap(lo,end,candidate.offset,candidate.offset+candidate.size)and a.root!=identity:reason='cross_base_canonical_alias'
                elif a.low<0 or a.high+a.width>root.size:reason='unproved_out_of_object_extent'
                elif a.kind=='indexed'and not a.certificate:reason='missing_index_bound_certificate'
                elif root.frame!=candidate.frame and (root.domain==0 or root.domain!=candidate.domain):reason='unproved_storage_domain_disjointness'
                elif a.root==identity and a.kind!='direct':reason='indexed_or_indirect_candidate_slot'
            if reason:d.reasons.append({'site':a.site,'reason':reason})
        out.append(d)
    return out
