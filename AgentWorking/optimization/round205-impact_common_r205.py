"""Decode actual edits and attribute cycles/opcodes from independently stepped code."""
import collections,ctypes as c,json,os,re,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from verify_pointer_reuse import Image
sys.path.insert(0,'build/opt-after/round198/native');from assignments import symbols
from constant_audit import shape
from readonly_alias import records,PARAM
LIBRARY=Path('build/opt-after/round13/peddle-profile.dylib');LIB=c.CDLL(str(LIBRARY.resolve()))
BRANCH={0x10:(0x80,False),0x30:(0x80,True),0x50:(0x40,False),0x70:(0x40,True),0x90:(1,False),0xb0:(1,True),0xd0:(2,False),0xf0:(2,True)}
INDEXED={0x19,0x1d,0x39,0x3d,0x59,0x5d,0x79,0x7d,0xb9,0xbd,0xbc,0xbe,0xd9,0xdd,0xf9,0xfd};INDIRECT={0x11,0x31,0x51,0x71,0xb1,0xd1,0xf1}
OPCODES={'lda':{0xa9:(2,2),0xad:(3,4)},'ldx':{0xa2:(2,2),0xae:(3,4)},'ldy':{0xa0:(2,2),0xac:(3,4)},'tax':{0xaa:(1,2)},'tay':{0xa8:(1,2)},'txa':{0x8a:(1,2)},'tya':{0x98:(1,2)},'and':{0x29:(2,2),0x2d:(3,4)},'ora':{0x09:(2,2),0x0d:(3,4)},'eor':{0x49:(2,2),0x4d:(3,4)},'pha':{0x48:(1,3)},'pla':{0x68:(1,4)}}
OPCODES.update({op:{code:(width,2)}for op,code,width in [('cmp',0xc9,2),('cpx',0xe0,2),('cpy',0xc0,2),('inx',0xe8,1),('dex',0xca,1),('iny',0xc8,1),('dey',0x88,1),('asl',0x0a,1),('lsr',0x4a,1),('rol',0x2a,1),('ror',0x6a,1),('adc',0x69,2),('sbc',0xe9,2),('clc',0x18,1),('sec',0x38,1),('clv',0xb8,1)]})

def prepare(name,images,out):
 texts=[Path(str(p)+'.asm').read_text()for p in images];plan=shape(*texts);files=[];labels=[];sources=[];decoded=[];snapshots=[]
 old_indices={i for r in plan.get('loans',[])for i in(r['push'],r['pop'])}|{r['old_line']for r in plan['drops']}|{r['old_line']for r in plan['replacements']}|{i for r in plan['folds']for i in(r['old_line'],r['copy_line'])};new_indices={i for r in plan.get('loans',[])for i in(r['push'],r['pop'])}|{r['new_line']for r in plan['replacements']+plan['folds']}
 for phase in(0,1):
  points=old_indices if phase==0 else new_indices;aliases=records(texts[phase]);high_points={i:m[4]for i,line in enumerate(texts[phase].splitlines())if(m:=PARAM.fullmatch(line))and m[4]in aliases and aliases[m[4]]['read_mask']==1 and m[5]=='1'};lines=[]
  for i,line in enumerate(texts[phase].splitlines()):
   if i in points:lines.append(f'zeropage_r196_edit_{i}:')
   if i in high_points:lines.append(f'zeropage_r196_snapshot_{i}:')
   lines.append(line)
  asm=out/(name+'-'+str(phase)+'.asm');asm.write_text('\n'.join(lines)+'\n');prg=asm.with_suffix('.prg');q=subprocess.run([os.environ.get('ZEROPAGE_64TASS')or str(Path('../zeropage-tooling/bin/64tass').resolve()),'--m65xx','--cbm-prg','--vice-labels','-l',str(prg)+'.labels','-o',str(prg),str(asm)],capture_output=True,text=True);log=asm.with_suffix('.log');log.write_text(q.stdout+q.stderr);q.check_returncode();assert prg.read_bytes()==images[phase].read_bytes();labs=symbols(prg);data=prg.read_bytes();origin=int.from_bytes(data[:2],'little');fields={}
  for i in points:
   pc=labs[f'zeropage_r196_edit_{i}'];opcode=data[pc-origin+2];op=texts[phase].splitlines()[i].strip().split()[0];assert opcode in OPCODES[op];width,cycles=OPCODES[op][opcode];fields[i]=dict(pc=pc,opcode=opcode,width=width,cycles=cycles)
  decoded.append(fields);snapshots.append({labs[f'zeropage_r196_snapshot_{i}']:dict(formal=label,actual=aliases[label]['actual'])for i,label in high_points.items()});labels.append(labs);sources.append(texts[phase]);files.extend((asm,prg,Path(str(prg)+'.labels'),log))
 byte_gain=sum(decoded[0][r['old_line']]['width']for r in plan['drops'])+sum(decoded[0][r['old_line']]['width']+decoded[0][r['copy_line']]['width']-decoded[1][r['new_line']]['width']for r in plan['folds'])
 assert images[0].stat().st_size-images[1].stat().st_size==byte_gain
 return dict(plan=plan,decoded=decoded,labels=labels,snapshots=snapshots,files=files,code_bytes_removed=byte_gain)

