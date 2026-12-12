#include "../../../third_party/peddle/zeropage_peddle.cpp"
#include <array>
#include <fstream>
#include <iostream>
#include <iterator>
#include <memory>
static void require(bool ok,const char*why){if(!ok){std::cerr<<why<<'\n';std::exit(5);}}
struct Read{unsigned address,value;bool operator==(const Read&)const=default;};
class Tiny:public ZeroPagePeddleMachine{
public:
 unsigned origin=0x2000,end=0,cell=0,device=0,deviceReads=0;bool capture=false;std::vector<Read>reads;
 Tiny(){reads.reserve(32);}
 uint8_t read(peddle::u16 address)override{
  unsigned value=memory[address];if(address==0xd020){value=device;device=0;++deviceReads;}
  if(capture&&(address==cell||address==cell+1||address<origin||address>=end))reads.push_back({address==cell?0x10000u:address==cell+1?0x10001u:unsigned(address),value});
  return value;
 }
 void write(peddle::u16,peddle::u8)override{require(false,"unexpected primitive memory write");}
};
struct Outcome{unsigned a,x,y,p,sp,pc;int64_t cycles;};
int main(int argc,char**argv){
 require(argc==2||argc==3,"expected plan [drop-device-read]");bool corrupt=argc==3;std::ifstream in(argv[1]);unsigned count;in>>count;require(count==33,"wrong families");std::array<std::unique_ptr<Tiny>,2>m{std::make_unique<Tiny>(),std::make_unique<Tiny>()};uint64_t total=0;
 for(unsigned f=0;f<count;++f){std::string name,path[2];unsigned kind,entry[2],cell[2],bytes,cycles;in>>name>>kind>>path[0]>>path[1]>>entry[0]>>entry[1]>>cell[0]>>cell[1]>>bytes>>cycles;require(bool(in),"bad plan");std::vector<uint8_t>images[2];
  if(corrupt&&kind!=30)continue;
  for(unsigned ph=0;ph<2;++ph){std::ifstream input(path[ph],std::ios::binary);images[ph]={std::istreambuf_iterator<char>(input),{}};require(images[ph].size()>2&&(images[ph][0]|unsigned(images[ph][1])<<8)==0x2000,"bad image");auto&t=*m[ph];t.end=0x2000+images[ph].size()-2;t.cell=cell[ph];std::memcpy(t.memory+0x2000,images[ph].data()+2,images[ph].size()-2);}
  require(images[0].size()-images[1].size()==bytes,"actual PRG saving mismatch");
  if(corrupt){require(m[1]->memory[entry[1]]==0xad&&m[1]->memory[entry[1]+1]==0x20&&m[1]->memory[entry[1]+2]==0xd0,"wrong volatile mutation site");for(unsigned k=0;k<3;++k)m[1]->memory[entry[1]+k]=0xea;}
  std::array<bool,4>spCoverage{};std::array<bool,256>statusCoverage{};uint64_t pairs=0;
  for(unsigned value=0;value<256;++value)for(unsigned flags=0;flags<256;++flags){
   unsigned mode=kind%9,x=(value*29+flags)&255,y=(value*13+flags+91)&255;if(kind<27&&mode==7)x=(value^flags)&2;
   unsigned s=((value>>6)^(flags>>4))&3,sp=std::array<unsigned,4>{0,0x7f,0xf7,0xff}[s];spCoverage[s]=true;statusCoverage[flags]=true;Outcome out[2];
   for(unsigned ph=0;ph<2;++ph){auto&t=*m[ph];t.capture=false;t.resetCpu();t.setPc(entry[ph]);t.reg.sp=sp;t.reg.a=value^flags;t.reg.x=x;t.reg.y=y;t.setP(flags);unsigned initial=t.getP();
    for(unsigned k=0;k<256;++k)t.memory[0x100+k]=uint8_t(k*73+value+flags*3);
    t.memory[0x100+uint8_t(sp+1)]=255;t.memory[0x100+uint8_t(sp+2)]=0xcd;t.memory[cell[ph]]=value;t.memory[cell[ph]+1]=value^0x80;t.memory[0xc100]=value;t.memory[0xc101]=value^0x80;t.memory[0x24]=value;
    t.memory[0xc1fd]=value;t.memory[0xc1fd+x]=value;t.memory[0xc1fd+y]=value;t.memory[0xfb]=0xfd;t.memory[0xfc]=0xc1;t.memory[0xfd]=0xfd;t.memory[0xfe]=0xc1;
    t.device=value^0xa5;t.deviceReads=0;t.reads.clear();t.capture=true;auto clock=t.clock;unsigned steps=0;while(t.reg.pc!=0xce00&&steps++<30)t.stepInstruction();require(t.reg.pc==0xce00,"primitive return");
    out[ph]={t.reg.a,t.reg.x,t.reg.y,t.getP(),t.reg.sp,t.reg.pc,t.clock-clock};unsigned wantA=kind<27&&mode==8?37:kind<27&&mode==3?value^0xa5:kind==31?value^0x80:value,wantX=kind==27?0:x,wantY=kind==28?255:y,wantP=(initial&~0x82u)|(wantA==0?2:wantA&0x80);
    if(kind==31)wantP&=~0x41u;if(kind==32)wantP&=~1u;
    require(t.reg.a==wantA&&t.reg.x==wantX&&t.reg.y==wantY&&t.getP()==wantP&&t.reg.sp==uint8_t(sp+2),"independent raw CPU/flag oracle");
   }
   require(out[0].a==out[1].a&&out[0].x==out[1].x&&out[0].y==out[1].y&&out[0].p==out[1].p&&out[0].sp==out[1].sp,"raw CPU mismatch");require(m[0]->reads==m[1]->reads&&m[0]->device==m[1]->device&&m[0]->deviceReads==m[1]->deviceReads,"ordered data reads mismatch");require(std::memcmp(m[0]->memory+0x100,m[1]->memory+0x100,256)==0,"hardware byte mismatch");require(out[0].cycles-out[1].cycles==cycles,"actual cycle saving mismatch");++pairs;
  }
  require(std::all_of(spCoverage.begin(),spCoverage.end(),[](bool b){return b;})&&std::all_of(statusCoverage.begin(),statusCoverage.end(),[](bool b){return b;}),"missing SP/status coverage");total+=pairs;std::cout<<name<<" "<<pairs<<" all-byte/all-status/raw CPU/full hardware/ordered data reads green\n"<<std::flush;
 }
 require(total==2162688,"total cases");std::cout<<"total "<<total<<'\n';
}
