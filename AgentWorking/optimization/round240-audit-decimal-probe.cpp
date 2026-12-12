#define main pairedProofMain
#include "native.cpp"
#undef main
int main(int argc,char**argv){
 if(argc!=4)return 2;Run a;std::ifstream plan(argv[2]);if(!a.load(argv[1],plan))return 3;
 std::ifstream in(argv[3]);unsigned n;in>>n;
 for(unsigned i=0;i<n;++i){unsigned seed,count;in>>seed>>count;
  if(!a.run({seed&255,seed>>8,count},{},0x28,241)||!a.callCounts(false))return 5;
  std::printf("%u %u %u %u\n",seed,count,a.outputs[0].value,a.outputs[1].value);
 }
}
