from pathlib import Path
p=Path('build/opt-after/round212/abi/compare.cpp');s=p.read_text().replace('std::vector<uint8_t>image;','struct Access{unsigned address=0;bool present=false,reads=false,writes=false;};std::array<Access,65536>access{};bool auditing=false;uint64_t dataReads=0,dataWrites=0;\n std::vector<uint8_t>image;')
s=s.replace('std::memcpy(memory+origin,image.data(),image.size());resetCpu();','auditing=false;std::memcpy(memory+origin,image.data(),image.size());resetCpu();').replace('calls=spills=0;','calls=spills=dataReads=dataWrites=0;')
s=s.replace('   stepInstruction();','   unsigned popped=memory[0x100+((isp+1)&255)];auditing=true;stepInstruction();auditing=false;\n   if(op==0x48&&(pushes!=1||reg.sp!=((isp-1)&255)))return false;\n   if(op==0x68&&(reg.a!=popped||reg.sp!=((isp+1)&255)))return false;')
s=s.replace('protected:\n void write', '''protected:
 peddle::u8 read(peddle::u16 a)override{
  if(auditing){
   const auto&rule=access[ip];
   if(a>=ip&&a<=ip+2){} // Opcode/operand and documented idle fetches.
   else if(rule.present&&rule.reads&&a==rule.address)++dataReads;
   else if((op==0x20||op==0x60||op==0x48||op==0x68)&&a>=0x100+isp&&a<=0x100+isp+2&&a<=0x100+initialSp+2){}
   else{std::fprintf(stderr,"unexpected actual read pc=%04x op=%02x address=%04x\\n",ip,op,a);valid=false;}
  }
  return ZeroPagePeddleMachine::read(a);
 }
 void write''')
s=s.replace('   else if(op==0x48){if(a!=0x100+isp||v!=reg.a)valid=false;++spills;}', '   else if(op==0x48){if(a!=0x100+isp||v!=reg.a)valid=false;++spills;++pushes;}')
s=s.replace('  ZeroPagePeddleMachine::write(a,v);','  else if(auditing){const auto&rule=access[ip];if(!rule.present||!rule.writes||a!=rule.address){std::fprintf(stderr,"unexpected actual write pc=%04x address=%04x\\n",ip,a);valid=false;}++dataWrites;}\n  ZeroPagePeddleMachine::write(a,v);')
s=s.replace('if(!in)return 4;','for(auto*m:{&a,&b}){unsigned size;in>>size;for(unsigned j=0;j<size;++j){unsigned pc,address,reads,writes;in>>pc>>address>>reads>>writes;if(pc>=65536||address>=65536)return 4;m->access[pc]={address,true,bool(reads),bool(writes)};}}if(!in)return 4;')
p.write_text(s)
p=Path('build/opt-after/round212/abi/run.py');s=p.read_text();s=s.replace("plan+=str(len(spans))+'\\n'+''.join(' '.join(map(str,s))+'\\n'for s in spans);path=",'''plan+=str(len(spans))+'\\n'+''.join(' '.join(map(str,s))+'\\n'for s in spans)
 for emission in asm:
  import re
  accesses=[]
  # Every actual data read/write must match this independent assembler-bound operand.
  for i,line in enumerate(emission['lines']):
   m=re.fullmatch(r'\\s*(lda|ldx|ldy|adc|sbc|and|ora|eor|cmp|cpx|cpy|bit|sta|stx|sty|inc|dec|asl|lsr|rol|ror) (\\w+)(?:\\+(\\d+))?\\s*',line)
   if not m or m[2]not in emission['labels']:continue
   op=m[1];accesses.append([emission['pc'](i),emission['labels'][m[2]]+int(m[3]or 0),int(op not in ('sta','stx','sty')),int(op in ('sta','stx','sty','inc','dec','asl','lsr','rol','ror'))])
  plan+=str(len(accesses))+'\\n'+''.join(' '.join(map(str,row))+'\\n'for row in accesses)
 path=''')
s=s.replace('actual JSR return addresses, SP and PHA writes;', 'every actual operand read/write bound independently to its instruction/address, actual JSR return addresses, SP and PHA/PLA values (Peddle PLA direct-memory limitation checked at instruction boundary);')
p.write_text(s)
