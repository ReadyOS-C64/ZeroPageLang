"""Actual raw CPU/bus/source/provenance checker with scoped moved-X tracking."""
from pathlib import Path
import subprocess
w=Path('build/opt-after/round270');s=Path('build/opt-after/round266/native.cpp').read_text().replace('struct Plan {std::vector<Packet>packets;','struct Marker{unsigned pc[2],reg;};\nstruct Plan {unsigned xkillEntry[2];std::vector<Marker>markers;std::vector<Packet>packets;');s=s.replace('if(!(plan>>n)||n!=2)return 4;','if(!(plan>>n)||n!=1)return 4;');needle=' Machine a,b;a.phase=0;';s=s.replace(needle,''' if(!(plan>>p.xkillEntry[0]>>p.xkillEntry[1]))return 4;
 if(!(plan>>n))return 4;for(unsigned i=0;i<n;++i){Marker m;if(!(plan>>m.pc[0]>>m.pc[1]>>m.reg)||m.reg>3)return 4;p.markers.push_back(m);}
'''+needle,1);s=s.replace('bool pending=false;','uint64_t pending=0;std::vector<bool>early(p.packets.size(),false);',1);start=s.index('   bool moved;');end=s.index('   if(main&&a.reg.pc==0xffe4',start);s=s[:start]+'''   constexpr uint64_t xbits=uint64_t(255)<<8,nzbits=uint64_t(0x82)<<24;
   bool moved;do{moved=false;for(unsigned phase=0;phase<2;++phase)for(unsigned i=0;i<p.packets.size();++i){const auto&packet=p.packets[i];Machine&m=phase?b:a;unsigned load=phase?packet.newLoad:packet.oldLoad,store=phase?packet.newStore:packet.oldStore;if(m.reg.pc!=load)continue;
    unsigned value=m.memory[packet.source];uint64_t before=m.cpu();
    if(m.memory[load]!=0xae||m.word(load+1)!=packet.source||store!=load+3||m.memory[store]!=0x8e||m.word(store+1)!=packet.target)return false;
    if(phase){if(a.memory[packet.source]!=value)return false;cached[i]=value;early[i]=true;++publications[i];++hoistedPackets;}
    else{if(!publications[i]||cached[i]!=value||b.memory[packet.target]!=value)return false;early[i]=false;++repeatedPackets;}
    unsigned flags=(m.getP()&0x7d)|(value?0:2)|(value&0x80);uint64_t expected=(before&~(xbits|(uint64_t(255)<<24)))|(uint64_t(value)<<8)|(uint64_t(flags)<<24);
    if(!m.step()||m.reg.pc!=store||m.cpu()!=expected||m.reads!=std::vector<Event>{{m.canonical(packet.source),value,0,0,0}}||!m.writes.empty()||!m.io.empty())return false;
    before=m.cpu();if(!m.step()||m.reg.pc!=store+3||m.cpu()!=before||!m.reads.empty()||m.writes!=std::vector<Event>{{m.canonical(packet.target),value,0,0,0}}||!m.io.empty()||m.memory[packet.target]!=value)return false;
    pending|=xbits|nzbits;moved=true;
   }}while(moved);
   if(a.identity(a.reg.pc)!=b.identity(b.reg.pc)||((a.cpu()^b.cpu())&~pending)||a.memory[a.reg.pc]!=b.memory[b.reg.pc])return false;
   for(const auto&m:p.markers)if(a.reg.pc==m.pc[0]){if(b.reg.pc!=m.pc[1])return false;uint64_t observed=m.reg==0?255:m.reg==1?xbits:m.reg==2?uint64_t(255)<<16:uint64_t(1)<<24;if((pending&observed)||((a.cpu()^b.cpu())&observed))return false;}
   // The only transient inequality comes from an individually validated
   // original moved LDX/STX. Each real retained instruction must neither read
   // that still-pending X/NZ nor expose it. Resolve a bit only at an actual
   // common overwrite. No global mask or register/flag/memory repair.
   uint64_t killed=0;unsigned opcode=a.memory[a.reg.pc];
   if(pending){
    bool known=false;switch(opcode){
     case 0xa9:case 0xad:case 0xa5:case 0xc9:case 0xcd:case 0x69:case 0x6d:case 0xe9:case 0xed:case 0xa0:case 0xac:case 0x29:case 0x09:case 0x49:killed=nzbits;known=true;break;
     case 0xa2:case 0xae:case 0xa6:case 0xaa:case 0xba:killed=xbits|nzbits;known=true;break;
     case 0x85:case 0x8d:case 0x18:case 0x38:case 0x4c:case 0x90:case 0xb0:known=true;break;
     case 0xd0:case 0xf0:case 0x10:case 0x30:known=(pending&nzbits)==0;break;
     case 0x20:{unsigned target=a.word(a.reg.pc+1);known=target==p.xkillEntry[0]&&b.word(b.reg.pc+1)==p.xkillEntry[1];break;}
     default:break;
    }
    if(!known)return false;
   }
'''+s[end:];s=s.replace('!x||!y||a.cpu()!=b.cpu()||(a.identity', '!x||!y||((a.cpu()^b.cpu())&~(pending&~killed))||(a.identity',1);s=s.replace('   pending=false;\n   ++steps;','   pending&=~killed;\n   ++steps;',1);s=s.replace('   pending&=~killed;', '   for(unsigned i=0;i<p.packets.size();++i)if(early[i])for(Machine*m:{&a,&b}){unsigned target=m->canonical(p.packets[i].target);for(const auto&e:m->reads)if(e.at==target){std::fprintf(stderr,"unlicensed early scratch read with raw CPU equality %u\\n",a.cpu()==b.cpu());return false;}for(const auto&e:m->writes)if(e.at==target)return false;}\n   pending&=~killed;');s=s.replace('if(count>=10000000||a.oracleActive', 'if(pending||count>=10000000||a.oracleActive',1);s=s.replace(' if(mode=="cell"){', ' if(mode=="adverse-early"){if(!check(7,{0x400,0xd800,0,255,255},0x24,241,false,{}))return 5;}else if(mode=="cell"){')
s=s.replace('if(a.memory[at]==b.memory[at])continue;const auto&x=a.last[at-0x100];const auto&y=b.last[at-0x100];if(x.kind!=1', 'const auto&x=a.last[at-0x100];const auto&y=b.last[at-0x100];if(x.kind==0&&y.kind==0){if(a.memory[at]!=b.memory[at])return false;continue;}if(x.kind!=1')
s=s.replace('++hardwareDifferences;}','hardwareDifferences+=a.memory[at]!=b.memory[at];}')
s=s.replace('return false;','return report(__LINE__);').replace('struct Ins {','bool report(unsigned line){std::fprintf(stderr,"native failure line%u\\n",line);return false;}\nstruct Ins {');(w/'native.cpp').write_text(s);cmd=['/usr/bin/clang++','-std=c++20','-O2','-Ithird_party/peddle',str(w/'native.cpp'),*[str(Path('third_party/peddle/Peddle')/n)for n in ['Peddle.cpp','PeddleDebugger.cpp','PeddleDisassembler.cpp','StrWriter.cpp']],'-o',str(w/'native')];p=subprocess.run(cmd,capture_output=True,text=True);(w/'native-build.log').write_text(p.stdout+p.stderr);p.check_returncode();print('built actual moved-X/native/source/provenance checker',flush=True)
