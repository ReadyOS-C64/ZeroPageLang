import json,re,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
w=Path('build/opt-after/round258');changes=json.load(open(w/'production/corpus-changes.json'));rows=[]
# Selected unchanged, source-declared scalar/optional functions. Other original
# pointer, IO and called functions are covered by their complete host fixtures.
specs={
 'switch_scalars':dict(classifyByte=(0,256),classifyWord=(0,65536),classifyUsize=(0,65536),invert=(0,2),boolElse=(0,2),signedByteClass=(0,256),signedWordClass=(0,65536),charClass=(0,256),blockProng=(0,256),nestedSwitch=(0,256)),
 'enum_struct_extra':dict(chooseCell=(0,2)),
 'enums':dict(next=(0,3),blockChoice=(0,2),turnScore=(6,3)),
 'loops_calls_conditions_extra':dict(boolPair=(2,4)),
 'scalar_if_expressions':dict(signedByte=(0,2),signedWord=(0,2),nestedPick=(0,256),boolFromIf=(0,256),wordFromComparison=(4,65536)),
 'optionals_scalars':dict(countSomeSwitch=(5,512),wordSwitch=(5,131072)),
 'operator_precedence_extra':dict(chooseByte=(3,512),blockWord=(4,65536)),
 '03_functions':dict(isEqual8=(1,65536)),
}
cmd=['/usr/bin/clang++','-std=c++20','-O2','-Ithird_party/peddle',str(w/'focused.cpp'),*[str(Path('third_party/peddle/Peddle')/n)for n in('Peddle.cpp','PeddleDebugger.cpp','PeddleDisassembler.cpp','StrWriter.cpp')],'-o',str(w/'focused')];q=subprocess.run(cmd,capture_output=True,text=True);(w/'focused-build.log').write_text(q.stdout+q.stderr);q.check_returncode()
for source,change in changes.items():
 key=Path(source).stem
 if key not in specs:continue
 before,after=[Path(change[p]['artifact'])for p in ('before','after')];maps=[json.load(open(str(p)+'.zpmap.json'))for p in (before,after)];labels={name:int(value,16)for value,name in re.findall(r'(?m)^al ([0-9a-fA-F]+) \.(\S+)$',Path(str(after)+'.labels').read_text())};oldlabels={name:int(value,16)for value,name in re.findall(r'(?m)^al ([0-9a-fA-F]+) \.(\S+)$',Path(str(before)+'.labels').read_text())};text=Path(source).read_text();lines=[str(len(specs[key]))];functions=[]
 for name,(mode,limit) in specs[key].items():
  match=re.search(r'fn '+name+r'\(([^)]*)\)',text);assert match;params=[]
  for arg in match[1].split(','):
   argname,ty=map(str.strip,arg.split(':'));width=3 if ty=='?u16'else 2 if ty in('u16','i16','usize','?u8')else 1;label=name+'_'+argname;assert oldlabels[label]==labels[label];params.append((labels[label],width))
  assert oldlabels[name]==labels[name];lines.append(' '.join(map(str,[name,labels[name],mode,limit,len(params),*[x for p in params for x in p]])));functions.append(dict(name=name,declared_parameters=match[1],mode=mode,domain_cases=limit,full_parameter_bytes=sum(p[1]for p in params)))
 plan=w/(key+'.plan');plan.write_text('\n'.join(lines)+'\n');q=subprocess.run([str(w/'focused'),str(before),str(after),str(plan)],capture_output=True,text=True);(w/(key+'-focused.log')).write_text(q.stdout+q.stderr);q.check_returncode();result=json.loads(q.stdout);rows.append(dict(source=source,before=str(before),after=str(after),functions=functions,result=result));print(key,result,flush=True)
files=[*[Path(r['source'])for r in rows],*[Path(str(r[k])+suffix)for r in rows for k in ('before','after')for suffix in ('','.asm','.labels','.zpmap.json')],*[Path('third_party/peddle/Peddle')/n for n in ('Peddle.cpp','PeddleExec_cpp.h','PeddleDebugger.cpp','PeddleDisassembler.cpp','StrWriter.cpp')],Path('third_party/peddle/zeropage_peddle.cpp'),Path(__file__),w/'focused.cpp',w/'focused',*[w/(k+'.plan')for k in specs],*[w/(k+'-focused.log')for k in specs]]
(w/'focused-proof.json').write_text(json.dumps(dict(status='green',rows=rows,total_pairs=sum(r['result']['pairs']for r in rows),functions=sum(len(r['functions'])for r in rows),method='Actual unmodified normal CLI before/after functions through a real hardware JSR/RTS. Full declared scalar/enum/bool/optional parameter bytes. All single byte/word raw domains and optional tags/payloads, selected two-parameter full domains; 8 seeded CPU states per tuple, SP0/127/249/253, binary/decimal. Exact raw AXYP/SP/ordered writes/final actual dirty RAM/peak hardware and valid own return payload. Original selected functions must be leaves; no code/source/CPU read substitutions or flag masks. Complete original pointer/IO/called functions remain full host-fixture coverage, not claimed exhaustive here.',sha256={str(p):sha(p)for p in files}),indent=2)+'\n')
