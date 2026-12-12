import json,re,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts')
from optimization_report import digest
from frame_metadata import record_layout

w=Path('build/opt-after/round158');n=w/'native-strict'
def labels(p):
    result={m[2]:int(m[1],16)for line in Path(str(p)+'.labels').read_text().splitlines()if(m:=re.fullmatch(r'al ([0-9a-fA-F]+) \.(.+)',line))}
    for symbol in('zeropage_stack_sp','zeropage_stack_fp'):
        m=re.search(r'(?m)^'+symbol+r' = \$([0-9a-fA-F]+)$',Path(str(p)+'.asm').read_text())
        result[symbol]=int(m[1],16)if m else 0
    return result

def pair(name,source,images):
    assert digest('src/codegen/tass64/frame_layout.zig')==digest(w/'frame_layout-before.zig')
    layout_path=n/(name+'-layouts.json');metadata=record_layout(source,layout_path)
    lab=[labels(p)for p in images]
    files=[Path(source),Path(__file__),n/'frame_metadata.py',layout_path,layout_path.with_suffix('.generator.zig'),layout_path.with_suffix('.generator.log'),Path('src/codegen/tass64/frame_layout.zig'),Path('src/codegen/tass64/placement_domains.zig')]
    maps=[]
    for p in images:
        maps.append(json.loads(Path(str(p)+'.zpmap.json').read_text()))
        files.extend(Path(str(p)+s)for s in('','.asm','.labels','.zpmap.json'))
    def sections(m):return[x for x in m['sections']if x['kind']in('static_frame','scratch','data','bss','return_slot')and x['start']is not None and x['size']]
    spans=[]
    for a,b in zip(sections(maps[0]),sections(maps[1]),strict=True):
        assert[a[k]for k in('kind','owner','size','labels')]==[b[k]for k in('kind','owner','size','labels')]
        spans.append((a['start'],b['start'],a['size']))
    selected={}
    for m in re.finditer(r'(?m)^; zeropage_stack_literal owner=(\w+) offset=(\d+) size=(\d+) op=(?:add|sub) literal=\d+ mode=(?:absolute|relative)$',Path(str(images[1])+'.asm').read_text()):
        owner,offset,width=m[1],int(m[2]),int(m[3]);old=selected.setdefault(owner,(offset,width));assert old[0]==offset
        selected[owner]=(offset,max(old[1],width))
    if selected:assert metadata['private_frames_and_image']and metadata['physical_stack_unobserved']
    frames=[]
    for f in metadata['frames']:
        if f['name']not in lab[0]or f['name']not in lab[1]:assert f['name']not in lab[0]and f['name']not in lab[1];continue
        offset,width=selected.get(f['name'],(0,0))
        if width:
            slot=next(s for s in f['slots']if s['name']=='zeropage_math_tmp')
            assert slot['kind']=='compiler_scratch'and slot['offset']==offset and 0<width<=slot['size']and offset+width<=f['size']
        frames.append((f['name'],lab[0][f['name']],lab[1][f['name']],f['size'],offset,width))
    assert selected.keys()<={f[0]for f in frames}
    for l in lab:
        assert l['zeropage_stack_sp']==metadata['zp_sp']and l['zeropage_stack_fp']==metadata['zp_fp']
    return dict(labels=lab,spans=spans,frames=frames,metadata=metadata,files=files,selected=selected)

def check(name,images,bundle,entries,parameters,mode,literal=0,prefix=0):
    lab=bundle['labels'];m=bundle['metadata'];spans=bundle['spans'];frames=bundle['frames'];plan=n/(name+'.txt')
    header=[*entries,*parameters,mode,literal,lab[0]['zeropage_stack_sp'],lab[0]['zeropage_stack_fp'],lab[1]['zeropage_stack_sp'],lab[1]['zeropage_stack_fp'],m['stack_base'],m['stack_capacity'],prefix,len(spans),len(frames)]
    plan.write_text(' '.join(map(str,header))+'\n'+''.join(' '.join(map(str,s))+'\n'for s in spans)+''.join(' '.join(map(str,f))+'\n'for f in frames))
    r=subprocess.run([str(n/'compare'),*map(str,images),str(plan)],capture_output=True,text=True);log=n/(name+'.log');log.write_text(r.stdout+r.stderr)
    assert r.returncode==0,(name,r.returncode,r.stderr)
    proof=json.loads(r.stdout);assert proof['cases']==(65536 if parameters[0]else 69632)and proof['binary_oracles']==proof['cases']
    assert proof['peak'][1]<=proof['peak'][0]
    return proof,[plan,log]
