#include "../../../third_party/peddle/zeropage_peddle.h"
#include <array>
#include <cstdint>
#include <fstream>
#include <iostream>
#include <iterator>
#include <vector>
#include <tuple>
static void require(bool condition,const char *message){if(!condition){std::cerr<<message<<'\n';std::exit(1);}}
int main(int argc,char **argv){
 require(argc==6,"expected before after old-cell new-cell events");
 std::ifstream events_file(argv[5]);size_t event_count=0;events_file>>event_count;std::vector<std::array<unsigned,3>> events(event_count);for(auto &event:events)events_file>>event[0]>>event[1]>>event[2];require(bool(events_file),"missing source-event plan");
 std::array<ZeroPagePeddle*,2> machines{zeropage_peddle_create(),zeropage_peddle_create()};
 std::array<int,2> cells{std::stoi(argv[3]),std::stoi(argv[4])};std::array<size_t,2> sizes{};
 for(int phase=0;phase<2;++phase){std::ifstream file(argv[phase+1],std::ios::binary);std::vector<uint8_t> bytes((std::istreambuf_iterator<char>(file)),{});require(bytes.size()>2,"missing probe image");require(bytes[0]==0&&bytes[1]==0x20,"wrong origin");sizes[phase]=bytes.size();zeropage_peddle_load(machines[phase],0x2000,bytes.data()+2,bytes.size()-2);}
 require(sizes[0]>=sizes[1],"probe grew");uint64_t pairs=0;uint64_t saved=0;
 for(unsigned byte=0;byte<256;++byte)for(unsigned flags=0;flags<256;++flags)for(unsigned variant=0;variant<3;++variant){
  std::array<ZeroPagePeddleRegs,2> result{};std::array<uint64_t,2> clocks{};std::array<std::vector<std::pair<unsigned,uint8_t>>,2> source_events;
  for(int phase=0;phase<2;++phase){auto *m=machines[phase];zeropage_peddle_reset(m);zeropage_peddle_set_pc(m,0x2000);zeropage_peddle_set_sp(m,0xf7);zeropage_peddle_set_a(m,byte);zeropage_peddle_set_x(m,variant==0?byte:variant==1?byte^0xa5:flags);zeropage_peddle_set_y(m,variant==0?byte:variant==1?flags:byte^0x5a);zeropage_peddle_set_p(m,flags);zeropage_peddle_write(m,cells[phase],(byte+3*flags)&255);zeropage_peddle_write(m,0x1f8,0xff);zeropage_peddle_write(m,0x1f9,0xcd);const auto start=zeropage_peddle_regs(m).cycles;
   unsigned steps=0;for(;steps<100;++steps){const auto r=zeropage_peddle_regs(m);for(unsigned index=0;index<events.size();++index)if(r.pc==events[index][phase]){const uint8_t value=events[index][2]==0?r.a:events[index][2]==1?r.x:r.y;source_events[phase].push_back({index,value});}if(r.sp==0xf7&&zeropage_peddle_read(m,r.pc)==0x60)break;zeropage_peddle_step_instruction(m);}require(steps<100,"probe did not reach return");zeropage_peddle_step_instruction(m);result[phase]=zeropage_peddle_regs(m);clocks[phase]=result[phase].cycles-start;
  }
  require(source_events[0]==source_events[1]&&source_events[0].size()==event_count,"logical source-event mismatch");
  const auto a=result[0],b=result[1];require(a.pc==0xce00&&b.pc==a.pc&&a.sp==0xf9&&b.sp==a.sp,"return mismatch");require(a.a==b.a&&a.x==b.x&&a.y==b.y&&a.p==b.p,"raw register or flags mismatch");require(zeropage_peddle_read(machines[0],cells[0])==zeropage_peddle_read(machines[1],cells[1]),"source storage mismatch");
  for(unsigned i=0x100;i<0x200;++i)require(zeropage_peddle_read(machines[0],i)==zeropage_peddle_read(machines[1],i),"hardware stack byte mismatch");
  require(clocks[0]-clocks[1]==2*(sizes[0]-sizes[1]),"instruction timing mismatch");++pairs;saved+=clocks[0]-clocks[1];
 }
 for(auto *m:machines)zeropage_peddle_destroy(m);
 std::cout<<"{\"cases\":"<<pairs<<",\"saved_cycles\":"<<saved<<",\"saved_bytes\":"<<sizes[0]-sizes[1]<<",\"all_status_bytes\":256,\"all_source_bytes\":256,\"other_register_variants\":3}\n";
}
