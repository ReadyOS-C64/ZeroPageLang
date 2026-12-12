#include "../../../third_party/peddle/zeropage_peddle.cpp"
#include <array>
#include <fstream>
#include <iostream>
#include <iterator>
#include <memory>
static void require(bool ok,const char*why){if(!ok){std::cerr<<why<<'\n';std::exit(5);}}
struct Event{unsigned address,value;bool write;bool operator==(const Event&)const=default;};
class Tiny:public ZeroPagePeddleMachine{public:
 unsigned origin=0x2000,end=0,cell=0,device=0,deviceReads=0;bool capture=false;std::vector<Event>events;
 uint8_t read(peddle::u16 address)override{unsigned value=memory[address];if(address==0xd020){value=device;device=0;++deviceReads;}if(capture&&(address==cell||address==cell+1||address<origin||address>=end))events.push_back({address==cell?0x10000u:address==cell+1?0x10001u:unsigned(address),value,false});return value;}
 void write(peddle::u16 address,peddle::u8 value)override{require(address==cell||address==cell+1,"non-owned write");memory[address]=value;if(capture)events.push_back({address==cell?0x10000u:0x10001u,value,true});}
};
struct Outcome{unsigned a,x,y,p,sp;int64_t cycles;};
int main(int argc,char**argv){require(argc==2||argc==3,"plan [drop-device-read]");bool corrupt=argc==3;std::ifstream in(argv[1]);unsigned count;in>>count;require(count==29,"families");std::array<std::unique_ptr<Tiny>,2>m{std::make_unique<Tiny>(),std::make_unique<Tiny>()};uint64_t total=0;
 for(unsigned f=0;f<count;++f){std::string name,path[2];unsigned kind,entry[2],cell[2],bytes,cycles;in>>name>>kind>>path[0]>>path[1]>>entry[0]>>entry[1]>>cell[0]>>cell[1]>>bytes>>cycles;require(bool(in),"plan row");if(corrupt&&kind!=27)continue;
  std::vector<uint8_t>images[2];for(unsigned ph=0;ph<2;++ph){std::ifstream input(path[ph],std::ios::binary);images[ph]={std::istreambuf_iterator<char>(input),{}};require(images[ph].size()>2&&(images[ph][0]|unsigned(images[ph][1])<<8)==0x2000,"image");auto&t=*m[ph];t.end=0x2000+images[ph].size()-2;t.cell=cell[ph];std::memcpy(t.memory+0x2000,images[ph].data()+2,images[ph].size()-2);}
  require(images[0].size()-images[1].size()==bytes,"PRG saving");if(corrupt){require(m[1]->memory[entry[1]]==0xad&&m[1]->memory[entry[1]+1]==0x20&&m[1]->memory[entry[1]+2]==0xd0,"device site");for(unsigned k=0;k<3;++k)m[1]->memory[entry[1]+k]=0xea;}
  for(unsigned value=0;value<256;++value)for(unsigned flags=0;flags<256;++flags){unsigned sp=std::array<unsigned,4>{0,0x7f,0xf7,0xff}[((value>>6)^(flags>>4))&3];Outcome out[2];
   for(unsigned ph=0;ph<2;++ph){auto&t=*m[ph];t.capture=false;t.resetCpu();t.setPc(entry[ph]);t.reg.sp=sp;t.reg.a=value;t.reg.x=(value*29+flags)&255;t.reg.y=(value*13+flags+91)&255;t.setP(flags);unsigned initial=t.getP();for(unsigned k=0;k<256;++k)t.memory[0x100+k]=uint8_t(k*73+value+flags*3);t.memory[0x100+uint8_t(sp+1)]=255;t.memory[0x100+uint8_t(sp+2)]=0xcd;t.memory[t.cell]=value;t.memory[t.cell+1]=value^0x80;t.device=value^0xa5;t.deviceReads=0;t.events.clear();t.capture=true;auto clock=t.clock;unsigned steps=0;while(t.reg.pc!=0xce00&&steps++<40)t.stepInstruction();require(t.reg.pc==0xce00,"return");out[ph]={t.reg.a,t.reg.x,t.reg.y,t.getP(),t.reg.sp,t.clock-clock};require(t.reg.a==11&&t.reg.x==22&&t.reg.y==33&&t.getP()==(initial&~0xc3u)&&t.reg.sp==uint8_t(sp+2),"independent raw CPU/status oracle");}
   require(out[0].a==out[1].a&&out[0].x==out[1].x&&out[0].y==out[1].y&&out[0].p==out[1].p&&out[0].sp==out[1].sp,"raw CPU");require(m[0]->events==m[1]->events&&m[0]->device==m[1]->device&&m[0]->deviceReads==m[1]->deviceReads,"physical read/write events");require(std::memcmp(m[0]->memory+0x100,m[1]->memory+0x100,256)==0,"hardware page");require(m[0]->memory[cell[0]]==m[1]->memory[cell[1]]&&m[0]->memory[cell[0]+1]==m[1]->memory[cell[1]+1],"owned data");require(out[0].cycles-out[1].cycles==cycles,"cycles");++total;
  }std::cout<<name<<" 65536 raw CPU/flags/SP/hardware/all physical data events green\n"<<std::flush;
 }require(total==1900544,"total");std::cout<<"total "<<total<<'\n';
}
