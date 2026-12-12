"""Whole current-source prototype, with explicit recurrence-only effects/call cuts."""
from pathlib import Path
import json,subprocess,sys
sys.path.insert(0,'scripts');from call_calibration_measure import labels
w=Path('build/opt-after/round255');raw=Path('build/opt-after/round254/native.cpp').read_text()
def replace(old,new):
 global raw
 assert raw.count(old)==1,(old[:70],raw.count(old));raw=raw.replace(old,new)
replace('if(x.kind==2&&x.exit)', 'if(x.kind==3&&x.exit){if(x.a!=y.a||(x.p&0xbe)!=(y.p&0xbe))return false;}\n  else if(x.kind==2&&x.exit)')
replace(' bool selectedCall()const{return false;}', ''' unsigned stepEntry=0,stepEnd=0,cacheAt=0,stepCall=0;bool inStep=false;
 unsigned previousStep=0,stepIndex=0;uint64_t stepStarts=0,stepExits=0,stepWrites=0;
 bool selectedCall()const{return false;}''')
replace('if(kind==0)++physicalBoundaries;', '''if(kind==0){++physicalBoundaries;if(id==roles[2]&&!returns.empty()&&returns.back().pc==stepCall+2)kind=3;}''')
replace('bool observe(){\n','''bool observe(){
  bool selectedEntry=(!after&&reg.pc==functions[roles[2]].first&& !returns.empty()&&returns.back().pc==stepCall+2)||(after&&reg.pc==stepEntry);
  if(selectedEntry){if(inStep)return false;unsigned index=memory[functions[roles[2]].params[1].first];
   if(index==0){stepIndex=0;++stepStarts;}else if(index!=stepIndex||word(cacheAt)!=previousStep)return false;
   inStep=true;
   if(after)boundary(roles[2],false);
  }
  if(after&&reg.pc>=stepEntry&&reg.pc<stepEnd&&memory[reg.pc]==0x60){if(!inStep)return false;boundary(roles[2],true);}
  if(inStep&&memory[reg.pc]==0x60){if(word(cacheAt)!=(unsigned(reg.a)|(unsigned(reg.x)<<8)))return false;previousStep=word(cacheAt);++stepIndex;++stepExits;}
''')
# Exact normal physical entry is an internal continuation on decimal fallback,
# not another invocation; the actual variant entry was already recorded.
replace('if(reg.pc==f.first){boundary(i,false);','if(reg.pc==f.first){if(!(after&&i==roles[2]&&inStep))boundary(i,false);')
# Keep inStep through the physical return observation and finish only after it executes.
replace('if(op==0x60){auto r=returns.back();', 'if(op==0x60){inStep=false;auto r=returns.back();')
replace('inlineActive=false;lastRemoved.fill(false);', 'inlineActive=false;inStep=false;stepIndex=0;lastRemoved.fill(false);')
replace('if(!valid||oracleActive||inlineActive||maskActive', 'if(!valid||inStep||oracleActive||inlineActive||maskActive')
replace('if(pc!=0x3000){auto it=sites.find(pc);if(it==sites.end()||it->second.second!=target)return false;}', 'if(pc!=0x3000){auto it=sites.find(pc);if(it==sites.end()||it->second.second!=target)return false;}')
replace('calls.push_back({target,priorSp})', 'calls.push_back({after&&target==stepEntry?functions[roles[2]].first:target,priorSp})')
replace('if(code[at])valid=false;\n', '''if(code[at])valid=false;
   if(inStep&&at>=cacheAt&&at<cacheAt+2){++stepWrites;ZeroPagePeddleMachine::write(at,value);return;}
''')
replace(' std::vector<std::pair<unsigned,unsigned>>data;', ''' if(!(plan>>b.stepEntry>>b.stepEnd>>a.cacheAt>>a.stepCall)||b.stepEntry>=b.stepEnd)return 4;
 b.cacheAt=a.cacheAt;b.stepCall=a.stepCall;
 for(unsigned at=b.stepEntry;at<b.stepEnd;++at)a.code[at]=b.code[at]=true;
 auto it=b.sites.find(b.stepCall);if(it==b.sites.end()||it->second.second!=b.functions[b.roles[2]].first)return 4;it->second.second=b.stepEntry;
 std::vector<std::pair<unsigned,unsigned>>data;''')
replace(' std::printf("{\\"status', ''' std::fprintf(stderr,"recurrence starts=%llu/%llu exits=%llu/%llu privateWrites=%llu/%llu\\n",(unsigned long long)a.stepStarts,(unsigned long long)b.stepStarts,(unsigned long long)a.stepExits,(unsigned long long)b.stepExits,(unsigned long long)a.stepWrites,(unsigned long long)b.stepWrites);
 std::printf("{\\"status''')
