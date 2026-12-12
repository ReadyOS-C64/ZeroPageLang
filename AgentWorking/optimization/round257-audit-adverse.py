"""Mutate real target opcodes; retain independent adverse journals."""
import json,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from call_calibration_measure import labels
w=Path('build/opt-after/round257');name='original';old=w/'applications/tictactoe_original-before.prg';after=w/'applications/tictactoe_original-after.prg';lab=labels(Path(str(after)+'.labels'));raw=after.read_bytes();off=lambda pc:pc-0x801+2
# Healthy exact two-case control uses its own file; never a canonical path.
base=[str(w/'native'),str(old),str(after),str(w/'native-original.plan'),'adverse',str(w/'adverse-healthy.jsonl')];q=subprocess.run(base,capture_output=True,text=True);(w/'adverse-healthy.log').write_text(q.stdout+q.stderr);q.check_returncode()
faults=[]
# Change only a real SEC in the public retained original glyph body. Its
# boolean A and screen behavior stay equal; full physical return C must fail.
start,end=lab['glyphFilled'],lab['glyphFilled_cell'];pc=next(pc for pc in range(start,end-2)if raw[off(pc):off(pc)+3]==b'\x38\xa9\x01');faults.append(('physical-return-carry',pc,b'\x38',b'\x18'))
# Wrong source high byte at the actual new final publication.
bind=json.load(open(w/'binding-proof.json'))['rows'][0];high=bind['new_write_sites'][1][0];pc=high-3;at=lab['drawCell_offset']+1;oldload=b'\xad'+at.to_bytes(2,'little');assert raw[off(pc):off(pc)+3]==oldload
faults.append(('publication-high',pc,oldload,b'\xad'+(at-1).to_bytes(2,'little')))
# Extra compiler-scratch write at a PC not licensed by the exact new pair.
# On the first cell its value can already equal the old high byte; an extra
# unpublished write is still forbidden by the independently bound protocol.
lo=lab['for_8_body'];hi=lab['zeropage_regional_inline_drawCell_glyphFilled_entry'];target=lab['zeropage_call_arg_0']+1;packet=b'\x8e'+target.to_bytes(2,'little');pc=next(pc for pc in range(lo,hi-2)if raw[off(pc):off(pc)+3]==packet);faults.append(('unlicensed-private-write',pc,packet,b'\x8e'+(lab['zeropage_ptr_value']+1).to_bytes(2,'little')))
rows=[]
for name,pc,oldbytes,newbytes in faults:
 assert raw[off(pc):off(pc)+len(oldbytes)]==oldbytes and len(oldbytes)==len(newbytes)
 fault=raw[:off(pc)]+newbytes+raw[off(pc)+len(oldbytes):];path=w/('fault-'+name+'.prg');path.write_bytes(fault);args=base.copy();args[2]=str(path);args[-1]=str(w/('fault-'+name+'.jsonl'));q=subprocess.run(args,capture_output=True,text=True);(w/('fault-'+name+'.log')).write_text(q.stdout+q.stderr);assert q.returncode==5,(name,q.returncode,q.stdout,q.stderr);rows.append(dict(name=name,pc=pc,original=oldbytes.hex(),fault=newbytes.hex(),return_code=q.returncode,artifact=str(path),log=str(w/('fault-'+name+'.log'))));print(name,'rejected actual target fault',flush=True)
(w/'adverse.json').write_text(json.dumps(dict(status='green',healthy_pairs=2,rows=rows,method='Actual assembled target opcode changes, independent adverse output paths. Physical helper SEC->CLC preserves returned A but raw physical flag cut catches it. Publication source-high fault fails exact actual word/byte value. Extra STX into private scratch can write an already equal value on first cell; the exact new writerPC/opcode/order protocol rejects it anyway. No source/CPU substitution or checker option weakens canonical runs.'),indent=2)+'\n')
