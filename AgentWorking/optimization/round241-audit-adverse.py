"""Whole-app fallbacks and actual packet/oracle fault sensitivity."""
import json,os,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
w=Path('build/opt-after/round241');out=w/'adverse';out.mkdir(exist_ok=True);source=Path('sampleapps/tictactoe/tictactoe.zp64');raw=source.read_text();rows=[]
variants=[('public','fn drawCell(', 'export fn drawCell('),('hardware-observer','    lda @color','    lda $0100'),('code-observer','export fn main() void {','export fn main() void {\n const observe:*volatile u8=@ptrFromInt(0x081c);_=observe.*;'),('opaque-asm','    lda @color','    nop')]
variants.append(('zero-page-observer','export fn main() void {','export fn main() void {\n const observe:*volatile u8=@ptrFromInt(0x00fb);_=observe.*;'))
for name,old,new in variants:
 assert old in raw,(name,old);folder=out/name;folder.mkdir(exist_ok=True);src=folder/'control.zp64';src.write_text(raw.replace(old,new));images=[]
 for phase in('before','after'):
  image=folder/(phase+'.prg');q=subprocess.run([str(w/('zp64c-'+phase)),'compile',str(src),'-o',str(image)],capture_output=True,text=True,env=dict(os.environ,ZEROPAGE_64TASS=str(Path('../zeropage-tooling/bin/64tass').resolve())));Path(str(image)+'.log').write_text(q.stdout+q.stderr);q.check_returncode();images.append(image)
 assert images[0].read_bytes()==images[1].read_bytes(),name;assert '; fixed-extent regional pointer forwarding owner=drawCell 'not in Path(str(images[1])+'.asm').read_text();rows.append(dict(name=name,source=str(src),before=str(images[0]),after=str(images[1]),prg_bytes=images[1].stat().st_size,exact=True));print(name,'exact old/current full-app fallback',flush=True)
proof=json.load(open(w/'binding-proof.json'))['rows'][0];image=w/'applications/tictactoe_original-after.prg';before=w/'applications/tictactoe_original-before.prg';data=image.read_bytes();origin=int.from_bytes(data[:2],'little');functions={f['name']:f['first']for f in proof['full_ABI']}
from call_calibration_measure import labels
lab=labels(Path(str(image)+'.labels'));glyph=functions['glyphFilled']-origin+2
# Corrupt an actual retained carry publication, output boolean, and threaded
# branch destination. Every edit keeps byte lengths and uses its own output.
sec=data.index(bytes([0x38]),glyph,functions['glyphColor']-origin+2)
boolean=data.index(bytes([0xa9,1]),glyph,functions['glyphColor']-origin+2)
branch=data.index(bytes([0xf0]),glyph,functions['glyphColor']-origin+2)
faults=[('lost-boolean-carry',sec,bytes([0x18])),('wrong-boolean-result',boolean+1,bytes([2])),('inverted-threaded-predicate',branch,bytes([0xd0]))]
rejects=[]
for name,index,value in faults:
 changed=bytearray(data);changed[index:index+len(value)]=value;bad=out/(name+'.prg');bad.write_bytes(changed);q=subprocess.run([str(w/'native'),str(before),str(bad),str(w/'native-original.plan'),'renderer',str(out/(name+'.jsonl'))],capture_output=True,text=True);log=out/(name+'.log');log.write_text(q.stdout+q.stderr);assert q.returncode==5,(name,q.returncode,q.stderr);rejects.append(dict(name=name,image=str(bad),byte_address=index-2+origin,return_code=q.returncode));print(name,'native fault rejected',flush=True)
files=[Path(__file__),source,image,before,w/'binding-proof.json',w/'native',w/'native.cpp',w/'native-original.plan',*[p for p in out.rglob('*')if p.is_file()]]
(w/'adverse-proof.json').write_text(json.dumps(dict(status='green',source_controls=rows,native_faults=rejects,method='Five complete original app observer/public/opaque/code/ZP source variants retain exact old/current fallback PRGs. Source/native call-effect unit adversaries cover actual X writes, alias writes, recursion, unknown ROM/indirect/HW effects and valid transitive native calls; shared table/control mutations still decline. Three actual final native faults corrupt retained carry publication, the output boolean or a retargeted branch destination; full native raw CPU/formal/write/ownreturn/oracle comparison must reject all. No altered source used for benchmark claims.',sha256={str(p):sha(p)for p in files}),indent=2)+'\n')
