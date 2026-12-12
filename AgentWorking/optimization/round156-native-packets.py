import json,os,re,subprocess,sys
from pathlib import Path
if not __debug__:raise SystemExit('Verification requires assertions')
sys.path.insert(0,'scripts')
from optimization_report import digest
w=Path('build/opt-after/round156');n=w/'native';out=n/'packets';out.mkdir(exist_ok=True)
cases=[
 ('a-x','lda f_a\nsta f_b\nldx f_b\n',True),
 ('a-y','lda f_a\nsta f_b\nldy f_b\n',True),
 ('x-a','ldx f_a\nlda f_b\nlda f_a\n',True),
 ('y-a','ldy f_a\nsty f_b\nlda f_b\n',True),
 ('copied-values','ldy f_a\nsty f_b\nlda f_b\nsta f_hi\nldx f_hi\n',True),
 ('alias-disjoint','ldx f_hi\nlda f_a\nsta f_lo\nlda f_pair+1\n',True),
 ('overwritten-alias','ldx f_pair+1\nlda f_a\nsta f_hi\nlda #9\nlda f_pair+1\n',False),
 ('rmw-overlap','ldx f_hi\ninc f_pair+1\nlda f_hi\n',False),
 ('rmw-disjoint','ldx f_hi\ninc f_lo\nlda f_pair+1\n',True),
 ('constant-memory','lda #37\nsta f_a\nlda #8\nldy f_a\n',True),
 ('literal-transfer','lda #255\nldx #255\n',True),
 ('zero-transfer','ldx #0\nlda #0\n',True),
 ('y-repeat','ldy f_a\nsty f_b\nldy f_b\nlda #5\n',True),
 ('literal-repeat','lda #5\nldx #9\nlda #5\nldy #8\n',True),
 ('live-nz','ldx f_a\nlda f_b\nldx f_a\n',False),
 ('all-removed-nz','ldx f_a\nlda f_b\nldx f_a\nlda f_b\n',False),
 ('no-x-y','ldy f_a\nsty f_b\nldx f_b\n',False),
 ('unknown-read','ldx f_hi\nlda $d012\nlda f_hi\n',False),
 ('unknown-write','ldx f_hi\nsta $c110\nlda f_hi\n',False),
 ('label','ldx f_hi\nagain:\nlda f_hi\n',False),
 ('flag-consumer','ldx f_a\nlda f_b\nldx f_a\nbeq zero\nlda #13\nrts\nzero:\nlda #41\n',False),
 ('store-keeps-old-register','lda f_hi\nstx f_hi\ntax\nlda f_hi\n',False),
 ('mode-reset','ldx f_hi\nsed\nlda f_hi\n',False),
 ('stack-reset','ldx f_hi\npha\npla\nlda f_hi\n',False),
]
header='* = $2000\n; zeropage_section_begin owner=function:f kind=static_frame\nf_a:\n.byte 0\nf_b:\n.byte 0\nf_pair:\nf_lo:\n.byte 0\nf_hi:\n.byte 0\nf_c:\n.byte 0\n; zeropage_section_end owner=function:f kind=static_frame\n; zeropage_section_begin owner=function:f kind=code\nf:\n'
tail='code_last:\n    rts\n; zeropage_section_end owner=function:f kind=code\n' 
assemblies=[header+''.join(('    '+line if not line.endswith(':')else line)+'\n'for line in body.splitlines())+tail for _,body,_ in cases]
generator='''const std=@import("std");
const parser=@import("parser.zig");
const values=@import("codegen/tass64/register_values.zig");
pub fn main(init:std.process.Init)!void {
const a=init.gpa;const parsed=try parser.parseSource(a,"fn f() callconv(.static) void {} export fn main() void { f(); }");defer parsed.deinit(a);
const inputs=[_][]const u8{'''+','.join(json.dumps(s)for s in assemblies)+'''};
for(inputs,0..)|input,index|{
const result=try values.rewrite(a,parsed.program,input);defer if(result)|text|a.free(text);
for([_] []const u8{input,result orelse input},0..)|text,phase|{
const path=try std.fmt.allocPrint(a,"build/opt-after/round156/native/packets/{d}-{d}.asm",.{index,phase});defer a.free(path);
try std.Io.Dir.cwd().writeFile(init.io,.{.sub_path=path,.data=text});
}
}
}
'''
temp=Path('src/.r156_packet_generator.zig');assert not temp.exists()
(n/'packet-generator.zig').write_text(generator);temp.write_text(generator)
env=dict(os.environ,DEVELOPER_DIR='/Library/Developer/CommandLineTools',SDKROOT='/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk')
try:
 r=subprocess.run(['../zeropage-tooling/bin/zig','run',str(temp),'-lc','--sysroot',env['SDKROOT'],'--libc',str(Path('build/opt-after/round137/libc-sdk26.txt').resolve())],env=env,capture_output=True,text=True)
 (n/'packet-generator.log').write_text(r.stdout+r.stderr);assert r.returncode==0,r.stderr
finally:temp.unlink()
tass=os.environ.get('ZEROPAGE_64TASS')or str(Path('../zeropage-tooling/bin/64tass').resolve());files=[Path(__file__),n/'packet-generator.zig',n/'packet-generator.log',n/'packets.cpp',n/'packets-compare',Path('src/codegen/tass64/register_values.zig')];rows=[]
for index,(name,_,changed)in enumerate(cases):
 paths=[];ends=[]
 for phase in(0,1):
  asm=out/f'{index}-{phase}.asm';p=out/f'{index}-{phase}.prg';lab=out/f'{index}-{phase}.labels'
  subprocess.run([tass,'--m6502','--cbm-prg','--vice-labels','-l',str(lab),'-o',str(p),str(asm)],capture_output=True,check=True)
  ends.append(1+next(int(m[1],16)for line in lab.read_text().splitlines()if(m:=re.fullmatch(r'al ([0-9a-fA-F]+) \.code_last',line))))
  paths.append(p);files.extend((asm,p,lab))
 assert (paths[0].read_bytes()!=paths[1].read_bytes())==changed,name
 r=subprocess.run([str(n/'packets-compare'),*map(str,paths),str(max(ends))],capture_output=True,text=True)
 log=out/(name+'.log');log.write_text(r.stdout+r.stderr);files.append(log);assert r.returncode==0,(name,r.returncode,r.stderr)
 proof=json.loads(r.stdout);assert proof['pairs']==131072 and proof['decimal_pairs']==65536
 rows.append(dict(name=name,changed=changed,observed=proof));print(name,proof,flush=True)
(n/'packets-proof.json').write_text(json.dumps(dict(status='green',paired_calls=sum(r['observed']['pairs']for r in rows),decimal_cases=sum(r['observed']['decimal_pairs']for r in rows),rows=rows,method='24 actual rewrite windows assembled with pinned 64tass, including 12 selections and 12 fallback controls. Every initial A/X byte pair in D0/D1; Y, status and five owned RAM bytes vary with the seed. Four entry-SP contexts, nonzero surrounding RAM, exact A/X/Y/P/SP, all ordinary RAM and live caller bytes, IO/port bus order. Executable byte ranges and inactive hardware-stack bytes excluded; storage addresses fixed and no stores removed. Complementary to CLI source benchmarks, not a source-language BCD claim.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n')
