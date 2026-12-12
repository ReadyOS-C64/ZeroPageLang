"""Reject equal-CPU wrong operand identity and real extra hardware activity."""
import json,subprocess,sys
from pathlib import Path
from shape import shape
sys.path.insert(0,'scripts');from optimization_report import digest
w=Path('build/opt-after/round205');out=w/'proof';folder=out/'zeropage-expression-static-leaf';base=folder/'plan.txt';data=base.read_text().splitlines();header=list(map(int,data[0].split()));step_count,group_count,span_count=header[2:5];index=1+span_count+step_count;assert int(data[index])==2;fields=data[index+1].split();fields[1]=data[index+2].split()[1];corrupt=data.copy();corrupt[index+1]=' '.join(fields);plan=out/'wrong-equal-byte-plan.txt';plan.write_text('\n'.join(corrupt)+'\n');build=next(r for r in json.loads((w/'commute-probe/profile-builds.json').read_text())if r['compiler']=='zeropage-expression-static'and r['workload']=='leaf');images=[build['reference_artifact'],build['artifact']];q=subprocess.run([str(out/'compare'),*images,str(plan)],capture_output=True,text=True);log=out/'wrong-equal-byte.log';log.write_text(q.stdout+q.stderr);assert q.returncode!=0 and'group read-role mismatch rawCPU=1'in q.stderr
# The first state word is zero in this case: low and high bytes have the same
# numeric value, so this control requires operand identity rather than bits.
files=[Path(__file__),plan,log];texts=[Path(p+'.asm').read_text()for p in images];cases=[]
def reject(name,a,b):
 try:shape(a,b)
 except (AssertionError,IndexError,TypeError,ValueError):cases.append(name);return
 raise AssertionError('accepted '+name)
a,b=texts;g=json.loads((folder/'certificate.json').read_text())['groups'][0];lines=b.splitlines();opline=next(i for i in range(g['new_start'],g['new_end'])if lines[i].strip()=='adc workload_run_state');modified=lines.copy();modified[opline]='    adc workload_run_state+1';reject('wrong low read byte',a,'\n'.join(modified))
modified=lines.copy();modified[opline]='    sbc workload_run_state';reject('subtraction substituted',a,'\n'.join(modified))
pubs=[i for i,line in enumerate(lines)if line.strip().startswith('; zeropage_private_')];assert pubs;modified=lines.copy();modified.pop(pubs[0]);reject('missing real source publication',a,'\n'.join(modified))
modified=lines.copy();modified[pubs[0]]=modified[pubs[0]].replace('register=a','register=y');assert modified!=lines;reject('wrong source publication register',a,'\n'.join(modified))
modified=lines.copy();modified.insert(g['new_start'],'    pha');modified.insert(g['new_end'],'    pla');reject('added hardware activity shape',a,'\n'.join(modified))
modified=lines.copy();modified.insert(g['new_start'],'; zeropage_inline_begin function=extra');reject('new logical boundary',a,'\n'.join(modified))
# Build an explicitly different adverse-test engine. Production/native positive
# engine and its frozen source are retained verbatim.
s=(out/'compare.cpp').read_text();s=s.replace('bool corrupt=argc>4;', 'bool inject=argc>4;bool injected=false;bool corrupt=false;')
needle='   if(!a.valid||!b.valid||!cpu(a,b))return false;';assert s.count(needle)==1
s=s.replace(needle,'''   if(inject&&!injected&&s.group>=0){
    injected=true;unsigned saved=b.reg.pc;uint8_t old0=b.memory[0x200],old1=b.memory[0x201];b.memory[0x200]=0x48;b.memory[0x201]=0x68;b.setPc(0x200);b.step();b.step();b.memory[0x200]=old0;b.memory[0x201]=old1;b.setPc(saved);std::fprintf(stderr,"extra actual PHA/PLA rawCPU=%u\\n",cpu(a,b));
   }
'''+needle);source=out/'negative-compare.cpp';source.write_text(s);engine=out/'negative-compare';q=subprocess.run(['/usr/bin/clang++','-O3','-std=c++20','-DNDEBUG','-Ithird_party/peddle',str(source),*[str(p)for p in [Path('third_party/peddle/Peddle')/n for n in('Peddle.cpp','PeddleDebugger.cpp','PeddleDisassembler.cpp','StrWriter.cpp')]],'-o',str(engine)],capture_output=True,text=True);bl=out/'negative-build.log';bl.write_text(q.stdout+q.stderr);q.check_returncode();q=subprocess.run([str(engine),*images,str(base),'extra-hardware'],capture_output=True,text=True);hl=out/'extra-hardware.log';hl.write_text(q.stdout+q.stderr);assert q.returncode!=0 and'extra actual PHA/PLA rawCPU=1'in q.stderr;files.extend([source,engine,bl,hl,base,folder/'certificate.json',out/'compare.cpp',out/'compare'])
(out/'negative-proof.json').write_text(json.dumps(dict(status='green',static_cases=cases,static_negative_cases=len(cases),runtime_negative_cases=2,method='Independent shape rejects wrong read byte, wrong operation, missing/changed actual publication, added hardware instructions and logical boundary. Runtime plan names the high state byte where the actual low is read while both values are zero; raw CPU is equal but actual identity fails. Separate explicitly adverse native engine executes real PHA/PLA at the first completed word group; raw CPU returns equal but actual hardware event journal rejects it. No source/production/positive-engine mutation.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n');print(len(cases),'shape controls and2 equal-CPU actual operand/HW controls green')
