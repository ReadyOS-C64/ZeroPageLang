#define main source_benchmark_main
#include "compare-public.cpp"
#undef main
#include <cassert>
#include <memory>
class TestProbe:public Probe{public:TestProbe(){configure({}, {}, {}, {}, false);configureBridges({});}using Probe::write;using Probe::read;};
void jsr(TestProbe&p,unsigned pc){p.memory[pc]=0x20;p.reg.pc=pc;p.reg.sp=0xf9;p.beginHardwareInstruction();p.write(0x1f9,(pc+2)>>8);p.write(0x1f8,(pc+2)&255);assert(p.valid&&p.pushCount==2);}
int main(){
 auto ap=std::make_unique<TestProbe>(),bp=std::make_unique<TestProbe>();auto&a=*ap;auto&b=*bp;jsr(a,0x2000);jsr(b,0x2003);assert(a.sameHardware(b));assert(a.memory[0x1f8]!=b.memory[0x1f8]);
 a.instructionOp=b.instructionOp=0x48;a.write(0x1f8,0x91);b.write(0x1f8,0x91);assert(a.sameHardware(b)&&!a.returnBytes[0xf8].identity&&!b.returnBytes[0xf8].identity);
 b.memory[0x110]^=1;assert(!a.sameHardware(b));b.memory[0x110]^=1;
 b.write(0x1f8,0x92);assert(!a.sameHardware(b));
 auto wrongValuep=std::make_unique<TestProbe>();auto&wrongValue=*wrongValuep;wrongValue.memory[0x2000]=0x20;wrongValue.reg.pc=0x2000;wrongValue.reg.sp=0xf9;wrongValue.beginHardwareInstruction();wrongValue.write(0x1f9,0x21);assert(!wrongValue.valid);
 auto wrongAddressp=std::make_unique<TestProbe>();auto&wrongAddress=*wrongAddressp;wrongAddress.memory[0x2000]=0x20;wrongAddress.reg.pc=0x2000;wrongAddress.reg.sp=0xf9;wrongAddress.beginHardwareInstruction();wrongAddress.write(0x1f8,0x20);assert(!wrongAddress.valid);
 auto rawp=std::make_unique<TestProbe>();auto&raw=*rawp;raw.memory[0x2000]=0x48;raw.reg.pc=0x2000;raw.reg.sp=0xf9;raw.beginHardwareInstruction();raw.write(0x1f9,0x20);assert(raw.returnSerial==0&&!raw.returnBytes[0xf9].identity&&raw.hardware_events.back().value==0x20);
 auto corruptp=std::make_unique<TestProbe>();auto&corrupt=*corruptp;jsr(corrupt,0x2000);corrupt.memory[0x1f8]^=1;corrupt.read(0x1f8);assert(!corrupt.valid);
 auto lastWriterp=std::make_unique<TestProbe>();auto&lastWriter=*lastWriterp;jsr(lastWriter,0x2000);lastWriter.memory[0x2003]=0x08;lastWriter.reg.pc=0x2003;lastWriter.beginHardwareInstruction();lastWriter.write(0x1f8,0x22);assert(!lastWriter.returnBytes[0xf8].identity&&lastWriter.hardware_events.back().value==0x22);
 std::puts("eight hardware return-identity/last-writer protocol checks passed");
}
