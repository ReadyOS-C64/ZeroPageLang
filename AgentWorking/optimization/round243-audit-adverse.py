"""Whole-app fallbacks and actual packet/oracle fault sensitivity."""
import json,os,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
w=Path('build/opt-after/round243');out=w/'adverse';out.mkdir(exist_ok=True);source=Path('sampleapps/tictactoe/tictactoe.zp64');raw=source.read_text();rows=[]
variants=[('public','fn drawCell(', 'export fn drawCell('),('hardware-observer','    lda @color','    lda $0100'),('code-observer','export fn main() void {','export fn main() void {\n const observe:*volatile u8=@ptrFromInt(0x081c);_=observe.*;'),('opaque-asm','    lda @color','    nop')]
variants.append(('zero-page-observer','export fn main() void {','export fn main() void {\n const observe:*volatile u8=@ptrFromInt(0x00fb);_=observe.*;'))
for name,old,new in variants:
 assert old in raw,(name,old);folder=out/name;folder.mkdir(exist_ok=True);src=folder/'control.zp64';src.write_text(raw.replace(old,new));images=[]
 for phase in('before','after'):
  image=folder/(phase+'.prg');q=subprocess.run([str(w/('zp64c-'+phase)),'compile',str(src),'-o',str(image)],capture_output=True,text=True,env=dict(os.environ,ZEROPAGE_64TASS=str(Path('../zeropage-tooling/bin/64tass').resolve())));Path(str(image)+'.log').write_text(q.stdout+q.stderr);q.check_returncode();images.append(image)
 assert images[0].read_bytes()==images[1].read_bytes(),name;assert '; fixed-extent regional pointer forwarding owner=drawCell 'not in Path(str(images[1])+'.asm').read_text();rows.append(dict(name=name,source=str(src),before=str(images[0]),after=str(images[1]),prg_bytes=images[1].stat().st_size,exact=True));print(name,'exact old/current full-app fallback',flush=True)
proof=json.load(open(w/'binding-proof.json'))['rows'][0];image=w/'applications/tictactoe_original-after.prg';before=w/'applications/tictactoe_original-before.prg';data=image.read_bytes();origin=int.from_bytes(data[:2],'little');functions={f['name']:f['first']for f in proof['full_ABI']}
from call_calibration_measure import labels
lab=labels(Path(str(image)+'.labels'));caller=functions['drawCell']-origin+2;source_at=lab['drawCell_cell'];source1=lab['drawCell_selected'];target=lab['glyphFilled_cell'];target1=lab['glyphFilled_selected']
pattern=bytes([0xad,source_at&255,source_at>>8,0x8d,target&255,target>>8,0xad,source1&255,source1>>8,0x8d,target1&255,target1>>8]);hoist=data.index(pattern,caller)
helper=functions['glyphFilled']-origin+2
faults=[('wrong-cell-publication',hoist+1,source1.to_bytes(2,'little')),('missing-first-cell-publication',hoist+3,bytes([0xea]*3)),('callee-clobbers-private-formal',helper,bytes([0x8d,target&255,target>>8]))]
rejects=[]
for name,index,value in faults:
 changed=bytearray(data);changed[index:index+len(value)]=value;bad=out/(name+'.prg');bad.write_bytes(changed);q=subprocess.run([str(w/'native'),str(before),str(bad),str(w/'native-original.plan'),'renderer',str(out/(name+'.jsonl'))],capture_output=True,text=True);log=out/(name+'.log');log.write_text(q.stdout+q.stderr);assert q.returncode==5,(name,q.returncode,q.stderr);rejects.append(dict(name=name,image=str(bad),byte_address=index-2+origin,return_code=q.returncode));print(name,'native fault rejected',flush=True)
files=[Path(__file__),source,image,before,w/'binding-proof.json',w/'native',w/'native.cpp',w/'native-original.plan',*[p for p in out.rglob('*')if p.is_file()]]
(w/'adverse-proof.json').write_text(json.dumps(dict(status='green',source_controls=rows,native_faults=rejects,method='Five complete original app observer/public/opaque/code/ZP source variants retain exact old/current fallback PRGs. Source/native call-effect unit adversaries cover actual X writes, alias writes, recursion, unknown ROM/indirect/HW effects and valid transitive native calls; shared table/control mutations still decline. Three actual final native faults corrupt the invariant cell copy, omit the first cell publication or make the callee clobber the separately journaled private byte formal. Full typed entry/return and value-change journal checks must reject even though those exact2new byte-formal addresses use the separate journal; full native raw CPU/formal/write/ownreturn/oracle comparison must reject all. No altered source used for benchmark claims.',sha256={str(p):sha(p)for p in files}),indent=2)+'\n')
