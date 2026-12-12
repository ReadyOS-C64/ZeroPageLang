import collections,ctypes,hashlib,json,re,subprocess,sys

if not __debug__:
    raise SystemExit("Native calibration verification requires assertions; run Python without -O.")
from pathlib import Path
repo=Path.cwd();base=repo/'build/opt-after/round150/calibration';work=repo/'build/opt-after/round151/profile';work.mkdir(exist_ok=True)
sys.path.insert(0,str(base));sys.path.insert(0,str(repo/'scripts'))
from protocol import cases
from measure import seed_memory,INITIAL_SP
from verify_pointer_reuse import Image
def sha(p):return hashlib.sha256(Path(p).read_bytes()).hexdigest()
data=json.loads((base/'measurements.json').read_text());row=next(r for r in data['rows']if r['compiler']=='zeropage-r150'and r['workload']=='odd_constant_multiply');p=base/row['image'];assembly=Path(str(p)+'.asm');listing=work/'odd.lst';replay=work/'odd.prg'
subprocess.run(['../zeropage-tooling/bin/64tass','-q','--cbm-prg','--line-numbers','--verbose-list','--list='+str(listing),'-o',str(replay),str(assembly)],capture_output=True,check=True);assert replay.read_bytes()==p.read_bytes()
texts=assembly.read_text().splitlines();regions={};active='benchmark'
for n,line in enumerate(texts,1):
 if (m:=re.search(r'zeropage_inline_begin function=(\w+)',line)):active=m[1]
 regions[n]=active
 if 'zeropage_inline_end'in line:active='benchmark'
pc_map={}
for line in listing.read_text().splitlines():
 parts=line.split('\t')
 if len(parts)<3 or not parts[0].isdigit()or not re.fullmatch(r'\.[0-9a-fA-F]+',parts[1])or not re.fullmatch(r'[0-9a-fA-F]{2}(?: [0-9a-fA-F]{2})*',parts[2]):continue
 n=int(parts[0]);source=texts[n-1].strip();m=re.fullmatch(r'([a-z]{3})(?:\s+([^;]+))?',source)
 if m:pc_map[int(parts[1][1:],16)]=(regions[n],m[1],(m[2]or'').strip(),bytes.fromhex(parts[2]))
lib=ctypes.CDLL(str(repo/'build/opt-after/round13/peddle-profile.dylib'));im=Image(lib,p);machine=im.machine;load=lib.zeropage_peddle_load;load.argtypes=[ctypes.c_void_p,ctypes.c_uint16,ctypes.POINTER(ctypes.c_uint8),ctypes.c_size_t];load.restype=None
groups=collections.Counter();owners=collections.Counter();memory=collections.Counter();mnemonics=collections.Counter();results=[]
mapping=json.loads(Path(str(p)+'.zpmap.json').read_text());storage=[s for s in mapping['sections']if s['start']is not None and s['kind']!='code'];origin=row['footprint']['load_address'];end=row['footprint']['load_end_exclusive'];prg=p.read_bytes()
def group(op):
 if op in('lda','ldx','ldy'):return'loads'
 if op in('sta','stx','sty'):return'stores'
 if op in('tax','tay','txa','tya','tsx','txs'):return'transfers'
 if op in('pha','pla','php','plp'):return'hardware_saves'
 if op in('asl','lsr','rol','ror'):return'shifts_rotates'
 if op in('adc','sbc','and','ora','eor','cmp','cpx','cpy','inx','iny','dex','dey'):return'alu_compare'
 if op in('jsr','rts'):return'calls_returns'
 return'control_flags'
try:
 for case in cases('odd_constant_multiply'):
  image=seed_memory(prg,origin,end,case);raw=(ctypes.c_uint8*65536).from_buffer(image);load(machine,0,raw,65536);im.reset(machine);im.set_pc(machine,row['sys_entry']);im.set_sp(machine,INITIAL_SP);im.set_a(machine,0);im.set_x(machine,0);im.set_y(machine,0);im.set_p(machine,0x24)
  for _ in range(100):
   if im.regs(machine).pc==row['benchmark_entry']:break
   im.step(machine)
  else:raise AssertionError('startup budget')
  first=im.regs(machine);local=collections.Counter()
  for _ in range(10000):
   r=im.regs(machine);owner,op,operand,encoded=pc_map[r.pc];assert im.read(machine,r.pc)==encoded[0];im.step(machine);following=im.regs(machine);cycles=following.cycles-r.cycles
   groups[group(op)]+=cycles;owners[owner]+=cycles;mnemonics[op]+=cycles;local[group(op)]+=cycles
   if operand and not operand.startswith('#')and op not in('bcc','bcs','beq','bne','bmi','bpl','bvc','bvs','jmp','jsr'):
    assert '('not in operand and ','not in operand
    address=int.from_bytes(encoded[1:],'little');kind='input_ports'if 0xc100<=address<0xc104 else'output_ports'if 0xc110<=address<0xc11c else'zero_page'if address<256 else'other'
    for section in storage:
     if section['start']<=address<section['end']:kind='compiler_scratch'if section['kind']=='scratch'else'resident_values';break
    memory[kind]+=cycles
   if op=='rts'and r.sp==first.sp:break
  else:raise AssertionError('timed budget')
  saved=next(c for c in row['cases_detail']if c['name']==case.name);actual=following.cycles-first.cycles;assert actual==saved['cycles']and following.instructions-first.instructions==saved['instructions']
  assert bytes(im.read(machine,0xc110+i)for i in range(len(case.outputs)))==case.outputs
  results.append(dict(case=case.name,cycles=actual,instructions=following.instructions-first.instructions,groups=dict(local)))
finally:im.close()
assert sum(groups.values())==sum(owners.values())==row['metrics']['cycles']and mnemonics['jsr']==0
report=dict(cases=len(results),cycles=sum(groups.values()),groups=dict(groups),inline_owners=dict(owners),memory_operand_cycles=dict(memory),mnemonic_cycles=dict(mnemonics),rows=results,method='Instruction-level replay of every frozen R150 odd-factor input. Exact reassembled bytes and per-case cycles/instructions/output match the independent native calibration. Inline source spans come from numbered 64tass listing; high output stores outside an inline marker remain benchmark-owned. Memory categories attribute instruction cycles, not separate bus accesses.',sha256={str(q):sha(q)for q in [Path(__file__),p,assembly,Path(str(p)+'.labels'),listing,base/'measurements.json',repo/'build/opt-after/round13/peddle-profile.dylib']})
(work/'result.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps({k:v for k,v in report.items()if k not in('rows','sha256')},indent=2))
