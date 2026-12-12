#include "../../../third_party/peddle/zeropage_peddle.cpp"
#include <array>
#include <fstream>
#include <iostream>
#include <iterator>
#include <memory>
static void require(bool ok,const char*why){if(!ok){std::cerr<<why<<'\n';std::exit(5);}}
struct Access{unsigned address,value;bool write;bool operator==(const Access&)const=default;};
class Tiny:public ZeroPagePeddleMachine{
public:
 std::vector<Access>events,local;bool capture=false,old=false,active=false,dead=false;unsigned freeCell=0,saved=0,pc=0,sp=0,opcode=0;std::vector<unsigned>pushes,pops;
 bool pushing()const{return std::find(pushes.begin(),pushes.end(),pc)!=pushes.end();}
 bool popping()const{return std::find(pops.begin(),pops.end(),pc)!=pops.end();}
 Tiny(){events.reserve(16);local.reserve(4);}
 void begin(){pc=reg.pc;sp=reg.sp;opcode=memory[pc];local.clear();}
 uint8_t read(peddle::u16 address)override{
  unsigned value=memory[address];
  if(capture&&address>=0x100&&address<0x200){
   local.push_back({address,value,false});
   if(!(old&&(pushing()||popping()))){
    // RTS first reads its current (free) SP before popping two LIVE bytes.
    // Only that certified dummy read may see the eliminated temporary.
    if(address==0x100+freeCell&&dead){require(opcode==0x60&&address==0x100+sp&&local.size()==1,"live read of certified dead hardware cell");value=0;}
    events.push_back({address,value,false});
   }
  }
  return memory[address];
 }
 void write(peddle::u16 address,peddle::u8 value)override{
  require(address>=0x100&&address<0x200,"primitive wrote outside hardware page");memory[address]=value;
  if(capture){local.push_back({address,value,true});if(!(old&&(pushing()||popping()))){if(address==0x100+freeCell)dead=false;events.push_back({address,value,true});}}
 }
 void finish(){
  if(!old)return;
  if(pushing()){require(opcode==0x48&&!active&&sp==freeCell&&local.size()==1&&local[0]==Access{0x100+sp,unsigned(reg.a),true}&&reg.sp==uint8_t(sp-1),"uncertified push");saved=reg.a;active=true;dead=false;}
  if(popping()){require(opcode==0x68&&active&&sp==uint8_t(freeCell-1)&&reg.sp==freeCell&&reg.a==saved&&local.size()==1&&local[0]==Access{0x100+freeCell,saved,false},"uncertified pop");active=false;dead=true;}
 }
};
struct Outcome{unsigned a,x,y,p,sp,pc;int64_t cycles;};
int main(int argc,char**argv){
 require(argc==2||argc==3,"expected plan [extra-stack]");bool mutate=argc==3;std::ifstream plan(argv[1]);unsigned count;plan>>count;require(count==20,"wrong families");std::array<std::unique_ptr<Tiny>,2>m{std::make_unique<Tiny>(),std::make_unique<Tiny>()};uint64_t total=0;
 const std::array<unsigned,8>edges{0,1,2,4,8,0x40,0x80,255};
 for(unsigned f=0;f<count;++f){std::string name,path[2];unsigned kind,entry[2],cell[2],endpoint[2],bytes,cycles;plan>>name>>kind>>path[0]>>path[1]>>entry[0]>>entry[1]>>cell[0]>>cell[1]>>endpoint[0]>>endpoint[1]>>bytes>>cycles;require(bool(plan),"bad row");std::vector<uint8_t>image[2];
  for(unsigned ph=0;ph<2;++ph){std::ifstream in(path[ph],std::ios::binary);image[ph]={std::istreambuf_iterator<char>(in),{}};require(image[ph].size()>2&&(image[ph][0]|unsigned(image[ph][1])<<8)==0x2000,"bad image");std::memcpy(m[ph]->memory+0x2000,image[ph].data()+2,image[ph].size()-2);}
  require(image[0].size()==image[1].size()&&bytes==0,"byte delta");
  unsigned push=0,pop=0;
  for(unsigned p=entry[0];p<endpoint[0];){unsigned o=m[0]->memory[p],width=1;if(o==0x48){require(!push,"multiple pushes");push=p;}else if(o==0x68){require(push&&!pop,"unmatched pop");pop=p;}else if(o==0xad||o==0xae||o==0x6d||o==0xed||o==0x2d||o==0x0d||o==0x4d)width=3;else require(o==0xaa||o==0x8a||o==0x0a||o==0x4a||o==0x2a||o==0x6a,"unknown primitive opcode");p+=width;}
  require(push&&pop,"missing pair");if(mutate){require(m[1]->memory[endpoint[1]+2]==0xea,"missing padding");m[1]->memory[endpoint[1]+2]=0x08;m[1]->memory[endpoint[1]+3]=0x28;}
  uint64_t pairs=0;std::array<bool,4>spCoverage{};std::array<bool,256>statusCoverage{};
  auto check=[&](unsigned high,unsigned rhs,unsigned flags){
   Outcome end[2],final[2];unsigned index=((high>>6)^rhs^(flags>>4))&3,sp=std::array<unsigned,4>{0,0x7f,0xf7,0xff}[index],low=(high+3*rhs+flags)&255,y=(high+rhs+91)&255,x=(high^rhs^37)&255;spCoverage[index]=true;statusCoverage[flags]=true;
   for(unsigned ph=0;ph<2;++ph){auto&t=*m[ph];t.capture=false;t.resetCpu();t.setPc(entry[ph]);t.reg.sp=sp;t.reg.a=low;t.reg.x=x;t.reg.y=y;t.setP(flags);t.memory[cell[ph]]=low;t.memory[cell[ph]+1]=high;t.memory[cell[ph]+2]=rhs;
    for(unsigned j=0;j<256;++j)t.memory[0x100+j]=uint8_t(j*73+high+rhs*3);
    t.memory[0x100+uint8_t(sp+1)]=255;t.memory[0x100+uint8_t(sp+2)]=0xcd;t.old=ph==0;t.pushes={push};t.pops={pop};t.freeCell=sp;t.active=false;t.dead=ph!=0;t.events.clear();t.capture=true;auto start=t.clock;unsigned steps=0;bool reached=false;
    while(t.reg.pc!=0xce00&&steps++<40){if(t.reg.pc==endpoint[ph]){end[ph]={t.reg.a,t.reg.x,t.reg.y,t.getP(),t.reg.sp,t.reg.pc,t.clock-start};reached=true;}t.begin();t.stepInstruction();t.finish();}require(reached&&t.reg.pc==0xce00&&!t.active,"failed return or temporary lifetime");
    final[ph]={t.reg.a,t.reg.x,t.reg.y,t.getP(),t.reg.sp,t.reg.pc,t.clock-start};require(end[ph].sp==sp&&t.reg.sp==uint8_t(sp+2)&&t.reg.y==17,"stack/Y restoration");require((end[ph].p&0x82u)==(end[ph].a==0?2:end[ph].a&0x80),"independent restored A/NZ oracle");
    if(kind<18){require(end[ph].a==low,"saved low A");require(end[ph].y==(ph?low:y),"actual Y loan value");}else require(end[ph].y==y&&end[ph].x==x,"decimal refresh changed X/Y");
   }
   require(end[0].a==end[1].a&&end[0].x==end[1].x&&end[0].p==end[1].p&&end[0].sp==end[1].sp,"raw packet CPU mismatch");require(final[0].a==final[1].a&&final[0].x==final[1].x&&final[0].y==final[1].y&&final[0].p==final[1].p&&final[0].sp==final[1].sp,"final raw CPU mismatch");
   require(m[0]->events==m[1]->events,"uncertified hardware event mismatch");for(unsigned j=0;j<256;++j)if(j!=sp||!m[0]->dead||!m[1]->dead)require(m[0]->memory[0x100+j]==m[1]->memory[0x100+j],"active/uncertified hardware byte mismatch");require(final[0].cycles-final[1].cycles==cycles,"cycle saving mismatch");++pairs;
  };
  for(unsigned a=0;a<256;++a)for(unsigned b=0;b<256;++b)for(unsigned status:edges)check(a,b,status);
  for(unsigned status=0;status<256;++status){if(std::find(edges.begin(),edges.end(),status)!=edges.end())continue;for(unsigned a=0;a<256;++a)check(a,a^status,status);}
  require(pairs==587776&&std::all_of(spCoverage.begin(),spCoverage.end(),[](bool b){return b;})&&std::all_of(statusCoverage.begin(),statusCoverage.end(),[](bool b){return b;}),"missing grid coverage");total+=pairs;std::cout<<name<<" "<<pairs<<" full endpoint CPU/all256 statuses/four rotating SP contexts/lifetimes green\n"<<std::flush;
 }
 require(total==11755520,"total cases");std::cout<<"total "<<total<<'\n';
}
