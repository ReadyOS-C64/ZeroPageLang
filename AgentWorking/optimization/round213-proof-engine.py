from pathlib import Path
source=Path('build/opt-after/round211/proof/compare.cpp').read_text()
def replace(a,b):
 global source
 assert a in source,a
 source=source.replace(a,b)
replace('else{if(m.tag==2)', 'else{if(m.tag==11)++rawChecks;if(m.tag==2)')
replace('unsigned origin=0,', 'std::map<unsigned,unsigned>dropPushes,dropPops;bool dropActive=false;unsigned savedDropA=0,savedDropSp=0,savedDropGroup=0;uint64_t droppedPairs=0;\n unsigned origin=0,')
replace('returns.fill({});events.clear();','dropActive=false;returns.fill({});events.clear();')
replace('unsigned flags=getP();stepInstruction();incoming=0;', '''
   if(dropPushes.count(ip)){if(op!=0x48||dropActive)return false;dropActive=true;savedDropA=reg.a;savedDropSp=reg.sp;savedDropGroup=dropPushes[ip];}
   if(dropPops.count(ip)){if(op!=0x68||!dropActive||dropPops[ip]!=savedDropGroup||reg.sp!=((savedDropSp-1)&255)||memory[0x100+savedDropSp]!=savedDropA)return false;}
   unsigned flags=getP();stepInstruction();
   if(dropPushes.count(ip)&&reg.sp!=((savedDropSp-1)&255))return false;
   if(dropPops.count(ip)){if(reg.a!=savedDropA||reg.sp!=savedDropSp)return false;dropActive=false;++droppedPairs;}
   incoming=0;''')
replace('if(!valid||reg.pc!=0xce00||reg.sp!=initialSp+2)', 'if(!valid||dropActive||reg.pc!=0xce00||reg.sp!=initialSp+2)')
old='if(a>=0x100&&a<0x200){auto t=returns[a-0x100];if(t.identity&&v!=t.value)valid=false;events.push_back({6,a,0,t.identity?uint64_t(256+t.identity):uint64_t(v)});}'
new='''if(a>=0x100&&a<0x200){
   if(dropPops.count(ip)&&dropActive){if(a<0x100+isp||a>0x100+isp+1)valid=false;}
   else if((op==0x60||op==0x20)&&a==0x100+isp){events.push_back({20,a,0,0});} // Explicit NMOS JSR/RTS free-slot idle access, not consumed return data.
   else{auto t=returns[a-0x100];if(t.identity&&v!=t.value)valid=false;events.push_back({6,a,0,t.identity?uint64_t(256+t.identity):uint64_t(v)});}
  }'''
replace(old,new)
needle='if(a>=0x100&&a<0x200){Return t{};'
replace(needle,'''if(a>=0x100&&a<0x200&&dropPushes.count(ip)){
   if(op!=0x48||!dropActive||a!=0x100+savedDropSp||v!=savedDropA)valid=false;returns[a-0x100]={};
  }
  else '''+needle)
replace('uint64_t cyclesA=0,cyclesB=0,events=0;', '''unsigned nDrop;if(!(in>>nDrop))return 4;for(unsigned i=0;i<nDrop;++i){unsigned push,pop,group;if(!(in>>push>>pop>>group))return 4;a.dropPushes[push]=group;a.dropPops[pop]=group;}
 uint64_t cyclesA=0,cyclesB=0,events=0;''')
old='if(addr>=0x100&&addr<0x200){auto x=a.returns[addr-0x100],y=b.returns[addr-0x100];'
replace(old,'if(addr>=0x100&&addr<0x200){if(addr<=0x100+a.initialSp)continue;auto x=a.returns[addr-0x100],y=b.returns[addr-0x100];')
replace('"pointer_cells\\\":%u,','"pointer_cells\\\":%u,') if False else None
Path('build/opt-after/round213/proof/compare.cpp').write_text(source)
