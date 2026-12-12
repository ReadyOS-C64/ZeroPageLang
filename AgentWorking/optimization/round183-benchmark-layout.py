import collections,ctypes as c,json,sys
from pathlib import Path
if not __debug__:raise SystemExit('Verification requires assertions')
sys.path.insert(0,'scripts')
from verify_pointer_reuse import Image
from optimization_report import digest
from call_calibration_protocol import oracle,cases
w=Path('build/opt-after/round183');library=Path('build/opt-after/round13/peddle-profile.dylib');lib=c.CDLL(str(library.resolve()));files=[Path(__file__),library];rows=[]
branch={0x10:(0x80,False),0x30:(0x80,True),0x50:(0x40,False),0x70:(0x40,True),0x90:(1,False),0xb0:(1,True),0xd0:(2,False),0xf0:(2,True)}
indexed={0x19,0x1d,0x39,0x3d,0x59,0x5d,0x79,0x7d,0xb9,0xbd,0xbc,0xbe,0xd9,0xdd,0xf9,0xfd};indirect={0x11,0x31,0x51,0x71,0xb1,0xd1,0xf1}
for profile,abi,workload in [(p,a,n)for p in('primary','default-entry')for a in('static','stack')for n in('branch','nested')]:
 paths=[Path('build/opt-after/round182/calls/zeropage-builds.json'),w/'calls/zeropage-builds.json']if profile=='primary'else[w/'controls-before-builds.json',w/'controls-after-builds.json']
 measurements=[Path('build/opt-after/round182/calls/zeropage-measurements.json'),w/'calls/zeropage-measurements.json']if profile=='primary'else[Path('build/opt-after/round182/controls-measurements.json'),w/'controls-measurements.json']
 manifests=[json.loads(p.read_text())for p in paths];metrics=[json.loads(p.read_text())for p in measurements];files+=paths+measurements
 for count in (0,1,255):
  chosen=next(c for c in cases(workload)if c.count==count and int.from_bytes(c.inputs[:2],'little')==65535)
  phases=[]
  for manifest,metric in zip(manifests,metrics,strict=True):
   build=next(r for r in manifest if r['compiler'].endswith(abi)and r['workload']==workload);path=Path(build['artifact']);files.extend(Path(str(path)+suffix)for suffix in ('','.asm','.labels','.zpmap.json'));im=Image(lib,path);m=im.machine
   try:
    im.reset(m);im.set_sp(m,0xf9);im.set_p(m,0x20);im.set_pc(m,im.labels['benchmark']);im.write(m,0x1fa,0xff);im.write(m,0x1fb,0xcd);im.write(m,1,0x37)
    for a,v in ((0xc100,255),(0xc101,255),(0xc102,count),(0xc103,count),(0xf7,0),(0xf8,0xc8),(0xf9,0),(0xfa,0xc8)):im.write(m,a,v)
    for offset,value in enumerate(chosen.inputs):im.write(m,0xc100+offset,value)
    totals=collections.Counter();sites=collections.Counter()
    for _ in range(200000):
     r=im.regs(m);pc=r.pc
     if pc==0xce00:break
     op=im.read(m,pc);assert op!=0;im.step(m);n=im.regs(m);cycles=n.cycles-r.cycles
     if op in branch:
      mask,want=branch[op];taken=bool(r.p&mask)==want;disp=im.read(m,pc+1);disp=disp-256 if disp>=128 else disp;target=(pc+2+disp)&65535;assert n.pc==(target if taken else(pc+2)&65535)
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
    assert im.read(m,0xc110)|(im.read(m,0xc111)<<8)==int.from_bytes(chosen.outputs,'little')
    row=next(r for r in metric['rows']if r['compiler'].endswith(abi)and r['workload']==workload);case=next(r for r in row['cases_detail']if r['name']==chosen.name);assert case['cycles']==r.cycles,(profile,count,case,r.cycles)
    phases.append(dict(cycles=r.cycles,categories=dict(totals),branch_page_sites=dict(sites),prg_sha256=digest(path)))
   finally:im.close()
  delta={k:phases[1]['categories'].get(k,0)-phases[0]['categories'].get(k,0)for k in set(phases[0]['categories'])|set(phases[1]['categories'])}
  expected=-5*sum(((chosen.inputs[2]+9*i)&255)>=64 for i in range(count)) if abi=='stack'and workload=='branch'else 0
  expected_other=0
  expected_indexed=expected
  expected_branch=0
  assert delta.get('branch_page')==0 and delta.get('other')==expected_other and delta.get('branch_base')==expected_branch and delta.get('indexed_base',0)==expected_indexed and sum(delta.values())==expected
  assert all(v==0 for k,v in delta.items() if k not in('branch_page','other','branch_base','indexed_base'))
  rows.append(dict(profile=profile,abi=abi,workload=workload,count=count,seed=65535,case=chosen.name,observed=phases,category_deltas=delta));print(profile,abi,workload,count,delta,flush=True)
(w/'benchmark-layout-proof.json').write_text(json.dumps(dict(status='green',paired_cases=len(rows),rows=rows,method='Independent instruction stepping of primary/default nested static and stack controls plus primary static leaf at zero/one/255 counts. Full cycles match source recurrence and saved per-case measurements. Primary/default stack branch omit a five-cycle indirect sample read only when sample>=64. Y setup and all other profiles remain unchanged. Nested controls are unchanged. All stack controls remain identical. Branch-page penalties and all retained timing categories agree',sha256={str(p):digest(p)for p in files}),indent=2)+'\n')