def trace(image,info,phase,metric,case=None,host=False):
 im=Image(LIB,image);m=im.machine;im.reset(m);im.set_p(m,0x20);im.set_sp(m,0xf9);im.write(m,1,0x37);im.set_pc(m,im.labels['zeropage_entry'if host else'benchmark'])
 if not host:
  im.write(m,0x1fa,255);im.write(m,0x1fb,0xcd)
  for a,v in((0xf7,0),(0xf8,0xc8),(0xf9,0),(0xfa,0xc8)):im.write(m,a,v)
  for a,v in enumerate(case.inputs):im.write(m,0xc100+a,v)
 sites={r['pc']:line for line,r in info['decoded'][phase].items()};hits=collections.Counter({line:0 for line in info['decoded'][phase]});ops=collections.Counter();totals=collections.Counter();high=[];intercepted=0;hit_counts=collections.Counter();hooks={value:key for key,value in im.labels.items()if key.startswith('zeropage_test6502_')};budget=max(1000000,metric.get('instructions',0)*2+1000)
 try:
  for _ in range(budget):
   r=im.regs(m);pc=r.pc
   if pc==(im.labels['zeropage_test_exit']if host else 0xce00):break
   opcode=im.read(m,pc);assert opcode!=0
   if host and opcode==0x20:
    target=im.read(m,pc+1)|(im.read(m,pc+2)<<8)
    if target in hooks:
     name=hooks[target];intercepted+=1
     if name=='zeropage_test6502_pass':im.set_pc(m,pc+3);break
     if match:=re.fullmatch(r'zeropage_test6502_expect_equal_(u8|i8|bool|u16)_[0-9a-fA-F]+_([0-9a-fA-F]+)',name):assert (r.a|(r.x<<8)if match[1]=='u16'else r.a)==int(match[2],16),name
     elif match:=re.fullmatch(r'zeropage_test6502_hit_([0-9a-fA-F]+)',name):hit_counts[int(match[1],16)]+=1
     elif match:=re.fullmatch(r'zeropage_test6502_expect_hit_count_([0-9a-fA-F]+)_([0-9a-fA-F]+)',name):assert hit_counts[int(match[1],16)]==int(match[2],16),name
     elif match:=re.fullmatch(r'zeropage_test6502_expect_mem_u16_([0-9a-fA-F]+)_([0-9a-fA-F]+)_([0-9a-fA-F]+)',name):address=int(match[2],16);assert im.read(m,address)|(im.read(m,(address+1)&65535)<<8)==int(match[3],16),name
     elif match:=re.fullmatch(r'zeropage_test6502_expect_string_([0-9a-fA-F]+)_([0-9a-fA-F]+)_([0-9a-fA-F]*)',name):
      length=int(match[2],16);expected=bytes.fromhex(match[3]);assert len(expected)==length and r.a==length;slots=re.findall(r'(?m)^zeropage_string_ptr = \$([0-9a-fA-F]+)\s*$',Path(str(image)+'.asm').read_text());assert len(slots)==1;slot=int(slots[0],16);pointer=im.read(m,slot)|(im.read(m,(slot+1)&65535)<<8);assert bytes(im.read(m,(pointer+i)&65535)for i in range(length))==expected,name
     else:raise AssertionError(('unsupported/failure hook',name))
     im.set_pc(m,pc+3);continue
   if pc in sites:hits[sites[pc]]+=1
   if pc in info['snapshots'][phase]:
    s=info['snapshots'][phase][pc];high.append(dict(formal=s['formal'],caller_high=im.read(m,info['labels'][phase][s['actual']]+1),formal_high=r.x))
   ops[opcode]+=1;im.step(m);after=im.regs(m);cycles=after.cycles-r.cycles
   if opcode in BRANCH:
    mask,want=BRANCH[opcode];taken=bool(r.p&mask)==want;extra=cycles-2-int(taken);assert extra in(0,1);totals['branch_base']+=2+int(taken);totals['branch_page']+=extra
   elif opcode in INDEXED:extra=cycles-4;assert extra in(0,1);totals['indexed_base']+=4;totals['indexed_page']+=extra
   elif opcode in INDIRECT:extra=cycles-5;assert extra in(0,1);totals['indexed_base']+=5;totals['indexed_page']+=extra
   else:totals['other']+=cycles
  else:raise AssertionError('independent trace budget')
  r=im.regs(m);assert r.cycles==metric['cycles']and sum(totals.values())==r.cycles,(image,r.cycles,metric['cycles'])
  if host:assert r.instructions==metric['instructions']and intercepted==metric['intercepted_calls']
  else:assert r.sp==0xfb and im.read(m,0xc110)|(im.read(m,0xc111)<<8)==int.from_bytes(case.outputs,'little')
  return dict(cycles=r.cycles,instructions=r.instructions,opcodes=dict(ops),categories=dict(totals),site_hits=dict(hits),full_high_snapshots=high,interceptions=intercepted)
 finally:im.close()

