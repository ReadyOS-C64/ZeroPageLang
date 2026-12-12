"""Full-app fallbacks and clearly labeled private-frame seed/fault stress."""
import json,os,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
w=Path('build/opt-after/round245');out=w/'adverse';out.mkdir(exist_ok=True);source=Path('sampleapps/tictactoe/tictactoe.zp64');raw=source.read_text();rows=[]
variants=[('public','fn drawCell(', 'export fn drawCell('),('hardware-observer','    lda @color','    lda $0100'),('code-observer','export fn main() void {','export fn main() void {\n const observe:*volatile u8=@ptrFromInt(0x081c);_=observe.*;'),('opaque-asm','    lda @color','    nop'),('zero-page-observer','export fn main() void {','export fn main() void {\n const observe:*volatile u8=@ptrFromInt(0x00fb);_=observe.*;')]
for name,old,new in variants:
 assert old in raw;folder=out/name;folder.mkdir(exist_ok=True);src=folder/'control.zp64';src.write_text(raw.replace(old,new));images=[]
 for phase in('before','after'):
  image=folder/(phase+'.prg');q=subprocess.run([str(w/('zp64c-'+phase)),'compile',str(src),'-o',str(image)],capture_output=True,text=True,env=dict(os.environ,ZEROPAGE_64TASS=str(Path('../zeropage-tooling/bin/64tass').resolve())));Path(str(image)+'.log').write_text(q.stdout+q.stderr);q.check_returncode();images.append(image)
 assert images[0].read_bytes()==images[1].read_bytes();rows.append(dict(name=name,source=str(src),before=str(images[0]),after=str(images[1]),exact=True));print(name,'full-app exact fallback',flush=True)
bindings=json.load(open(w/'binding-proof.json'))['rows'];stress=[];seeded={}
for row in bindings:
 name=row['name'];addr=row['capture_high_addresses'][0];images=[w/'applications'/f'tictactoe_{name}-{phase}.prg'for phase in('before','after')]
 for seed in(1,255):
  paths=[]
  for phase,image in zip(('before','after'),images):
   data=bytearray(image.read_bytes());origin=int.from_bytes(data[:2],'little');at=addr-origin+2;assert data[at]==0;data[at]=seed;path=out/f'{name}-seed{seed}-{phase}.prg';path.write_bytes(data);paths.append(path)
  details=out/f'{name}-seed{seed}.jsonl';q=subprocess.run([str(w/'native'),*[str(p)for p in paths],str(w/f'native-{name}.plan'),'renderer',str(details)],capture_output=True,text=True);log=out/f'{name}-seed{seed}.log';log.write_text(q.stdout+q.stderr);q.check_returncode();report=json.loads(q.stdout);assert report['status']=='green'and report['pairs']==4608 and report['regressions']==0 and report['private_formal_value_changes']==[4608,4608]
  stress.append(dict(name=name,seed=seed,address=addr,before=str(paths[0]),after=str(paths[1]),pairs=report['pairs'],log=str(log)));seeded[name,seed]=paths;print(name,'seed',seed,'4608full-source stress pairs green',flush=True)
row=bindings[0];image=w/'applications/tictactoe_original-after.prg';data=image.read_bytes();origin=int.from_bytes(data[:2],'little');addr=row['capture_high_addresses'][0];selection=row['selected'][0];from call_calibration_measure import labels
lab=labels(Path(str(image)+'.labels'));counter_hi=lab[selection['counter']]+1
pattern=bytes([0x8d,counter_hi&255,counter_hi>>8,0x8d,addr&255,addr>>8]);publication=data.index(pattern)+3;helper=next(f['first']for f in row['full_ABI']if f['name']=='pixelOffset')-origin+2
faults=[('missing-high-publication',publication,bytes([0xea]*3)),('wrong-register-publication',publication,bytes([0x8e])),('callee-clobbers-capture-high',helper,bytes([0x8d,addr&255,addr>>8]))];rejects=[]
for name,index,value in faults:
 before,after=seeded['original',255];changed=bytearray(after.read_bytes());changed[index:index+len(value)]=value;bad=out/(name+'.prg');bad.write_bytes(changed);q=subprocess.run([str(w/'native'),str(before),str(bad),str(w/'native-original.plan'),'renderer',str(out/(name+'.jsonl'))],capture_output=True,text=True);log=out/(name+'.log');log.write_text(q.stdout+q.stderr);assert q.returncode==5,(name,q.returncode,q.stderr);rejects.append(dict(name=name,image=str(bad),before=str(before),seed=255,byte_address=index-2+origin,return_code=q.returncode));print(name,'native fault rejected',flush=True)
files=[Path(__file__),source,w/'binding-proof.json',w/'native',w/'native.cpp',*[w/f'native-{n}.plan'for n in('original','idiomatic')],*[Path(str(w/'applications'/f'tictactoe_{n}-{p}.prg'))for n in('original','idiomatic')for p in('before','after')],*[p for p in out.rglob('*')if p.is_file()]]
(w/'adverse-proof.json').write_text(json.dumps(dict(status='green',source_controls=rows,seeded_private_frame_stress=stress,seeded_stress_pairs=18432,native_faults=rejects,method='Five complete original source public/observer/opaque/code/ZP variants retain exact old/current fallback images. Four additional paired PRG copies alter exactly one non-code private capture-high initialization byte to1or255 in BOTH phases. Explicit robustness stress, NOT original CLI benchmark images or target timing claims: each original positive loop must still initialize the full capture word; full CPU/formals/other ordered writes/finalRAM/ownreturns/oracles and selected exact value changes pass18432pairs. Default normal PRG initializes that byte0, so these nonzero seeds make missing/wrong publication faults observable. Three actual code faults then fail despite the separate high-byte journal. No CPU or source value substitution at boundaries; normal performance images remain unmodified.',sha256={str(p):sha(p)for p in files}),indent=2)+'\n')
