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
 require(argc==2||argc==3,"expected plan [extra-stack]");bool mutate=argc==3;std::ifstream plan(argv[1]);unsigned count;plan>>count;require(count==10,"wrong families");std::array<std::unique_ptr<Tiny>,2>m{std::make_unique<Tiny>(),std::make_unique<Tiny>()};uint64_t total=0;
 for(unsigned f=0;f<count;++f){std::string name,path[2];unsigned kind,entry[2],cell[2],padding[2],bytes,cycles;plan>>name>>kind>>path[0]>>path[1]>>entry[0]>>entry[1]>>cell[0]>>cell[1]>>padding[0]>>padding[1]>>bytes>>cycles;require(bool(plan),"bad row");std::vector<uint8_t>image[2];
  for(unsigned ph=0;ph<2;++ph){std::ifstream in(path[ph],std::ios::binary);image[ph]={std::istreambuf_iterator<char>(in),{}};require(image[ph].size()>2&&(image[ph][0]|unsigned(image[ph][1])<<8)==0x2000,"bad image");std::memcpy(m[ph]->memory+0x2000,image[ph].data()+2,image[ph].size()-2);}
  require(image[0].size()-image[1].size()==bytes,"byte delta");
  // Independently decode the old straight-line primitive; identify exactly
  // one matched PHA/PLA, with no branch, call or other memory/stack operation.
  unsigned pending=0;std::vector<unsigned>pushes,pops;
  for(unsigned p=entry[0];p<padding[0];){unsigned o=m[0]->memory[p],width=1;if(o==0x48){require(!pending,"nested primitive push");pending=p;pushes.push_back(p);}else if(o==0x68){require(pending,"unmatched pop");pending=0;pops.push_back(p);}else if(o==0xad)width=3;else if(o==0xc9||o==0xa2||o==0x09||o==0x29||o==0x49)width=2;else require(o==0xaa||o==0xa8||o==0x8a||o==0x98||o==0xe8||o==0x88||o==0x38,"unknown primitive opcode");p+=width;}
  require(!pending&&!pushes.empty()&&pushes.size()==pops.size(),"missing pair");
  if(mutate){require(m[1]->memory[padding[1]]==0xea&&m[1]->memory[padding[1]+1]==0xea,"missing padding");m[1]->memory[padding[1]]=0x08;m[1]->memory[padding[1]+1]=0x28;}
  uint64_t pairs=0;
  for(unsigned v=0;v<256;++v)for(unsigned flags=0;flags<256;++flags)for(unsigned sp:std::array<unsigned,4>{0,0x7f,0xf7,0xff}){
   Outcome out[2];unsigned a0=v^flags,x0=(v+flags+37)&255,y0=(v*3+flags+91)&255;
   for(unsigned ph=0;ph<2;++ph){auto&t=*m[ph];t.capture=false;t.resetCpu();t.setPc(entry[ph]);t.reg.sp=sp;t.reg.a=a0;t.reg.x=x0;t.reg.y=y0;t.setP(flags);unsigned initial=t.getP();t.memory[cell[ph]]=v;t.memory[cell[ph]+1]=flags;
    for(unsigned j=0;j<256;++j)t.memory[0x100+j]=uint8_t(j*73+v+flags*3);
    t.memory[0x100+uint8_t(sp+1)]=255;t.memory[0x100+uint8_t(sp+2)]=0xcd;t.old=ph==0;t.pushes=pushes;t.pops=pops;t.freeCell=sp;t.active=false;t.dead=ph!=0;t.events.clear();t.capture=true;auto start=t.clock;unsigned steps=0;
    while(t.reg.pc!=0xce00&&steps++<40){t.begin();t.stepInstruction();t.finish();}require(t.reg.pc==0xce00&&!t.active,"failed return or temporary lifetime");
    out[ph]={t.reg.a,t.reg.x,t.reg.y,t.getP(),t.reg.sp,t.reg.pc,t.clock-start};unsigned wantA=(kind==1||kind==2||kind==3||kind==5)?v:a0,wantX=(kind==2||kind==3)?0:(kind==4||kind==8)?a0:kind==7?uint8_t(x0+1):x0,wantY=kind==7?uint8_t(y0-1):y0;unsigned wantP=(initial&~0x82u)|(wantA==0?2:wantA&0x80);if(kind==8||kind==9)wantP|=1;
    require(t.reg.a==wantA&&t.reg.x==wantX&&t.reg.y==wantY&&t.getP()==wantP,"independent CPU/flag oracle");require(t.reg.sp==uint8_t(sp+2),"stack balance");
   }
   require(out[0].a==out[1].a&&out[0].x==out[1].x&&out[0].y==out[1].y&&out[0].p==out[1].p&&out[0].sp==out[1].sp&&out[0].pc==out[1].pc,"raw CPU mismatch");
   require(m[0]->events==m[1]->events,"uncertified hardware event mismatch");
   for(unsigned j=0;j<256;++j)if(j!=sp||!m[0]->dead||!m[1]->dead)require(m[0]->memory[0x100+j]==m[1]->memory[0x100+j],"active/uncertified hardware byte mismatch");
   require(out[0].cycles-out[1].cycles==cycles,"cycle saving mismatch");++pairs;
  }
  total+=pairs;std::cout<<name<<" "<<pairs<<" paired all-byte/all-status/four-SP lifetime checks green\n"<<std::flush;
 }
 require(total==2621440,"total cases");std::cout<<"total "<<total<<'\n';
}
