"""Whole-app fallbacks and actual packet/oracle fault sensitivity."""
import json,os,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
w=Path('build/opt-after/round236');out=w/'adverse';out.mkdir(exist_ok=True);source=Path('sampleapps/tictactoe/tictactoe.zp64');raw=source.read_text();rows=[]
variants=[('public','fn drawCell(', 'export fn drawCell('),('hardware-observer','    lda @color','    lda $0100'),('code-observer','export fn main() void {','export fn main() void {\n const observe:*volatile u8=@ptrFromInt(0x081c);_=observe.*;'),('opaque-asm','    lda @color','    nop'),('later-real-call','    }\n}\n\nfn drawBoard','    }\n    setBorderAsm(0);\n}\n\nfn drawBoard')]
variants.append(('zero-page-observer','export fn main() void {','export fn main() void {\n const observe:*volatile u8=@ptrFromInt(0x00fb);_=observe.*;'))
for name,old,new in variants:
 assert old in raw,(name,old);folder=out/name;folder.mkdir(exist_ok=True);src=folder/'control.zp64';src.write_text(raw.replace(old,new));images=[]
 for phase in('before','after'):
  image=folder/(phase+'.prg');q=subprocess.run([str(w/('zp64c-'+phase)),'compile',str(src),'-o',str(image)],capture_output=True,text=True,env=dict(os.environ,ZEROPAGE_64TASS=str(Path('../zeropage-tooling/bin/64tass').resolve())));Path(str(image)+'.log').write_text(q.stdout+q.stderr);q.check_returncode();images.append(image)
 assert images[0].read_bytes()==images[1].read_bytes(),name;assert '; fixed-extent regional pointer forwarding owner=drawCell 'not in Path(str(images[1])+'.asm').read_text();rows.append(dict(name=name,source=str(src),before=str(images[0]),after=str(images[1]),prg_bytes=images[1].stat().st_size,exact=True));print(name,'exact old/current full-app fallback',flush=True)
proof=json.load(open(w/'binding-proof.json'));image=w/'applications/tictactoe_original-after.prg';before=w/'applications/tictactoe_original-before.prg';data=image.read_bytes();packet=proof['packet_sites'][1][0];origin=int.from_bytes(data[:2],'little');first=packet['first']-origin+2;
# Exact new recipe: LDX3/LDA3/STA3/STX3/CLC1/ADC3/STA2/TXA1/ADC3/STA2.
# Corrupt op/operand bytes at actual native recipe offsets, never source inputs.
faults=[('low-addend',first+14,data[first+14]^1),('wrong-transfer',first+18,0x98),('high-addend',first+20,data[first+20]^1)]
rejects=[]
for name,index,value in faults:
 changed=bytearray(data);changed[index]=value;bad=out/(name+'.prg');bad.write_bytes(changed);q=subprocess.run([str(w/'native'),str(before),str(bad),str(w/'native.plan'),'packets',str(out/(name+'.jsonl'))],capture_output=True,text=True);log=out/(name+'.log');log.write_text(q.stdout+q.stderr);assert q.returncode==5,(name,q.returncode,q.stderr);rejects.append(dict(name=name,image=str(bad),byte_address=index-2+origin,return_code=q.returncode));print(name,'native fault rejected',flush=True)
files=[Path(__file__),source,image,before,w/'binding-proof.json',w/'native',w/'native.cpp',w/'native.plan',*[p for p in out.rglob('*')if p.is_file()]]
(w/'adverse-proof.json').write_text(json.dumps(dict(status='green',source_controls=rows,native_faults=rejects,method='Six complete original app source variants retain exact old/current normalPRGs for public,HW/code/opaque observers and realJSRafteredit. No altered source is used for benchmark claims. Three deliberately corrupt actual native recipe images must fail rawCPU/PV/pendingHW/write-cut/binaryoracle comparison. Seven unit native controls separately cover interior entries/addresses,P alias,wrongADCorhighwrite,latercall and an incomplete source index word, which permits only original captured-register forwarding20B rather than direct-base52B. Original by-value Board9 source is unchanged; its selected native data proof is disabled by these observer/control variants. Two following-indexed unit tests additionally reject immediate/negative/unknown/before-code/IO/HW/illegal-mode origins.',sha256={str(p):sha(p)for p in files}),indent=2)+'\n')
