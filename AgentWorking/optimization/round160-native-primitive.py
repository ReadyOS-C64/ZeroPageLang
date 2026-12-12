import json,os,subprocess,sys
from pathlib import Path
if not __debug__:raise SystemExit('Verification requires assertions')
from support import w,n,labels
from frame_metadata import record_layout
sys.path.insert(0,'scripts')
from optimization_report import digest
constants=(0,1,255,256,0x7fff,0x8000,0x8103,0xffff);byte_constants=(0,1,17,127,128,255);rows=[];files=[Path(__file__),n/'primitive.cpp',n/'primitive',n/'frame_metadata.py',n/'support.py',w/'frame_layout-before.zig',Path('src/codegen/tass64/frame_layout.zig'),Path('src/codegen/tass64/placement_domains.zig'),w/'zp64c-before',w/'zp64c-after'];env=dict(os.environ,ZEROPAGE_64TASS=str(Path('../zeropage-tooling/bin/64tass').resolve()))
functions=[(f'w_{k:04x}',2,2,k)for k in constants]+[(f'b_{k:02x}',1,1,k)for k in byte_constants]+[(f'm_{k:04x}',1,2,k)for k in constants]
for profile,base,prefixes in (('known',0xc800,[0]),('relative',0xc8f9,[0,7,127,193])):
 parts=[f'memory {{ region frames:c64 at {base} size 256; stack in frames; image prg {{ address_limit=0xc000; }} }}']
 for name,param,width,k in functions:parts.append(f'fn {name}(value:{"u16"if param==2 else"u8"}) callconv(.stack) {"u16"if width==2 else"u8"} {{ return {k}-value; }}')
 if profile=='relative':
  for name,param,width,k in functions:parts.append(f'fn relay_{name}(value:{"u16"if param==2 else"u8"}) callconv(.stack) {"u16"if width==2 else"u8"} {{ return {name}(value); }}')
 parts.append('export fn main() void {'+''.join(f'_={name}(1);'+(f'_=relay_{name}(2);'if profile=='relative'else'')for name,*_ in functions)+'}')
 source=n/('primitive-'+profile+'.zp64');source.write_text('\n'.join(parts)+'\n');files.append(source);images=[];metadata=[];labs=[]
 for phase in ('before','after'):
  image=n/('primitive-'+profile+'-'+phase+'.prg');r=subprocess.run([str(w/('zp64c-'+phase)),'compile',str(source),'-o',str(image)],env=env,capture_output=True,text=True);assert r.returncode==0,r.stderr;images.append(image);labs.append(labels(image));files.extend(Path(str(image)+s)for s in ('','.asm','.labels','.zpmap.json'))
  path=n/('primitive-'+profile+'-'+phase+'-layouts.json');m=record_layout(source,path,phase);assert m['private_frames_and_image']and m['physical_stack_unobserved'];metadata.append(m);files.extend((path,path.with_suffix('.generator.zig'),path.with_suffix('.generator.log')))
 plan=n/('primitive-'+profile+'.txt');lines=[' '.join(map(str,[base,256,metadata[0]['zp_sp'],metadata[0]['zp_fp'],len(prefixes),len(functions)])),' '.join(map(str,prefixes))]
 for name,param,width,k in functions:
  a,b=[next(f for f in m['frames']if f['name']==name)for m in metadata];slot=next(s for s in a['slots']if s['name']=='zeropage_math_tmp');assert slot['kind']=='compiler_scratch'and slot['offset']==param and slot['size']==width
  assert a['size']==param+width and b['size']==param and len(b['slots'])==1 and b['slots'][0]['kind']=='param'
  marker=f'owner={name} offset={param} size={width} op=rsub literal={k} mode={"absolute"if profile=="known"else"relative"}';assert marker in Path(str(images[1])+'.asm').read_text(),marker
  lines.append(' '.join(map(str,[name,labs[0][name],labs[1][name],param,width,k,a['size'],b['size'],slot['offset'],slot['size']])))
 plan.write_text('\n'.join(lines)+'\n');r=subprocess.run([str(n/'primitive'),*map(str,images),str(plan)],capture_output=True,text=True);log=n/('primitive-'+profile+'.log');log.write_text(r.stdout+r.stderr);assert r.returncode==0,(profile,r.returncode,r.stderr)
 proof=json.loads(r.stdout);assert proof['cases']==552960*len(prefixes)and proof['independent_value_and_flags_oracles']==proof['cases'];rows.append(dict(profile=profile,observed=proof));files.extend((plan,log));print(profile,proof['cases'],'direct callee value/flag pairs',flush=True)
(n/'primitive-proof.json').write_text(json.dumps(dict(status='green',paired_calls=sum(r['observed']['cases']for r in rows),rows=rows,method='Actual emitted callee entries return directly through RTS, before any caller cleanup can overwrite arithmetic flags. Eight word constants exhaust every word argument; six byte constants and eight widening constants exhaust all byte arguments under eight seeded register/status contexts. One known FP profile and four ambiguous/page-crossing FP prefix contexts. Independent integer results and C/borrow, high-operation V and low-result N/Z oracles, full old/new A/X/Y/P/SP, preserved nonarithmetic flags and hardware peaks. Independent old/current frame planners bind exact parameter/scratch widths. Parameters and live caller bytes cannot change; new callees may write no arena bytes, old writes are restricted to the independently owned math slot. Only actually written old dead scratch bytes and inactive hardware-stack bytes may differ, alongside explicit logical preallocated SP differences; ordinary RAM outside images remains exact. Source D-clear ABI.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n')
