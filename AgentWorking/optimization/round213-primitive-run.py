import json,re,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
sys.path.insert(0,'build/opt-after/round201/proof');from bind import assemble
w=Path('build/opt-after/round213');out=w/'primitive';rows=[];files=[Path(__file__),out/'compare.cpp',out/'compare',out/'generate.py',out/'generator.zig',out/'generator.log',out/'cases.json',Path('src/codegen/tass64/stack_register_packets.zig'),Path('src/codegen/tass64/stack_byte_bias.zig')]
for r in json.loads((out/'cases.json').read_text()):
 name=r['name'];a=[assemble(name+'-'+phase,(out/(name+'-'+phase+'.asm')).read_text(),folder=out/name)for phase in('before','after')];images=[p['files'][1]for p in a];push=[i for i,l in enumerate(a[0]['lines'])if l.strip()=='pha'];pop=[i for i,l in enumerate(a[0]['lines'])if l.strip()=='pla'];assert len(push)==len(pop)<=1;assert all(l.strip()not in('pha','pla')for l in a[1]['lines']);plan=' '.join(map(str,[a[0]['labels']['main'],a[1]['labels']['main'],a[0]['pc'](push[0])if push else 0,a[0]['pc'](pop[0])if pop else 0,int(bool(push))]))+'\n'
 for em in a:
  rules=[]
  for i,line in enumerate(em['lines']):
   m=re.fullmatch(r'\s*(lda|ldx|ldy|sta|stx|sty) (\$[0-9a-fA-F]+|zeropage_stack_sp|zeropage_stack_fp)\s*',line)
   if m:
    address=int(m[2][1:],16)if m[2].startswith('$')else {'zeropage_stack_sp':0xf7,'zeropage_stack_fp':0xf9}[m[2]];data=em['files'][1].read_bytes();offset=em['pc'](i)-int.from_bytes(data[:2],'little')+2;assert data[offset+1]==address&255;assert address<256 or data[offset+2]==address>>8;rules.append([em['pc'](i),address,int(m[1].startswith('ld')),int(m[1].startswith('st'))])
  plan+=str(len(rules))+'\n'+''.join(' '.join(map(str,row))+'\n'for row in rules)
 path=out/(name+'.txt');path.write_text(plan);q=subprocess.run([str(out/'compare'),*map(str,images),str(path)],capture_output=True,text=True);log=out/(name+'.run.log');log.write_text(q.stdout+q.stderr);print(name,q.returncode,q.stdout.strip(),q.stderr.strip(),flush=True);q.check_returncode();rows.append(dict(name=name,kind=r['kind'],observed=json.loads(q.stdout),images=list(map(str,images)),plan=str(path)));files.extend([path,log,*[p for em in a for p in em['files']]])
(out/'proof.json').write_text(json.dumps(dict(status='green',pairs=sum(r['observed']['pairs']for r in rows),rows=rows,method='Actual normal backend-selected packet pairs, freshly assembled independently. All256 low bytes/all256 incoming X/all16 C/D/I/V combinations plus every raw P and derived other register/four rotating SP contexts. Full raw AXYP/SP endpoint, ordered actual operand read/write journals, pointer/frame cells and live caller stack agree; no slower case accepted. The exact old removed PHA/PLA pair has actual saved value/SP checks and Peddle direct-PLA boundary checks. Only its freed slot and the documented root RTS IDLE_PULL from that exact free slot can differ; both live return bytes/all other hardware effects stay exact. Not a Cartesian proof of all input registers/SPs or the pending full-source/event certificate.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n')