# Both sides already use R254 masks. Keep those actual checks identical.
raw=raw.replace('after&&reg.pc==initialize','reg.pc==initialize').replace('after&&reg.pc==ready','reg.pc==ready').replace('after&&reg.pc==inlineEntry','reg.pc==inlineEntry').replace('after&&reg.pc==inlineDone','reg.pc==inlineDone').replace('after&&(at==maskLo||at==maskHi)','(at==maskLo||at==maskHi)')
replace('b.cacheAt=a.cacheAt;b.stepCall=a.stepCall;', 'b.cacheAt=a.cacheAt;b.stepCall=a.stepCall;a.initialize=b.initialize;a.ready=b.ready;a.maskLo=b.maskLo;a.maskHi=b.maskHi;')
replace('unsigned a,x,y,p,sp,kind,callerSp;', 'unsigned a,x,y,p,sp,kind,callerSp,licensed;')
replace('kind,callerSp,{}};', 'kind,callerSp,licensed,{}};')
replace('unsigned previousStep=0,stepIndex=0;', 'unsigned licensed=0;unsigned previousStep=0,stepIndex=0;')
a=raw.index('  if(x.kind==3&&x.exit)');b=raw.index('\n }return true;',a)
raw=raw[:a]+'''  if(x.licensed!=y.licensed||x.a!=y.a||(x.p&~x.licensed)!=(y.p&~y.licensed))return false;'''+raw[b:]
replace('++stepIndex;++stepExits;', '++stepIndex;++stepExits;licensed=0x41;')
replace('if(after&&reg.pc>=stepEntry&&reg.pc<stepEnd&&memory[reg.pc]==0x60){if(!inStep)return false;boundary(roles[2],true);}', '')
replace('++stepIndex;++stepExits;licensed=0x41;', '++stepIndex;++stepExits;licensed=0x41;if(after&&reg.pc>=stepEntry&&reg.pc<stepEnd)boundary(roles[2],true);')
replace('inlineActive=false;inStep=false;', 'inlineActive=false;licensed=0;inStep=false;')
replace('a.inlinePreCalls==b.inlinePreCalls&&','')
# A return C/V difference may only survive through instructions that neither
# consume nor expose it. Discharge each bit at its actual definition, using
# actual raw CPU data throughout. Physical calls/returns remain observations.
replace('if(op==0||op==0x40)return false;', '''if(licensed&&!inStep){unsigned reads=0,kills=0;
 switch(op){case 0x18:case 0x38:case 0xc9:case 0xcd:case 0xe0:case 0xc0:case 0x4e:case 0x0e:kills=1;break;
 case 0x6e:case 0x2e:reads=1;kills=1;break;
 case 0x69:case 0x6d:case 0xe9:case 0xed:reads=1;kills=0x41;break;
 case 0x90:case 0xb0:reads=1;break;case 0x50:case 0x70:reads=0x40;break;
 case 0x20:case 0x60:case 0x08:case 0x28:case 0x40:reads=0xff;break;
 case 0xad:case 0xae:case 0xac:case 0xa9:case 0xa2:case 0xa0:case 0x8d:case 0x8e:case 0x8c:case 0x85:case 0x86:case 0x84:case 0x48:case 0x68:case 0x8a:case 0x98:case 0xaa:case 0xa8:case 0xf0:case 0xd0:case 0x10:case 0x30:case 0x4c:case 0x91:case 0xee:case 0xe6:break;
 default:std::fprintf(stderr,"unknown licensed op%02x at%04x\\n",op,pc);return false;
 }if(reads&licensed)return false;licensed&=~kills;
 }
 if(op==0||op==0x40)return false;''')
(w/'prototype-app.cpp').write_text(raw);cmd=['/usr/bin/clang++','-std=c++20','-O2','-Ithird_party/peddle',str(w/'prototype-app.cpp'),*[str(Path('third_party/peddle/Peddle')/p)for p in ('Peddle.cpp','PeddleDebugger.cpp','PeddleDisassembler.cpp','StrWriter.cpp')],'-o',str(w/'prototype-app')];q=subprocess.run(cmd,capture_output=True,text=True);(w/'prototype-app-build.log').write_text(q.stdout+q.stderr);q.check_returncode()
for name in ('original','idiomatic'):
 old=Path('build/opt-after/round254/applications')/('tictactoe_'+name+'-after.prg');new=w/'prototype'/(name+'.prg');lab=labels(Path(str(new)+'.labels'));oldlab=labels(Path(str(old)+'.labels'));image=old.read_bytes();lo=oldlab['for_8_body'];hi=oldlab['zeropage_regional_inline_drawCell_glyphFilled_entry'];packet=b'\x20'+oldlab['pixelOffset'].to_bytes(2,'little');sites=[pc for pc in range(lo,hi)if image[pc-0x801+2:pc-0x801+5]==packet];assert len(sites)==1
 # Both phases already include R254's masks: use the current mask entry/done,
 # not the R253 private inline PCs from its before image.
 plan=Path('build/opt-after/round254/native-'+name+'.plan').read_text().splitlines();p=lab['zeropage_regional_inline_drawCell_glyphFilled_entry'];d=lab['zeropage_regional_inline_drawCell_glyphFilled_done'];count=int(plan[0]);idx=1
 for _ in range(count):params=int(plan[idx].split()[3]);idx+=params+1
 idx+=1;code_ranges=int(plan[idx]);idx+=1+code_ranges;scratch=int(plan[idx]);idx+=1+scratch;plan[idx]=f'0 21 {p} {d}'

 for at in range(idx+3,idx+3+int(plan[idx+2])):
  parts=plan[at].split();parts[0]=parts[1];plan[at]=' '.join(parts)
 nativeplan=w/('prototype-app-'+name+'.plan');nativeplan.write_text('\n'.join(plan)+'\n'+f"{lab['zeropage_loop_step_pixelOffset_entry']} {lab['zeropage_loop_step_pixelOffset_steps']+8} {lab['pixelOffset_offset']} {sites[0]}\n")
 args=[str(w/'prototype-app'),str(old),str(new),str(nativeplan),'renderer',str(w/('prototype-app-'+name+'.jsonl'))];q=subprocess.run(args,capture_output=True,text=True);(w/('prototype-app-'+name+'.log')).write_text(q.stdout);(w/('prototype-app-'+name+'-diagnostics.log')).write_text(q.stderr);print(name,q.stdout,q.stderr,flush=True);q.check_returncode()
