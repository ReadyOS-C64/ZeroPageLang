"""Exact source fallbacks and independently observable native fault controls."""
import json,os,re,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from call_calibration_measure import labels
w=Path('build/opt-after/round250');out=w/'adverse';out.mkdir(exist_ok=True);source=Path('sampleapps/tictactoe/tictactoe.zp64');raw=source.read_text();rows=[]
variants=[('public','fn drawCell(', 'export fn drawCell('),('hardware-observer','    lda @color','    lda $0100'),('code-observer','export fn main() void {','export fn main() void {\n const observe:*volatile u8=@ptrFromInt(0x081c);_=observe.*;'),('opaque-asm','    lda @color','    nop'),('zero-page-observer','export fn main() void {','export fn main() void {\n const observe:*volatile u8=@ptrFromInt(0x00fb);_=observe.*;')]
for name,old,new in variants:
 assert old in raw;folder=out/name;folder.mkdir(exist_ok=True);src=folder/'control.zp64';src.write_text(raw.replace(old,new));images=[]
 for phase in('before','after'):
  image=folder/(phase+'.prg');q=subprocess.run([str(w/('zp64c-'+phase)),'compile',str(src),'-o',str(image)],capture_output=True,text=True,env=dict(os.environ,ZEROPAGE_64TASS=str(Path('../zeropage-tooling/bin/64tass').resolve())));Path(str(image)+'.log').write_text(q.stdout+q.stderr);q.check_returncode();images.append(image)
 assert images[0].read_bytes()==images[1].read_bytes();rows.append(dict(name=name,source=str(src),before=str(images[0]),after=str(images[1]),exact=True));print(name,'full-app exact fallback',flush=True)
binding=json.load(open(w/'binding-proof.json'))['rows'][0];normal=[w/'applications'/f'tictactoe_original-{p}.prg'for p in('before','after')];data=normal[1].read_bytes();origin=int.from_bytes(data[:2],'little');rejects=[]
for name,site,recipe in [('wrong-literal',next(s for s in binding['sites']if s['owner']=='glyphFilled'and s['replacement_hex']=='a90160'),bytes.fromhex('a90060')),('wrong-return-carry',next(s for s in binding['sites']if s['owner']=='glyphFilled'and s['replacement_hex']=='60eaea'and data[s['pc']-origin+1]==0x38),bytes.fromhex('1860ea'))]:
 changed=bytearray(data);at=site['pc']-origin+2;changed[at:at+3]=recipe;bad=out/(name+'.prg');bad.write_bytes(changed);q=subprocess.run([str(w/'native'),str(normal[0]),str(bad),str(w/'native-original.plan'),'renderer',str(out/(name+'.jsonl'))],capture_output=True,text=True);(out/(name+'.log')).write_text(q.stdout+q.stderr);assert q.returncode==5,(name,q.returncode,q.stderr)
 if name=='wrong-return-carry':assert 'CPU=1 ABI=0 calls=1 writes=1 HWroles=1 privateReads=1 finalData=1'in q.stderr,q.stderr
 rejects.append(dict(name=name,image=str(bad),site=site,return_code=q.returncode,raw_source_return_flags_observed=name=='wrong-return-carry'));print(name,'native fault rejected',flush=True)
files=[Path(__file__),source,w/'binding-proof.json',w/'native',w/'native-original.plan',*normal,*[p for p in out.rglob('*')if p.is_file()]]
(w/'adverse-proof.json').write_text(json.dumps(dict(status='green',source_controls=rows,native_faults=rejects,method='Five complete original source public/HW/code/opaque/ZP variants decline byte-exact. Two explicit native-only altered-image controls reject wrong copied literal or raw C at a real source RTS. Carry fault leaves final CPU/all calls/all writes/actual HW/final RAM equal while source-boundary raw flags differ. Empty selected RAM set, actual typed formals never projected. Altered images never timing evidence. Unit tests separately reject reads/status modes/calls/cycles/oversized suffixes/source consumers.',sha256={str(p):sha(p)for p in files}),indent=2)+'\n')
