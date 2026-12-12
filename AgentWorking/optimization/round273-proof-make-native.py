from pathlib import Path
import subprocess
w=Path('build/opt-after/round273');s=Path('build/opt-after/round271/native.cpp').read_text();s=s.replace('struct Inline{unsigned call,oldjoin,newentry,newjoin,slow[2],oldret[2],newret[2];};','struct Removal{unsigned pc,nextAfter,opcode;};').replace('struct Plan {Inline in;','struct Plan {std::vector<Removal>removals;')
a=s.index(' if(!(plan>>p.in.call');b=s.index(' Machine a,b;',a);s=s[:a]+''' if(!(plan>>n))return 4;for(unsigned i=0;i<n;++i){Removal r;if(!(plan>>r.pc>>r.nextAfter>>r.opcode)||(r.opcode!=0x18&&r.opcode!=0x38&&r.opcode!=0xb8))return 4;p.removals.push_back(r);}
'''+s[b:]
a=s.index('  auto registers=');b=s.index('  while(count++',a);s=s[:a]+'''  auto pairedPosition=[&](){if(a.identity(a.reg.pc)==b.identity(b.reg.pc))return true;for(const auto&r:p.removals)if(a.reg.pc==r.pc&&b.reg.pc==r.nextAfter)return true;return false;};
'''+s[b:]
a=s.index('   if(a.reg.pc==p.in.call){');b=s.index('   if(!equal()',a);s=s[:a]+'''   bool removed=false;
   for(const auto&r:p.removals)if(a.reg.pc==r.pc){
    // Execute the actual old instruction. It must ALREADY have its exact raw
    // flag result; no pending masks, liveness allowances or CPU repair exist.
    unsigned mask=r.opcode==0xb8?0x40:1,value=r.opcode==0x38?1:0;
    auto before=a.cpu();auto depth=a.returns.size();
    if(b.reg.pc!=r.nextAfter||before!=b.cpu()||a.memory[a.reg.pc]!=r.opcode||(a.getP()&mask)!=value){std::fprintf(stderr,"nonidentity removed flag pc%04x raw equality%u\\n",a.reg.pc,a.cpu()==b.cpu());return report(__LINE__);}
    if(!a.step()||a.cpu()!=before||a.cpu()!=b.cpu()||a.reg.pc!=r.pc+1||a.returns.size()!=depth||!a.reads.empty()||!a.writes.empty()||!a.io.empty()||!equal())return report(__LINE__);
    ++binaryInlines;removed=true;break;
   }
   if(removed)continue;
'''+s[b:]
s=s.replace('!(equal()||(a.reg.pc==p.in.call&&b.reg.pc==p.in.newentry&&a.cpu()==b.cpu()))','!(a.cpu()==b.cpu()&&pairedPosition())').replace('binary_inlines','exact_flag_definitions');assert 'p.in.'not in s
(w/'native.cpp').write_text(s);cmd=['/usr/bin/clang++','-std=c++20','-O2','-Ithird_party/peddle',str(w/'native.cpp'),*[str(Path('third_party/peddle/Peddle')/n)for n in['Peddle.cpp','PeddleDebugger.cpp','PeddleDisassembler.cpp','StrWriter.cpp']],'-o',str(w/'native')];q=subprocess.run(cmd,capture_output=True,text=True);(w/'native-build.log').write_text(q.stdout+q.stderr);q.check_returncode();print('Exact-state native checker built',flush=True)
