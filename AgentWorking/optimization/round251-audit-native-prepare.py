"""Build explicit actual-inline-cut/JSR-elision Peddle checker for the prototype."""
from pathlib import Path
import json,subprocess,sys
sys.path.insert(0,'scripts');from run_call_calibration import sha
w=Path('build/opt-after/round251');raw=Path('build/opt-after/round249/native.cpp').read_text()
def replace(old,new):
 global raw
 assert raw.count(old)==1,(old,raw.count(old));raw=raw.replace(old,new)
replace('class Source:public ZeroPagePeddleMachine{', '''struct Cut {
 unsigned id; bool exit; unsigned a,x,y,p,sp,kind,callerSp; std::vector<unsigned> params;
};
bool cutsEqual(const std::vector<Cut>&a,const std::vector<Cut>&b){
 if(a.size()!=b.size())return false;
 for(unsigned i=0;i<a.size();++i){const auto&x=a[i];const auto&y=b[i];
  if(x.id!=y.id||x.exit!=y.exit||x.a!=y.a||x.x!=y.x||x.y!=y.y||x.p!=y.p||x.params!=y.params)return false;
  if(x.kind==0&&y.kind==0){if(x.sp!=y.sp)return false;}
  else if(x.kind==1&&y.kind==2){
   if(x.callerSp!=y.callerSp||x.sp!=((x.callerSp-2)&255)||y.sp!=y.callerSp)return false;
  }else return false;
 }return true;
}
class Source:public ZeroPagePeddleMachine{''')
replace('std::vector<uint64_t>boundaries;', 'std::vector<Cut>boundaries;')
replace('unsigned origin,limit,pc,op,priorSp,priorA,priorP,hwWrites,callSerial,keyIndex,peak,boardAt,boardCursor,visibleAt;bool audit=false,valid=true,oracleActive=false;', '''unsigned origin,limit,pc,op,priorSp,priorA,priorP,hwWrites,callSerial,keyIndex,peak,boardAt,boardCursor,visibleAt;bool audit=false,valid=true,oracleActive=false;
 unsigned removedCall=0,inlineEntry=0,inlineDone=0,inlineFunction=0,inlineSp=0;
 bool after=false,inlineActive=false;
 std::array<unsigned,256>filteredHardware{}; std::array<bool,256>lastRemoved{};
 std::vector<uint64_t>inlinePreCalls; std::vector<Event>formalReads;
 uint64_t physicalBoundaries=0,inlineEntries=0,inlineExits=0,removedPayloadWrites=0;
 bool selectedCall()const{return !after&&op==0x20&&pc==removedCall&&word(pc+1)==functions[inlineFunction].first;}
 bool hardwareEqual(const Source&b)const{
  if(filteredHardware!=b.filteredHardware)return false;
  for(unsigned i=0;i<256;++i)if(memory[0x100+i]!=b.memory[0x100+i]&&(!lastRemoved[i]||b.lastRemoved[i]||b.memory[0x100+i]!=filteredHardware[i]))return false;
  return true;
 }''')
