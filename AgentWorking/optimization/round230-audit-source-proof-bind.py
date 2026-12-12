import json,re,difflib,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from call_calibration_measure import labels
w=Path('build/opt-after/round230/source-proof');base=w.parent;source=json.load(open(w/'inventory-proof.json'));assert source['status']=='green';row=next(r for r in json.load(open(base/'benchmark-builds.json'))['rows']if r['workload']=='affine_sum'and r['abi']=='static');images=[];retained=[];files=[Path(__file__),w/'inventory-proof.json',base/'benchmark-builds.json']
for phase in('before','after'):
 p=Path(row['phases'][phase]['artifact']);lab=labels(Path(str(p)+'.labels'));mapping=json.load(open(str(p)+'.zpmap.json'));text=Path(str(p)+'.asm').read_text();lines=text.splitlines(keepends=True);cuts=[];kernels=[]
 for name,factor,bias in [('sum3',3,7),('sum7',7,509),('sum256',256,65535)]:
  section=next(s for s in mapping['sections']if s['owner']=='function:'+name and s['kind']=='static_frame');addresses={}
  for variable,size in [('count',1),('seed',2),('index',2),('total',2)]:
   label=name+'_'+variable;addr=lab[label];assert section['start']<=addr and addr+size<=section['end'];assert re.search(r'(?m)^'+label+r':\n\s*\.'+('byte'if size==1 else'word')+r' 0$',text);addresses[variable]=addr
  if name=='sum256':
   start=text.index('; zeropage_section_begin owner=function:'+name+' kind=code');end=text.index('; zeropage_section_end',start);tops=re.findall(r'(?m)^(while_\d+)_top:$',text[start:end]);assert len(tops)==1;stem=tops[0];first=next(i for i,l in enumerate(lines)if l.strip()==stem+'_top:');last=next(i for i,l in enumerate(lines)if l.strip()==stem+'_done:');cuts.append((first,last,name))
  kernels.append(dict(function=name,factor=factor,bias=bias,entry=lab[name],addresses=addresses))
 at=0;kept=[]
 for first,last,name in sorted(cuts):kept+=lines[at:first];kept.append('; QA changed loop '+name+'\n');at=last
 kept+=lines[at:];body=''.join(line for line in kept if not line.startswith('; zeropage_value_cleanup ')and not line.strip().startswith('; zeropage_elided_static_local owner=sum256 binding=term ')and line.strip()!='; zeropage_elided_static_allocation');body=body.replace('sum256_term:\n    .word 0\n','');retained.append(body);(w/(phase+'-retained.asm')).write_text(body)
 allocations=[]
 for s in mapping['sections']:
  if s['kind']not in('static_frame','scratch','return_slot')or s['start']is None:continue
  names=sorted(s['labels'],key=lambda n:lab[n])
  for i,name in enumerate(names):
   lo=lab[name];hi=lab[names[i+1]]if i+1<len(names)else s['end']
   if hi>lo:allocations.append(dict(identity=s['owner']+':'+name,address=lo,size=hi-lo))
 allowed=[(s['start'],s['end'])for s in mapping['sections']if s['kind']in('static_frame','scratch','return_slot')and s['start']is not None and s['end']>s['start']];allowed +=[(0xfb,0xfd),(0xfd,0xff)];code=[(s['start'],s['end'])for s in mapping['sections']if s['kind']=='code'and s['start']is not None];assert len(code)==5
 images.append(dict(phase=phase,artifact=str(p),entry=lab['zeropage_entry'],kernels=kernels,allocations=allocations,allowed_writes=allowed,code_regions=code));files.extend([p,*[Path(str(p)+s)for s in('.asm','.labels','.zpmap.json')],w/(phase+'-retained.asm')])
difference=''.join(difflib.unified_diff(retained[0].splitlines(keepends=True),retained[1].splitlines(keepends=True)));(w/'retained.diff').write_text(difference);assert not difference,'Inspect retained.diff; no unaccounted outside instructions/data may change silently'
a,b=[{r['identity']:r for r in im['allocations']}for im in images];assert set(b)-set(a)=={'function:sum256:sum256_term'}and set(a)<=set(b)and all(a[k]['size']==b[k]['size']for k in a);assert b['function:sum256:sum256_term']['size']==2
plan=''
for im in images:
 plan+=str(im['entry'])+'\n'
 for k in im['kernels']:plan+=' '.join(map(str,[k['entry'],*[k['addresses'][n]for n in('count','seed','index','total')],k['factor'],k['bias']]))+'\n'
 for key in('allowed_writes','code_regions'):
  rows=im[key];plan+=str(len(rows))+'\n'+''.join(f'{x} {y}\n'for x,y in rows)
plan+=str(len(a))+'\n'+''.join(f"{a[k]['address']} {b[k]['address']} {a[k]['size']}\n"for k in sorted(a));(w/'native.plan').write_text(plan);files.extend([w/'native.plan',w/'retained.diff'])
(w/'binding-proof.json').write_text(json.dumps(dict(status='green',images=images,full_parameter_widths=[1,2],outside_third_loop_and_unused_word_declaration_exact=True,all_prior_retained_allocation_sizes_exact=True,new_unread_temporary_allocation_bytes=2,method='Original complete typed source and six unchanged real call prefixes, explicit ABI roots retained. Independent64tass labels/byte-word declarations bind count/seed/index/total and complete matching allocation identities. All other instructions/data/first two loops/other functions exactly equal outside the third changed loop and the new unused term word declaration; only aggregate cleanup statistics comment excluded from text comparison. Original full parameter types/source policies/source values remain. Original versus current own code/frame addresses differ normally and are separately bound.',sha256={str(p):sha(p)for p in files}),indent=2)+'\n');print('All original typed objects, roots, six prefixes and entire outside-third-loop emission green')