def account(info,observed):
 p=info['plan'];decoded=info['decoded'];counts=[r['site_hits']for r in observed];expected=collections.Counter();nominal=0
 for r in p['drops']:
  i=r['old_line'];hit=counts[0][i];d=decoded[0][i];expected[d['opcode']]-=hit;nominal+=hit*d['cycles']
 for r in p['replacements']:
  old,new=r['old_line'],r['new_line'];assert counts[0][old]==counts[1][new];hits=counts[0][old];expected[decoded[0][old]['opcode']]-=hits;expected[decoded[1][new]['opcode']]+=hits
 for r in p['folds']:
  old,copy,new=r['old_line'],r['copy_line'],r['new_line'];assert counts[0][old]==counts[0][copy]==counts[1][new];hits=counts[0][old];expected[decoded[0][old]['opcode']]-=hits;expected[decoded[0][copy]['opcode']]-=hits;expected[decoded[1][new]['opcode']]+=hits;nominal+=hits*(decoded[0][old]['cycles']+decoded[0][copy]['cycles']-decoded[1][new]['cycles'])
 for r in p.get('loans',[]):
  push,pop=r['push'],r['pop'];assert counts[0][push]==counts[0][pop]==counts[1][push]==counts[1][pop];hits=counts[0][push]
  for i in(push,pop):expected[decoded[0][i]['opcode']]-=hits;expected[decoded[1][i]['opcode']]+=hits;nominal+=hits*(decoded[0][i]['cycles']-decoded[1][i]['cycles'])
 actual={key:observed[1]['opcodes'].get(key,0)-observed[0]['opcodes'].get(key,0)for key in set(observed[0]['opcodes'])|set(observed[1]['opcodes'])|set(expected)};assert all(v==expected[k]for k,v in actual.items()),('unexplained opcode count',actual,dict(expected))
 categories={key:observed[1]['categories'].get(key,0)-observed[0]['categories'].get(key,0)for key in set(observed[0]['categories'])|set(observed[1]['categories'])};assert categories.get('other',0)==-nominal and categories.get('branch_base',0)==categories.get('indexed_base',0)==0
 assert observed[1]['cycles']-observed[0]['cycles']==-nominal+categories.get('branch_page',0)+categories.get('indexed_page',0)
 assert observed[0]['full_high_snapshots']==observed[1]['full_high_snapshots']
 return dict(instruction_cycles_removed=nominal,cycle_deltas=categories,opcode_deltas=actual,all_retained_opcodes_and_hardware_counts_accounted=True)