replace('void boundary(unsigned id,bool exit){const auto&f=functions[id];++sourceBoundaries;seen|=uint64_t(1)<<id;boundaries.push_back(id*2+exit);boundaries.push_back(cpu());for(auto[at,width]:f.params)for(unsigned j=0;j<width;++j){boundaries.push_back(memory[at+j]);++parameterBytes;}}', '''void boundary(unsigned id,bool exit,unsigned kind=0,unsigned callerSp=0){
 const auto&f=functions[id];++sourceBoundaries;seen|=uint64_t(1)<<id;
 if(kind==0){++physicalBoundaries;if(!after&&id==inlineFunction&&!returns.empty()&&returns.back().pc==removedCall+2&&returns.back().target==f.first){kind=1;callerSp=returns.back().sp;}}
 Cut cut{id,exit,unsigned(reg.a),unsigned(reg.x),unsigned(reg.y),unsigned(getP()),unsigned(reg.sp),kind,callerSp,{}};
 for(auto[at,width]:f.params)for(unsigned j=0;j<width;++j){cut.params.push_back(memory[at+j]);++parameterBytes;}
 boundaries.push_back(std::move(cut));
}''')
replace('bool observe(){\n', '''bool observe(){
  if(after&&reg.pc==inlineEntry){if(inlineActive)return false;inlineActive=true;inlineSp=reg.sp;++inlineEntries;inlinePreCalls.push_back(cpu());boundary(inlineFunction,false,2,inlineSp);}
  if(after&&reg.pc==inlineDone){if(!inlineActive||reg.sp!=inlineSp)return false;boundary(inlineFunction,true,2,inlineSp);inlineActive=false;++inlineExits;}
''')
replace('returns.clear();callSerial=keyIndex=peak=0;keys=input;', 'returns.clear();inlinePreCalls.clear();formalReads.clear();inlineActive=false;lastRemoved.fill(false);callSerial=keyIndex=peak=0;keys=input;')
replace('for(unsigned i=0;i<256;++i)hardware[i]=memory[0x100+i];', 'for(unsigned i=0;i<256;++i)filteredHardware[i]=hardware[i]=memory[0x100+i];')
replace('if(op==0x20){unsigned target=word(pc+1);', 'if(op==0x20){if(selectedCall())inlinePreCalls.push_back(cpu());unsigned target=word(pc+1);')
replace('if(!valid||oracleActive)return false;', 'if(!valid||oracleActive||inlineActive)return false;')
replace('if(audit&&privateScratch[at]){scratchReads.push_back({at,value});++scratchReadEvents;}return value;', '''if(audit&&privateScratch[at]){scratchReads.push_back({at,value});++scratchReadEvents;}
 if(audit)for(auto[base,width]:functions[inlineFunction].params)if(at>=base&&at<base+width){formalReads.push_back({at,value});break;}
 return value;''')
replace('normalized=0x10000000|(callSerial<<1)|byte;', 'normalized=value;')
replace('else valid=false;hardware[at-0x100]=normalized;++hwWrites;', '''else valid=false;hardware[at-0x100]=normalized;
    if(selectedCall()){lastRemoved[at-0x100]=true;++removedPayloadWrites;}
    else{lastRemoved[at-0x100]=false;filteredHardware[at-0x100]=value;}
    ++hwWrites;''')
replace('else writes.push_back({unsigned(at),normalized});','else if(!(at>=0x100&&at<0x200&&selectedCall()))writes.push_back({unsigned(at),normalized});')
needle=' std::vector<std::pair<unsigned,unsigned>>data;'
replace(needle, ''' if(!(plan>>a.removedCall>>a.inlineFunction>>a.inlineEntry>>a.inlineDone)||a.inlineFunction>=a.functions.size())return 4;
 b.removedCall=a.removedCall;b.inlineFunction=a.inlineFunction;b.inlineEntry=a.inlineEntry;b.inlineDone=a.inlineDone;b.after=true;
'''+needle)
replace('calls.push_back({target,priorSp});','if(!selectedCall())calls.push_back({target,priorSp});')
replace('a.scratchReads==b.scratchReads&&a.ioReads==b.ioReads&&a.calls==b.calls&&a.boundaries==b.boundaries&&a.hardware==b.hardware', 'a.scratchReads==b.scratchReads&&a.ioReads==b.ioReads&&a.formalReads==b.formalReads&&a.inlinePreCalls==b.inlinePreCalls&&a.calls==b.calls&&cutsEqual(a.boundaries,b.boundaries)&&a.hardwareEqual(b)')
replace('a.boundaries==b.boundaries,a.calls==b.calls,a.writes==b.writes,a.hardware==b.hardware', 'cutsEqual(a.boundaries,b.boundaries),a.inlinePreCalls==b.inlinePreCalls,a.writes==b.writes,a.hardwareEqual(b)')
replace(' std::printf("{\\"status', ''' if(a.realCalls!=b.realCalls+b.inlineEntries||b.inlineEntries!=b.inlineExits||a.removedPayloadWrites!=2*b.inlineEntries||b.removedPayloadWrites!=0||a.physicalBoundaries!=b.physicalBoundaries+2*b.inlineEntries)return 6;
 std::fprintf(stderr,"inline-proof entries=%llu exits=%llu removedReturnWrites=%llu physicalCuts=%llu/%llu actualJsrs=%llu/%llu\\n",(unsigned long long)b.inlineEntries,(unsigned long long)b.inlineExits,(unsigned long long)a.removedPayloadWrites,(unsigned long long)a.physicalBoundaries,(unsigned long long)b.physicalBoundaries,(unsigned long long)a.realCalls,(unsigned long long)b.realCalls);
 std::printf("{\\"status''')
