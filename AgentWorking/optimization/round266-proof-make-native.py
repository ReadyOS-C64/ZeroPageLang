from pathlib import Path
import subprocess
w=Path('build/opt-after/round266');s=Path('build/opt-after/round265/native.cpp').read_text()
s=s.replace('struct Plan {','struct Packet {unsigned oldLoad,oldStore,newLoad,newStore,source,target;};\nstruct Plan {std::vector<Packet>packets;').replace('std::array<unsigned,7>roles','std::array<unsigned,8>roles')
needle=' Machine a,b;a.phase=0;';at=s.index(needle);s=s[:at]+''' if(!(plan>>n)||n!=2)return 4;for(unsigned i=0;i<n;++i){Packet packet;if(!(plan>>packet.oldLoad>>packet.oldStore>>packet.newLoad>>packet.newStore>>packet.source>>packet.target))return 4;p.packets.push_back(packet);}
'''+s[at:]
s=s.replace('uint64_t pairs=0,steps=0,', 'uint64_t hoistedPackets=0,repeatedPackets=0,pairs=0,steps=0,')
s=s.replace('  a.resetRun(p.roles[role]', '  std::vector<unsigned>cached(p.packets.size()),publications(p.packets.size());bool pending=false;\n  a.resetRun(p.roles[role]')
needle='  while(count++<10000000){if(a.identity';s=s.replace(needle,'''  while(count++<10000000){
   bool moved;do{moved=false;for(unsigned phase=0;phase<2;++phase)for(unsigned i=0;i<p.packets.size();++i){const auto&packet=p.packets[i];Machine&m=phase?b:a;unsigned load=phase?packet.newLoad:packet.oldLoad,store=phase?packet.newStore:packet.oldStore;if(m.reg.pc!=load)continue;
    unsigned value=m.memory[packet.source];uint64_t before=m.cpu();constexpr uint64_t dead=uint64_t(255)|(uint64_t(0x82)<<24);
    if(m.memory[load]!=0xad||m.word(load+1)!=packet.source||store!=load+3||m.memory[store]!=0x8d||m.word(store+1)!=packet.target)return false;
    if(phase){if(a.memory[packet.source]!=value)return false;cached[i]=value;++publications[i];++hoistedPackets;}
    else{if(!publications[i]||cached[i]!=value||b.memory[packet.target]!=value)return false;++repeatedPackets;}
    if(!m.step()||m.reg.pc!=store||m.reg.a!=value||((before^m.cpu())&~dead)||m.reads!=std::vector<Event>{{m.canonical(packet.source),value,0,0,0}}||!m.writes.empty()||!m.io.empty())return false;
    before=m.cpu();if(!m.step()||m.reg.pc!=store+3||m.cpu()!=before||!m.reads.empty()||m.writes!=std::vector<Event>{{m.canonical(packet.target),value,0,0,0}}||!m.io.empty()||m.memory[packet.target]!=value)return false;
    pending=true;moved=true;
   }}while(moved);
   // Only A/NZ can differ after the individually checked moved LDA/STA.
   // Both real CPUs must next execute the same actual pure LDA that kills
   // those outputs. No register/flag/memory repair or comparison shadow.
   if(pending){constexpr uint64_t dead=uint64_t(255)|(uint64_t(0x82)<<24);unsigned opcode=a.memory[a.reg.pc];if((opcode!=0xad&&opcode!=0xa9)||((a.cpu()^b.cpu())&~dead))return false;}
   if(a.identity''')
s=s.replace('a.cpu()!=b.cpu()||a.memory[a.reg.pc]', '(!pending&&a.cpu()!=b.cpu())||a.memory[a.reg.pc]',1)
start=s.index('   for(unsigned pad=0;pad<16;++pad){int delta=0;switch(a.op)');end=s.index('   ++steps;',start);s=s[:start]+'   pending=false;\n'+s[end:]
start=s.index('for(unsigned pad=0;pad<16;++pad){predictions[pad]+=casePredictions[pad];');end=s.index('int64_t delta=int64_t(cb)',start);s=s[:start]+s[end:]
start=s.index(' for(unsigned pad=0;pad<16;++pad)std::fprintf(stderr,');end=s.index(' std::printf(',start);s=s[:start]+''' std::fprintf(stderr,"actual moved packet events hoisted%llu repeated%llu\\n",(unsigned long long)hoistedPackets,(unsigned long long)repeatedPackets);
'''+s[end:]
start=s.index('  // The normal glyphFilled entry is actually absent');end=s.index('  for(unsigned cell=0;cell<256;++cell)for(unsigned selected=0;selected<2;++selected)if(!check(4',start);s=s[:start]+'''  for(unsigned cell=0;cell<256;++cell)for(unsigned selected=0;selected<2;++selected)for(unsigned pixel=0;pixel<256;++pixel){int expected=cell==0?selected:cell==1?(pixel==0||pixel==2||pixel==4||pixel==6||pixel==8):pixel!=4;if(!check(3,{cell,selected,pixel},status((cell+pixel)&63),241,false,{},expected))return 5;}
'''+s[end:]
s=s.replace('bool x=a.step(),y=b.step();', 'auto moveNext=[&](){for(const auto&packet:p.packets)if(a.reg.pc==packet.oldLoad||b.reg.pc==packet.newLoad)return true;return false;};\n   bool x=a.step(),y=b.step();')
s=s.replace('!x||!y||a.cpu()!=b.cpu()||a.identity(a.reg.pc)!=b.identity(b.reg.pc)||', '!x||!y||a.cpu()!=b.cpu()||(a.identity(a.reg.pc)!=b.identity(b.reg.pc)&&!moveNext())||')
s=s.replace('if(mode=="renderer"){', 'if(mode=="cell"){\n  constexpr unsigned fsps[]={0,127,249,253};\n  for(unsigned cell=0;cell<256;++cell)for(unsigned bits=0;bits<64;++bits)for(unsigned sp:fsps){unsigned index=(cell*17+bits)&255,cursor=(cell+bits*3)&255;if(!check(7,{0x400,0xd800,cell,index,cursor},status(bits),sp,false,{}))return 5;}\n  for(unsigned cell:{0u,1u,2u,255u})for(unsigned index=0;index<256;++index)for(unsigned selected=0;selected<2;++selected)for(unsigned d=0;d<2;++d)for(unsigned sp:fsps)if(!check(7,{0x400,0xd800,cell,index,selected?index:((index+1)&255)},status((index&55)|(d?8:0)),sp,false,{}))return 5;\n }else if(mode=="renderer"){')
(w/'native.cpp').write_text(s)
cmd=['/usr/bin/clang++','-std=c++20','-O2','-Ithird_party/peddle',str(w/'native.cpp'),*[str(Path('third_party/peddle/Peddle')/n)for n in ['Peddle.cpp','PeddleDebugger.cpp','PeddleDisassembler.cpp','StrWriter.cpp']],'-o',str(w/'native')]
p=subprocess.run(cmd,capture_output=True,text=True);(w/'native-build.log').write_text(p.stdout+p.stderr);p.check_returncode();print('built complete actual-image checker with exact moved packet event checks',flush=True)
for name in ['original','idiomatic']:
 cmd=[str(w/'native'),str(w/f'{name}-before.prg'),str(w/f'{name}-after.prg'),str(w/f'{name}.plan'),'renderer']
 with (w/f'native-{name}-renderer.log').open('w')as log:p=subprocess.run(cmd,stdout=log,stderr=log)
 p.check_returncode();print(name,'renderer green',flush=True)
