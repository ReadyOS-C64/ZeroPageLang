"""Retain R265's checked raw CPU/read/write/JSR/RTS/provenance engine; no IO stubs."""
from pathlib import Path
import subprocess
w=Path('build/opt-after/round267');s=Path('build/opt-after/round265/native.cpp').read_text();s=s[:s.index('unsigned status(unsigned bits)')]
s=s.replace('struct Fn {unsigned pc[2],result;', 'struct Fn {unsigned pc[2],fp,sp;')
start=s.index('struct Plan {');end=s.index('\nclass Machine:',start);s=s[:start]+'''struct Marker {unsigned pc[2],id,byte,reg;};
struct Link {unsigned id,pc,length,address,value;};
struct Plan {unsigned base,end,zpSP,zpFP,main,benchmark,outputs;std::vector<Ins>instructions;std::vector<Fn>functions;std::vector<Data>objects;std::vector<Marker>markers;std::vector<Link>links;std::array<std::array<int,65536>,2>instruction{},data{};};'''+s[end:]
s=s.replace(',keyIndex=0','').replace(',oracleActive=false','');s=s.replace('std::vector<unsigned>keys,expectedReads;', 'std::vector<unsigned>expectedReads;')
start=s.index(' std::array<unsigned char,9>savedBoard{};');end=s.index(' uint64_t realCalls=',start);s=s[:start]+s[end:];s=s.replace(',seen=0,boards=0',',seen=0')
start=s.index(' void resetRun(');end=s.index(' unsigned identity(',start);s=s[:start]+''' void resetRun(const std::array<unsigned,4>&inputs,unsigned flags,unsigned sp){
  audit=false;std::memcpy(memory,initial.data(),65536);resetCpu();clock=0;valid=true;returns.clear();last.fill({});serial=peak=0;initialSP=sp;pc=op=0;
  for(unsigned i=0;i<4;++i)memory[0xc100+i]=inputs[i];
  const auto&f=p->functions[p->main];memory[0x3000]=0x20;memory[0x3001]=f.pc[phase];memory[0x3002]=f.pc[phase]>>8;memory[0x3003]=0x60;
  memory[0x100+((sp+1)&255)]=0xff;memory[0x100+((sp+2)&255)]=0xcd;
  reg.a=flags^0x56;reg.x=0x9b;reg.y=flags^0xa7;reg.sp=sp;setP(flags);setPc(0x3000);returns.push_back({0xcdff,(sp+2)&255,0,0});
 }
'''+s[end:]
s=s.replace('||at==0xffe4||at==0xffe7','')
start=s.index(' void beginBoard(){');end=s.index(' bool step(){',start);s=s[:start]+s[end:]
s=s.replace('  if(pc==p->functions[p->roles[1]].pc[phase])beginBoard();\n','')
start=s.index('if(owner(pc)==p->roles[1]){');end=s.index('\n  if(reg.pc!=0xce00)',start);s=s[:start]+'}\n'+s[end:]
start=s.index(' peddle::u8 read(');end=s.index('  if(audit){if(at>=0xd000)',start);s=s[:start]+''' peddle::u8 read(peddle::u16 at)override{unsigned value=ZeroPagePeddleMachine::read(at);
'''+s[end:]
s=s.replace('reads.push_back({canonical(at),value,0,0,0});', 'for(const auto&link:p->links)if(at==link.address)valid=false;reads.push_back({canonical(at),value,0,0,0});')
start=s.index('   if(oracleActive&&');end=s.index('\n  }ZeroPage',start);s=s[:start]+s[end:]
(w/'native-base.cpp').write_text(s)
s=s.replace('unsigned identity(unsigned at)const{','unsigned identity(unsigned at)const{if(!phase)for(const auto&link:p->links)if(at==link.pc)return 1+link.id;')
s=s.replace('unsigned target=word(pc+1);if(!identity(target))return false;', 'unsigned target=word(pc+1);bool known=false;for(const auto&f:p->functions)if(target==f.pc[phase])known=true;if(!known)return false;')
s += (w/'native-main.cpp').read_text()
s=s.replace('return false;','return report(__LINE__);').replace('struct Ins {','bool report(unsigned line){std::fprintf(stderr,"native validation failed at line%u\\n",line);return false;}\nstruct Ins {')
(w/'native.cpp').write_text(s)
cmd=['/usr/bin/clang++','-std=c++20','-O2','-Ithird_party/peddle',str(w/'native.cpp'),*[str(Path('third_party/peddle/Peddle')/n)for n in ['Peddle.cpp','PeddleDebugger.cpp','PeddleDisassembler.cpp','StrWriter.cpp']],'-o',str(w/'native-compare')];p=subprocess.run(cmd,capture_output=True,text=True);(w/'native-build.log').write_text(p.stdout+p.stderr);p.check_returncode();print('Built actual link/read/CPU/provenance checker',flush=True)
