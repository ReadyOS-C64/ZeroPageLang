"""Expose retained-branch page effects separately from executed deleted transfers."""
import collections,ctypes as c,json,re,sys
from pathlib import Path
if not __debug__:raise SystemExit('Verification requires assertions')
sys.path.insert(0,'scripts');from optimization_report import digest
from verify_pointer_reuse import Image
w=Path('build/opt-after/round187');width=w/'transfer-bytes.json';decoded=json.loads(width.read_text());library=Path('build/opt-after/round13/peddle-profile.dylib');lib=c.CDLL(str(library.resolve()));files=[Path(__file__),width,library];rows=[];metrics=[json.loads((w/('corpus-'+p+'.json')).read_text())for p in('before','after')];files.extend(w/('corpus-'+p+'.json')for p in('before','after'))
branch={0x10:(0x80,False),0x30:(0x80,True),0x50:(0x40,False),0x70:(0x40,True),0x90:(1,False),0xb0:(1,True),0xd0:(2,False),0xf0:(2,True)}
indexed={0x19,0x1d,0x39,0x3d,0x59,0x5d,0x79,0x7d,0xb9,0xbd,0xbc,0xbe,0xd9,0xdd,0xf9,0xfd};indirect={0x11,0x31,0x51,0x71,0xb1,0xd1,0xf1}
for code in decoded['rows']:
 if code['kind']!='corpus':continue
 source=code['source'];phases=[];selected=[{p['pc']for p in code['deleted']},set()]
 for phase,metric in enumerate(metrics):
  row=metric[source];path=Path(row['artifact']);files.extend(Path(str(path)+s)for s in('','.asm','.labels','.zpmap.json'));im=Image(lib,path);m=im.machine;counts=collections.Counter();hits=collections.Counter();intercepted=0;instructions=0
  try:
   im.reset(m);im.set_sp(m,255);im.write(m,1,0x37);im.set_pc(m,im.labels.get('zeropage_entry')if'zeropage_zp_enter'in im.labels else im.labels['main']);hooks={v:k.removeprefix('zeropage_test6502_')for k,v in im.labels.items()if k.startswith('zeropage_test6502_')}
   for _ in range(1000000):
    r=im.regs(m);pc=r.pc
    if pc==im.labels.get('zeropage_test_exit'):break
    op=im.read(m,pc);assert op!=0,(source,hex(pc))
    if op==0x20:
     target=im.read(m,pc+1)|(im.read(m,pc+2)<<8)
     if target in hooks:
      hook=hooks[target];intercepted+=1
      if hook=='pass':break
      if m1:=re.fullmatch(r'expect_equal_(u8|i8|bool|u16)_([0-9a-f]+)_([0-9a-f]+)',hook):
       value=r.a|(r.x<<8)if m1[1]=='u16'else r.a;assert value==int(m1[3],16),(source,hook,value)
      elif m1:=re.fullmatch(r'expect_mem_(u8|u16)_([0-9a-f]+)_([0-9a-f]+)_([0-9a-f]+)',hook):
       address=int(m1[3],16);value=im.read(m,address)
       if m1[1]=='u16':value|=im.read(m,(address+1)&65535)<<8
       assert value==int(m1[4],16),(source,hook,value)
      elif m1:=re.fullmatch(r'hit_([0-9a-f]+)',hook):hits[int(m1[1],16)]+=1
      elif m1:=re.fullmatch(r'expect_hit_count_([0-9a-f]+)_([0-9a-f]+)',hook):assert hits[int(m1[1],16)]==int(m1[2],16)
      else:raise AssertionError(('unsupported/nonpassing trace hook',source,hook))
      im.set_pc(m,pc+3);continue
    im.step(m);n=im.regs(m);cycles=n.cycles-r.cycles;instructions+=1
    if pc in selected[phase]:counts['deleted_transfers']+=cycles
    elif op in branch:
     mask,want=branch[op];taken=bool(r.p&mask)==want;extra=cycles-2-int(taken);assert extra in(0,1);counts['branch_base']+=2+int(taken);counts['branch_page']+=extra
    elif op in indexed:
     extra=cycles-4;assert extra in(0,1);counts['indexed_base']+=4;counts['indexed_page']+=extra
    elif op in indirect:
     extra=cycles-5;assert extra in(0,1);counts['indexed_base']+=5;counts['indexed_page']+=extra
    else:counts['retained_other']+=cycles
   else:raise AssertionError('budget')
   assert sum(counts.values())==im.regs(m).cycles==row['cycles'],(source,phase,counts,im.regs(m).cycles,row['cycles'])
   assert intercepted==row['intercepted_calls']and instructions==row['instructions'],(source,phase,intercepted,instructions,row)
   phases.append(dict(cycles=im.regs(m).cycles,categories=dict(counts),intercepted=intercepted,instructions=instructions))
  finally:im.close()
 delta={k:phases[1]['categories'].get(k,0)-phases[0]['categories'].get(k,0)for k in set(phases[0]['categories'])|set(phases[1]['categories'])};assert delta.get('retained_other',0)==delta.get('branch_base',0)==delta.get('indexed_base',0)==0
 rows.append(dict(source=source,phases=phases,deltas=delta));print(Path(source).name,delta,flush=True)
proof=dict(status='green',paired_cases=len(rows),executed_deleted_transfer_cycles=sum(-r['deltas'].get('deleted_transfers',0)for r in rows),branch_page_cycle_delta=sum(r['deltas'].get('branch_page',0)for r in rows),indexed_page_cycle_delta=sum(r['deltas'].get('indexed_page',0)for r in rows),rows=rows,method='Step all changed pure corpus fixtures using the same reset/main entry and zero-cost assertion-hook protocol as the full host runner. Independently validate numeric/hit assertions; instruction, hook and cycle counts must reproduce both saved host phases exactly. Label-and-reassemble width audit identifies actual removed transfer PCs. Separate executed deleted-transfer cycles from retained branch base/page and other instructions; expose all page-layout penalties and benefits rather than attributing every cycle delta to a replacement.',sha256={str(p):digest(p)for p in files})
(w/'corpus-layout.json').write_text(json.dumps(proof,indent=2)+'\n')