a=raw.index('  if(!equal){std::fprintf');b=raw.index('\n  for(unsigned i=0;i<256',a)
raw=raw[:a]+r'''  if(!equal){std::fprintf(stderr,"failure mode=%s pair=%llu role=%u good=%u/%u pc=%04x/%04x CPU=%u ABI=%u preCalls=%u calls=%u writes=%u HWroles=%u typedReads=%u finalData=%u expected=%d actual=%u\n",mode.c_str(),(unsigned long long)pairs,role,x,y,a.reg.pc,b.reg.pc,a.cpu()==b.cpu(),cutsEqual(a.boundaries,b.boundaries),a.inlinePreCalls==b.inlinePreCalls,a.calls==b.calls,a.writes==b.writes,a.hardwareEqual(b),a.formalReads==b.formalReads,dataEqual,expected,unsigned(a.reg.a)|(unsigned(a.reg.x)<<8));return false;}'''+raw[b:]
(w/'native.cpp').write_text(raw)
cmd=['/usr/bin/clang++','-std=c++20','-O2','-Ithird_party/peddle',str(w/'native.cpp'),*[str(Path('third_party/peddle/Peddle')/p)for p in('Peddle.cpp','PeddleDebugger.cpp','PeddleDisassembler.cpp','StrWriter.cpp')],'-o',str(w/'native')];q=subprocess.run(cmd,capture_output=True,text=True);(w/'native-build.log').write_text(q.stdout+q.stderr);q.check_returncode()
images=json.load(open(w/'prototype/images.json'))['rows']
for row in images:
 name=row['name'];p=Path('build/opt-after/round250/native-'+name+'.plan').read_text();bind=json.load(open('build/opt-after/round250/binding-proof.json'))['rows'];old=next(r for r in bind if r['name']==name);gid=next(i for i,f in enumerate(old['full_ABI'])if f['name']=='glyphFilled')
 data=Path(row['before']).read_bytes();origin=int.from_bytes(data[:2],'little');target=old['full_ABI'][gid]['first'];indices=[i+origin-2 for i in range(2,len(data)-2)if data[i:i+3]==bytes([0x20,target&255,target>>8])];assert len(indices)==1 and indices[0]==row['inline_entry'];p+=f"{indices[0]} {gid} {row['inline_entry']} {row['inline_done']}\n";(w/('native-'+name+'.plan')).write_text(p)
(w/'native-build-evidence.json').write_text(json.dumps(dict(status='green',command=cmd,method='Actual pinned-Peddle native checker, explicit real vs inline source cuts with full AXYP/formals. Actual SP recorded separately; original selected-call SP=actual precallSP-2, inlineSP=actual precallSP, paired precall CPU/SP EXACT. Only actual validated selected JSR return writes removed from ordered HW relation. Filtered HW shadow never supplies CPU reads; actual original HW values/journal/own returns validated and final raw differences explained by last selected write only. All other raw HW/ordinary writes/remaining actual calls/typed formal reads/CPU endpoints compare. No machine-state substitution.',sha256={str(p):sha(p)for p in[Path(__file__),w/'native.cpp',w/'native',w/'native-build.log',Path('third_party/peddle/zeropage_peddle.cpp'),*[Path('third_party/peddle/Peddle')/p for p in('Peddle.cpp','PeddleExec_cpp.h','PeddleDebugger.cpp','PeddleDisassembler.cpp','StrWriter.cpp')]]}),indent=2)+'\n')
print('Actual-source inline/native SP/HW correspondence checker built',flush=True)
