"""Actual pass prototype; does not enroll the pass in the production pipeline."""
import json,os,re,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts')
from optimization_report import digest
sys.path.insert(0,'build/opt-after/round175/native')
from shift_audit import dead_flags,scopes,Z,N
w=Path('build/opt-after/round176');p=w/'prototype';p.mkdir(exist_ok=True);temp=Path('src/.r176_scratch_probe.zig');assert not temp.exists()
files=[Path(__file__),Path('build/opt-after/round175/native/shift_audit.py'),Path('scripts/optimization_report.py'),Path('src/codegen/tass64/scratch_reloads.zig'),Path('build/opt-after/round175/native/compare-public'),Path('build/opt-after/round175/native/compare-public.cpp')];rows=[]
code='const std=@import("std");const parser=@import("parser.zig");const pass=@import("codegen/tass64/scratch_reloads.zig");pub fn main(init:std.process.Init)!void{const a=init.gpa;\n'
for convention in('static','stack'):
 source=Path('examples/benchmarks/calls/public_shift_'+convention+'.zp64');before=Path('build/opt-after/round175/public/'+convention+'-after.prg');asm=Path(str(before)+'.asm')
 files.extend((source,before,asm,Path(str(before)+'.labels'),Path(str(before)+'.zpmap.json')))
 code+='{const parsed=try parser.parseSource(a,'+json.dumps(source.read_text())+');defer parsed.deinit(a);const after=(try pass.rewrite(a,parsed.program,'+json.dumps(asm.read_text())+')) orelse return error.ExpectedReload;defer a.free(after);try std.Io.Dir.cwd().writeFile(init.io,.{.sub_path='+json.dumps(str(p/(convention+'-after.asm')))+',.data=after});}\n'
code+='}';generator=p/'generator.zig';generator.write_text(code);temp.write_text(code)
try:
 q=subprocess.run(['../zeropage-tooling/bin/zig','run',str(temp),'-lc','--sysroot','/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk','--libc',str(Path('build/opt-after/round137/libc-sdk26.txt').resolve())],env=dict(os.environ,DEVELOPER_DIR='/Library/Developer/CommandLineTools'),capture_output=True,text=True);log=p/'generator.log';log.write_text(q.stdout+q.stderr);q.check_returncode()
finally:temp.unlink()
files.extend((generator,log))
def labels(path):return {m[2]:int(m[1],16) for line in path.read_text().splitlines() if(m:=re.fullmatch(r'al ([0-9a-fA-F]+) \.(.+)',line))}
for convention in('static','stack'):
 before=Path('build/opt-after/round175/public/'+convention+'-after.prg');after=p/(convention+'-after.prg');asm=p/(convention+'-after.asm');labfile=Path(str(after)+'.labels')
 q=subprocess.run(['../zeropage-tooling/bin/64tass','--m65xx','--cbm-prg','--vice-labels','-l',str(labfile),'-o',str(after),str(asm)],capture_output=True,text=True);log=p/(convention+'-assemble.log');log.write_text(q.stdout+q.stderr);q.check_returncode()
 old=Path(str(before)+'.asm').read_text();new=asm.read_text();needle='    stx zeropage_shift_value+1\n    ldx zeropage_shift_value+1\n';assert old.count(needle)==1 and new==old.replace(needle,'    stx zeropage_shift_value+1\n')
 lines=old.splitlines();removed={i for i,line in enumerate(lines) if line.strip()=='ldx zeropage_shift_value+1' and i>0 and lines[i-1].strip()=='stx zeropage_shift_value+1'};assert len(removed)==1
 assert all(dead_flags(lines,i+1,scopes(lines),removed,Z|N) for i in removed)
 labs=[labels(Path(str(before)+'.labels')),labels(labfile)];m=json.loads(Path(str(before)+'.zpmap.json').read_text());spans=[]
 for s in m['sections']:
  if s['kind']=='code' or s['size']==0:continue
  assert s['kind'] in('static_frame','scratch')
  label=s['labels'][0];assert labs[0][label]==s['start'];spans.append((s['start'],labs[1][label],s['size']))
  for label in s['labels']:assert labs[0][label]-s['start']==labs[1][label]-spans[-1][1]
 location=labs[0]['zeropage_shift_value']+1
 owned=[s for s in m['sections']if s['kind']=='scratch' and s['size'] and s['owner']=='compiler' and s['start']<=location<s['end']];assert len(owned)==1 and(owned[0]['end']<=0xa000 or 0xc000<=owned[0]['start']<owned[0]['end']<=0xd000)
 header=[labs[0]['widened'],labs[1]['widened'],labs[0]['widened_value'],labs[1]['widened_value'],15,1,0,0,0,0,0,0,0,len(spans),0]
 plan=p/(convention+'.txt');plan.write_text(' '.join(map(str,header))+'\n'+''.join(' '.join(map(str,s))+'\n'for s in spans)+'0 0 0 0\n0\n')
 q=subprocess.run(['build/opt-after/round175/native/compare-public',str(before),str(after),str(plan)],capture_output=True,text=True);log=p/(convention+'-compare.log');log.write_text(q.stdout+q.stderr);q.check_returncode();observed=json.loads(q.stdout);assert observed['cases']==65536 and observed['gain_range']==[4,4] and observed['peak']==[1,1] and observed['software_peak']==[0,0]
 assert before.stat().st_size-after.stat().st_size==3 and observed['cycles'][0]/65536==49.5 and observed['cycles'][1]/65536==45.5
 files.extend((after,asm,labfile,plan,log,p/(convention+'-assemble.log')));rows.append(dict(convention=convention,scope='direct same static kernel only; stack bridge and main not measured yet',prg_bytes=[before.stat().st_size,after.stat().st_size],mean_cycles=[49.5,45.5],observed=observed,removed_reload_lines=sorted(removed),owned_address=location))
(p/'proof.json').write_text(json.dumps(dict(status='green',enrolled_in_production=False,paired_cases=131072,rows=rows,method='Actual current scratch pass prototype on frozen R175 public examples, independently assembled. Exact all-other-text preservation, retained adjacent matching STX and actual map-owned ordinary scratch byte, independent CFG dead-NZ proof. Exhaust all65536 input/register-context seeds per image with independent2*byte+1 oracle, exact AXYP/SP and every hardware-stack byte and ordered bus access, all ordinary RAM and actual mapped retained resident bytes. Enter the pure exported static kernel directly in each image: no internal JSR, source initializer, stack parameter bridge or main runs are claimed. Minimal native plans intentionally contain no typed-local or internal call markers because this prototype covers the parameter-only pure helper. Full source/ABI/corpus/main and relocated-return-PC verification remain required before production enrollment.',sha256={str(f):digest(f)for f in files}),indent=2)+'\n')
print(json.dumps(rows,indent=2))
