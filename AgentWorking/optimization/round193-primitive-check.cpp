#include "../../../third_party/peddle/zeropage_peddle.cpp"
#include <array>
#include <fstream>
#include <iostream>
#include <iterator>
#include <memory>
#include <string>
struct Access {unsigned address,value;bool write;bool operator==(const Access&)const=default;};
static void require(bool ok,const char*why){if(!ok){std::cerr<<why<<'\n';std::exit(5);}}
class Tiny:public ZeroPagePeddleMachine {
public:
 std::vector<Access>hardware;bool capture=false;
 Tiny(){hardware.reserve(16);}
 uint8_t read(peddle::u16 address)override{auto value=memory[address];if(capture&&address>=0x100&&address<0x200)hardware.push_back({address,value,false});return value;}
 void write(peddle::u16 address,peddle::u8 value)override{require(address>=0x100&&address<0x200,"primitive wrote outside hardware page");memory[address]=value;if(capture)hardware.push_back({address,value,true});}
};
struct Program {std::string name;unsigned kind,entry[2],cell[2],literal[2],bytes,cycles;std::vector<uint8_t>image[2];};
struct Outcome {unsigned a,x,y,p,sp,pc;int64_t cycles;};
int main(int argc,char**argv){
 require(argc==2,"expected primitive plan");std::ifstream plan(argv[1]);unsigned count;plan>>count;require(count==7,"wrong primitive families");std::array<std::unique_ptr<Tiny>,2>machines{std::make_unique<Tiny>(),std::make_unique<Tiny>()};uint64_t total=0;
 const std::array<unsigned,8>edgeFlags{0,1,2,4,8,0x40,0x80,255};const std::array<unsigned,4>stackPointers{0,0x7f,0xf7,0xff};
 for(unsigned f=0;f<count;++f){Program p;std::string paths[2];plan>>p.name>>p.kind>>paths[0]>>paths[1]>>p.entry[0]>>p.entry[1]>>p.cell[0]>>p.cell[1]>>p.literal[0]>>p.literal[1]>>p.bytes>>p.cycles;require(bool(plan),"bad primitive row");
  for(unsigned phase=0;phase<2;++phase){std::ifstream in(paths[phase],std::ios::binary);p.image[phase]=std::vector<uint8_t>((std::istreambuf_iterator<char>(in)),{});require(p.image[phase].size()>2,"missing image");unsigned origin=p.image[phase][0]|unsigned(p.image[phase][1])<<8;require(origin==0x2000,"wrong primitive origin");std::memcpy(machines[phase]->memory+origin,p.image[phase].data()+2,p.image[phase].size()-2);for(unsigned i=0;i<256;++i)machines[phase]->memory[0x100+i]=uint8_t(i*73+f*17);}
  require(p.image[0].size()-p.image[1].size()==p.bytes,"wrong actual byte saving");uint64_t pairs=0;std::array<bool,4>spCoverage{};std::array<bool,256>flagCoverage{};
  auto check=[&](unsigned value,unsigned other,unsigned flags){
   Outcome out[2];unsigned spIndex=((value>>6)^(flags>>4)^other)&3,sp=stackPointers[spIndex];spCoverage[spIndex]=true;flagCoverage[flags]=true;
   bool copyPop=p.kind==2||p.kind==3||p.kind==6;unsigned popped=copyPop?other:value;
   for(unsigned phase=0;phase<2;++phase){auto&m=*machines[phase];m.capture=false;m.resetCpu();m.setPc(p.entry[phase]);m.reg.sp=sp;m.reg.a=uint8_t(value^flags);m.reg.x=uint8_t(other+3*value+flags);m.reg.y=uint8_t(value+flags+0x5a);m.setP(flags);unsigned initial=m.getP();m.memory[p.cell[phase]]=value;m.memory[p.cell[phase]+1]=other;
    if(p.literal[phase])m.memory[p.literal[phase]+1]=value;
    if(copyPop)m.memory[0x100+uint8_t(sp+1)]=popped;
    unsigned ret=copyPop?2:1;m.memory[0x100+uint8_t(sp+ret)]=255;m.memory[0x100+uint8_t(sp+ret+1)]=0xcd;
    m.hardware.clear();m.capture=true;auto clock=m.clock;unsigned steps=0;
    while(m.reg.pc!=0xce00&&steps++<30)m.stepInstruction();require(m.reg.pc==0xce00,"primitive did not return");
    out[phase]={m.reg.a,m.reg.x,m.reg.y,m.getP(),m.reg.sp,m.reg.pc,m.clock-clock};
    unsigned wantA=p.kind==0?0:p.kind==1?255:popped;unsigned wantX=p.kind==2?value:p.kind==4?0:p.kind==5?255:uint8_t(other+3*value+flags);unsigned wantY=p.kind==3?value:uint8_t(value+flags+0x5a);unsigned wantP=(initial&~0x82u)|(wantA==0?2:wantA&0x80);
    require(out[phase].a==wantA&&out[phase].x==wantX&&out[phase].y==wantY&&out[phase].p==wantP,"independent byte/flag oracle failed");require(out[phase].sp==uint8_t(sp+(copyPop?3:2)),"stack restoration failed");
   }
   require(out[0].a==out[1].a&&out[0].x==out[1].x&&out[0].y==out[1].y&&out[0].p==out[1].p&&out[0].sp==out[1].sp&&out[0].pc==out[1].pc,"raw CPU mismatch");require(out[0].cycles-out[1].cycles==p.cycles,"actual primitive cycle saving mismatch");require(machines[0]->hardware==machines[1]->hardware,"ordered hardware bus mismatch");require(std::memcmp(machines[0]->memory+0x100,machines[1]->memory+0x100,256)==0,"hardware page mismatch");++pairs;
  };
  if(p.kind==0||p.kind==1||p.kind==6){for(unsigned v=0;v<256;++v)for(unsigned status=0;status<256;++status)check(v,p.kind==6?v:v^status,status);}
  else {for(unsigned v=0;v<256;++v)for(unsigned other=0;other<256;++other)for(auto status:edgeFlags)check(v,other,status);for(unsigned status=0;status<256;++status){if(std::find(edgeFlags.begin(),edgeFlags.end(),status)!=edgeFlags.end())continue;for(unsigned v=0;v<256;++v)check(v,v^status,status);}}
  require(std::all_of(spCoverage.begin(),spCoverage.end(),[](bool b){return b;})&&std::all_of(flagCoverage.begin(),flagCoverage.end(),[](bool b){return b;}),"missing status/SP domain");total+=pairs;std::cout<<p.name<<" "<<pairs<<" all256 statuses/fourSP contexts/raw CPU/independent byte oracle/full hardware events green\n"<<std::flush;
 }
 require(total==2547712,"wrong primitive total");std::cout<<"total "<<total<<'\n';
}
