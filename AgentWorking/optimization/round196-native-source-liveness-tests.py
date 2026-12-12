"""Independent effects/schema checks, including explicit accumulator spelling."""
from source_liveness import A,X,Y,NZ,source_reads,dead
from pathlib import Path
import json,sys
sys.path.insert(0,'scripts');from optimization_report import digest
n=Path(__file__).parent;rows=[]
def check(name,body,mask,expected):
 lines=('; zeropage_section_begin owner=function:f kind=code\nf:\n'+body+'    rts\n; zeropage_section_end owner=function:f kind=code\n').splitlines();observed=dead(lines,3,set(),mask,owner_index=2);assert observed==expected,(name,observed,expected);rows.append(dict(name=name,expected=expected))
check('explicit accumulator reads A before ROR writes carry','    txa\n    ror a\n    lda #4\n',A|NZ,False)
check('implicit accumulator reads A before ROR writes carry','    txa\n    ror\n    lda #4\n',A|NZ,False)
check('indexed load consumes X before a later overwrite','    tax\n    lda $c100,x\n    ldx #4\n',X|NZ,False)
check('indexed indirect source consumes Y','    tay\n    lda (ptr),y\n    ldy #4\n',Y|NZ,False)
check('raw call observes surviving outputs','    tax\n    jsr f\n    ldx #4\n',X|NZ,False)
check('source consumer survives physical overwrite','    txa\n; zeropage_private_local_store owner=f binding=v label=f_v byte=0 register=a\n    tya\n',A|NZ,False)
check('unrelated source consumer does not read A or NZ','    txa\n; zeropage_private_local_store owner=f binding=v label=f_v byte=0 register=x\n    tya\n',A|NZ,True)
check('unknown event is not silently ignored','    txa\n; zeropage_future_flags\n    tya\n',A|NZ,False)
check('remaining copy reads the supposedly dead producer','    tax\n    txa\n    sta $c110\n    ldx #0\n',X|NZ,False)
check('all branch paths overwrite the dead output','    txa\n    bcc other\n    lda #1\n    jmp done\nother:\n    lda #2\ndone:\n',A|NZ,True)
check('one branch reads a virtual source value','    txa\n    bcc other\n    lda #1\n    jmp done\nother:\n; zeropage_private_local_store owner=f binding=v label=f_v byte=0 register=a\n    lda #2\ndone:\n',A|NZ,False)
check('unknown event after extra whitespace remains a barrier','    txa\n;    zeropage_future_flags\n    tya\n',A|NZ,False)
check('source consumer after extra whitespace remains a read','    txa\n;    zeropage_private_local_store owner=f binding=v label=f_v byte=0 register=a\n    tya\n',A|NZ,False)
for marker in ('; zeropage_private_local_store register=a','; zeropage_private_local_store owner=f binding=v label=f_v byte=0 register=a register=x','; zeropage_private_arena_store owner=f binding=v offset=2 width=1 fp=51200 byte=1 register=a'):
 assert source_reads(marker)is None;rows.append(dict(malformed_marker_rejected=marker))
(n/'source-liveness-tests.json').write_text(json.dumps(dict(status='green',cases=len(rows),rows=rows,sha256={str(p):digest(p)for p in(Path(__file__),n/'source_liveness.py',n/'legacy_shift_audit.py')}),indent=2)+'\n');print(len(rows),'independent liveness effect/source cases passed')
