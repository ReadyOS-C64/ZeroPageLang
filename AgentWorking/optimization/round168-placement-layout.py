import collections,ctypes as c,json,sys
from pathlib import Path
if not __debug__:raise SystemExit('Verification requires assertions')
sys.path.insert(0,'scripts')
from verify_pointer_reuse import Image
from optimization_report import digest
from call_calibration_protocol import oracle
w=Path('build/opt-after/round168');library=Path('build/opt-after/round13/peddle-profile.dylib');lib=c.CDLL(str(library.resolve()));files=[Path(__file__),library];rows=[]
branch={0x10:(0x80,False),0x30:(0x80,True),0x50:(0x40,False),0x70:(0x40,True),0x90:(1,False),0xb0:(1,True),0xd0:(2,False),0xf0:(2,True)}
indexed={0x19,0x1d,0x39,0x3d,0x59,0x5d,0x79,0x7d,0xb9,0xbd,0xbc,0xbe,0xd9,0xdd,0xf9,0xfd};indirect={0x11,0x31,0x51,0x71,0xb1,0xd1,0xf1}
n=w/'native'
for source in sorted(n.glob('placement-*.zp64')):
 profile=source.stem;workload='leaf'if profile.startswith('placement-leaf-')else'nested';rate=8 if workload=='leaf'else 28
 metadata=json.loads((n/(profile+'-after-layouts.json')).read_text());base=metadata['stack_base'];sp=metadata['zp_sp'];fp=metadata['zp_fp'];files.extend((source,n/(profile+'-after-layouts.json')))
 for count in (0,1,255):
  phases=[]
  for phase in ('before','after'):
   path=n/(profile+'-'+phase+'.prg');files.extend(Path(str(path)+suffix)for suffix in ('','.asm','.labels','.zpmap.json'));im=Image(lib,path);m=im.machine
   try:
    im.reset(m);im.set_sp(m,0xf9);im.set_p(m,0x20);im.set_pc(m,im.labels['benchmark']);im.write(m,0x1fa,0xff);im.write(m,0x1fb,0xcd);im.write(m,1,0x37)
    for a,v in ((0xc100,255),(0xc101,255),(0xc102,count),(sp,base&255),(sp+1,base>>8),(fp,base&255),(fp+1,base>>8)):im.write(m,a,v)
    totals=collections.Counter();sites=collections.Counter()
    for _ in range(200000):
     r=im.regs(m);pc=r.pc
     if pc==0xce00:break
     op=im.read(m,pc);assert op!=0;im.step(m);following=im.regs(m);cycles=following.cycles-r.cycles
     if op in branch:
      mask,want=branch[op];taken=bool(r.p&mask)==want;disp=im.read(m,pc+1);disp=disp-256 if disp>=128 else disp;target=(pc+2+disp)&65535;assert following.pc==(target if taken else(pc+2)&65535)
      extra=cycles-2-int(taken);assert extra in(0,1);totals['branch_base']+=2+int(taken);totals['branch_page']+=extra
      if extra:sites[pc]+=extra
     elif op in indexed:
      extra=cycles-4;assert extra in(0,1);totals['indexed_base']+=4;totals['indexed_page']+=extra
     elif op in indirect:
      extra=cycles-5;assert extra in(0,1);totals['indexed_base']+=5;totals['indexed_page']+=extra
     elif op==0x4c:totals['JMP_absolute']+=cycles
     else:totals['other']+=cycles
    else:raise AssertionError('execution budget')
    r=im.regs(m);assert r.sp==0xfb and sum(totals.values())==r.cycles
    assert im.read(m,0xc110)|(im.read(m,0xc111)<<8)==oracle(workload,65535,count)

    phases.append(dict(cycles=r.cycles,categories=dict(totals),branch_page_sites=dict(sites),prg_sha256=digest(path)))
   finally:im.close()
  delta={k:phases[1]['categories'].get(k,0)-phases[0]['categories'].get(k,0)for k in set(phases[0]['categories'])|set(phases[1]['categories'])}
  assert delta.get('branch_page')in(0,1)and delta.get('other')==-rate*count and sum(delta.values())==delta.get('branch_page')-rate*count
  assert all(v==0 for k,v in delta.items()if k not in('branch_page','other'))
  rows.append(dict(profile=profile,count=count,seed=65535,observed=phases,category_deltas=delta));print(profile,count,delta,flush=True)
(w/'placement-layout-proof.json').write_text(json.dumps(dict(status='green',paired_cases=len(rows),rows=rows,method='Independent actual instruction stepping of all six source-identical page/ZP/arena placement variants at zero/one/255. Recurrences match. Each nested body saves 28 cycles per iteration and may add one branch-page cycle per complete call; leaf saves eight per iteration. No indexed/JMP/branch-base timing delta. This supplements full CPU/source-role comparisons and accounts for the native negative-one minimum on zero-count nested calls.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n')
