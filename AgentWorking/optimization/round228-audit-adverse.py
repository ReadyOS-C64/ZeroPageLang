import json,os,re,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from call_calibration_measure import labels
w=Path('build/opt-after/round228');out=w/'adverse';out.mkdir(exist_ok=True);original=Path('sampleapps/tictactoe/tictactoe_idiomatic.zp64').read_text();rows=[]
variants={
 'unknown_asm':original.replace('        lda @color\n        sta $d020','        lda @color\n        sta $d020\n        lda $d012',1),
 'image_observer':original.replace('    var game = Game{', '    const probe:*volatile u8=@ptrFromInt(0x1650);\n    setBorderAsm(probe.*);\n    var game = Game{',1),
 'hardware_observer':original.replace('    var game = Game{', '    const probe:*volatile u8=@ptrFromInt(0x0100);\n    setBorderAsm(probe.*);\n    var game = Game{',1),
 'irq_vector_write':original.replace('    var game = Game{', '    const probe:*volatile u16=@ptrFromInt(0x0314);\n    probe.*=0x9000;\n    var game = Game{',1).replace('probe.*=','probe.* = '),
 'unbounded_mutable_index':original.replace('        const offset = pixelOffset(base, pixel);','        var offset:u16 = pixelOffset(base, pixel);',1),
 'escaped_offset_alias':original.replace('    var offset = base;','    var offset = base;\n    const observer:*u16=&offset;\n    observer.* = observer.*;',1),
}
for name,source in variants.items():
 assert source!=original,name;path=out/(name+'.zp64');path.write_text(source);images=[]
 for phase,binary in [('before',w/'zp64c-before'),('after',w/'zp64c-verified')]:
  artifact=out/(name+'-'+phase+'.prg');q=subprocess.run([str(binary),'compile',str(path),'-o',str(artifact)],capture_output=True,text=True,env=dict(os.environ,ZEROPAGE_64TASS=str(Path('../zeropage-tooling/bin/64tass').resolve())));(out/(name+'-'+phase+'.log')).write_text(q.stdout+q.stderr);q.check_returncode();images.append(artifact)
 assert images[0].read_bytes()==images[1].read_bytes(),name
 assert 'fixed-extent leaf'not in Path(str(images[1])+'.asm').read_text(),name
 rows.append(dict(name=name,source=str(path),before=str(images[0]),after=str(images[1]),exact_fallback=True));print(name,'exact fallback green',flush=True)
# A real arithmetic-byte fault must be caught by the paired native execution,
# rather than relying only on the frozen artifact SHA checks.
artifact=w/'applications/tictactoe.prg';lab=labels(Path(str(artifact)+'.labels'));raw=bytearray(artifact.read_bytes());start=lab['pixelOffset']-0x801+2;end=lab['glyphFilled']-0x801+2;needle=bytes([0x18,0x69,0x28,0x48,0x8a,0x69,0]);site=raw.index(needle,start,end);raw[site+2]=41;fault=out/'corrupt-add.prg';fault.write_bytes(raw);q=subprocess.run([str(w/'native'),'build/opt-after/round227/applications/tictactoe.prg',str(fault),str(w/'native.plan')],capture_output=True,text=True);(out/'corrupt-add.log').write_text(q.stdout+q.stderr);assert q.returncode==5 and 'equivalence failed'in q.stderr
files=[Path(__file__),fault,out/'corrupt-add.log',*[p for p in out.rglob('*')if p.is_file()]];(out/'proof.json').write_text(json.dumps(dict(status='green',source_declines=rows,native_fault_rejected=True,native_fault_byte=0x801+site,method='Six compiler-produced full application variants exercise unknown assembly, code/HW readers, IRQ-vector writes, mutable full-word index and escaped offset alias. Each old/current PRG exactly identical and no regional marker emitted. Inputs are QA artifacts, never original app rewrites or gain examples. Actual current arithmetic byte corrupted40→41 is rejected by normal paired native equivalence at the real physical call.',sha256={str(p):sha(p)for p in files}),indent=2)+'\n')
