"""Supplementary real arithmetic with a branch entering between elided writes."""
import json,os,re,subprocess,sys
from pathlib import Path
if not __debug__:raise SystemExit('Verification requires assertions')
from support import pair,check,w,n
from assignments import symbols
sys.path.insert(0,'scripts')
from optimization_report import digest
folder=n/'edge';folder.mkdir(exist_ok=True);original=Path('examples/benchmarks/calls/leaf_static.zp64');source=folder/'source.zp64';source.write_text(original.read_text());prior=Path('build/opt-after/round170/calls/artifacts/zeropage-static/leaf/workload.prg');text=Path(str(prior)+'.asm').read_text();needle='    sta workload_step_adjusted\n';assert text.count(needle)==1;text=text.replace(needle,'    bne zeropage_r171_skip_low\n'+needle+'zeropage_r171_skip_low:\n');before=folder/'before.prg';after=folder/'after.prg';Path(str(before)+'.asm').write_text(text)
temp=Path('src/.r171_edge_assignments.zig');assert not temp.exists()
generator='''const std=@import("std");const parser=@import("parser.zig");const pass=@import("codegen/tass64/private_local_stores.zig");pub fn main(init:std.process.Init)!void{const a=init.gpa;const parsed=try parser.parseSource(a,'''+json.dumps(source.read_text())+''');defer parsed.deinit(a);const result=try pass.rewrite(a,parsed.program,'''+json.dumps(text)+''') orelse return error.ExpectedPrivateStores;defer a.free(result);try std.Io.Dir.cwd().writeFile(init.io,.{.sub_path='''+json.dumps(str(after)+'.asm')+''',.data=result});}'''
(folder/'generator.zig').write_text(generator);temp.write_text(generator)
try:
 env=dict(os.environ,DEVELOPER_DIR='/Library/Developer/CommandLineTools',SDKROOT='/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk');result=subprocess.run(['../zeropage-tooling/bin/zig','run',str(temp),'-lc','--sysroot',env['SDKROOT'],'--libc',str(Path('build/opt-after/round137/libc-sdk26.txt').resolve())],env=env,capture_output=True,text=True);(folder/'generator.log').write_text(result.stdout+result.stderr);assert result.returncode==0,result.stderr
finally:temp.unlink()
files=[Path(__file__),original,source,prior,Path(str(prior)+'.asm'),Path(str(prior)+'.zpmap.json'),folder/'generator.zig',folder/'generator.log',Path('src/codegen/tass64/private_local_stores.zig'),Path('src/codegen/tass64/stack_pointer_proof.zig'),n/'compare',n/'compare.cpp'];old_map=json.loads(Path(str(prior)+'.zpmap.json').read_text());tass=os.environ.get('ZEROPAGE_64TASS')or str(Path('../zeropage-tooling/bin/64tass').resolve())
for p in (before,after):
 result=subprocess.run([tass,'--m65xx','--cbm-prg','--vice-labels','-l',str(p)+'.labels','-o',str(p),str(p)+'.asm'],capture_output=True,text=True);log=Path(str(p)+'.assemble.log');log.write_text(result.stdout+result.stderr);assert result.returncode==0,result.stderr;lab=symbols(p);mapping=json.loads(json.dumps(old_map));mapping['test_only']='Supplementary assembly; only resident sections independently relocated from assembler labels, code ranges intentionally omitted'
 for section in mapping['sections']:
  if section['kind']=='code':section['start']=None;section['end']=None;continue
  if section['size']and section['start']is not None:
   present=[lab[label]for label in section['labels']if label in lab];assert present;section['start']=min(present);section['end']=section['start']+section['size']
 Path(str(p)+'.zpmap.json').write_text(json.dumps(mapping,indent=2)+'\n');files.append(log)
bundle=pair('edge-enter-after-low',source,[before,after]);files+=bundle['files'];proof,more=check('edge-enter-after-low',[before,after],bundle,[l['benchmark']for l in bundle['labels']],[0,0],1);files+=more;assert proof['virtual_assignment_events']>0
# Corrupt only the marker edge threshold. BNE skips the old low store in the
# first count-one case, so firing that virtual assignment must be rejected.
plan=n/'edge-enter-after-low.txt';lines=plan.read_text().splitlines();head=list(map(int,lines[0].split()));i=1+head[13]
for _ in range(head[14]):i+=1+int(lines[i].split()[-1])
counts=list(map(int,lines[i].split()));start=i+1+counts[0];j=next(index for index,row in enumerate(bundle['assignments']['markers'])if row[2]==0);values=lines[start+j].split();values[4]='4294967294';lines[start+j]=' '.join(values);bad=folder/'wrong-edge-threshold.txt';bad.write_text('\n'.join(lines)+'\n');result=subprocess.run([str(n/'compare'),str(before),str(after),str(bad)],capture_output=True,text=True);log=folder/'wrong-edge-threshold.log';log.write_text(result.stdout+result.stderr);assert result.returncode==5 and 'assignments_equal=0 calls_equal=1 bus_equal=1'in result.stderr,result.stderr
for reg in ('A','X','Y','P'):
 a,b=map(int,re.search(reg+r'=(\d+)/(\d+)',result.stderr).groups());assert a==b
actual,expected=map(int,re.search(r'result=(\d+) expected=(\d+)',result.stderr).groups());assert actual==expected
files.extend((bad,log));(folder/'proof.json').write_text(json.dumps(dict(status='green',paired_calls=proof['cases'],observed=proof,edge_mutation_detected=True,method='Supplementary actual leaf arithmetic with BNE entering between the two writes of an otherwise write-only local. Production DSE runs on the emitter-derived assembly and real source AST. Both taken/non-taken paths occur in all-word/all-byte-count native checks; virtual assignments use source target order to skip only writes bypassed by a control edge. Test labels emit no bytes. Corrupting that edge threshold fails logical assignment comparison while results, raw CPU/call states and IO remain equal. Resident test maps are independently relocated from assembler labels; no original source/profile is changed.',sha256={str(p):digest(p)for p in sorted(set(files))}),indent=2)+'\n');print('assignment edge passed',proof,flush=True)
