from pathlib import Path
p=Path('build/opt-after/round210/proof/compare.cpp');s=p.read_text()
s=s.replace('struct ReadWitness{','struct OperandRead{unsigned address,group,role;};\nstruct DynamicStore{unsigned address,byte;};\nstruct ReadWitness{')
s=s.replace('std::map<unsigned,ReadWitness>readWitnesses;', 'std::map<unsigned,OperandRead>operandReads;std::map<unsigned,DynamicStore>dynamicStores;std::map<unsigned,std::array<int,2>>groupValues;std::map<unsigned,std::array<unsigned,2>>groupHits;\n std::map<unsigned,ReadWitness>readWitnesses;')
s=s.replace('return r==0?reg.a:r==1?reg.x:reg.y;', 'return r==0?reg.a:r==1?reg.x:r==2?reg.y:getP()&1;')
s=s.replace('void observe(Marker m){if(m.tag==13)', '''void observe(Marker m){if(m.tag==18){groupValues[m.id][m.byte]=value(m.reg);++groupHits[m.id][m.byte];}
    else if(m.tag==19){auto v=groupValues[m.id];auto hits=groupHits[m.id];if(hits[0]!=1||hits[1]!=1)valid=false;for(unsigned role=0;role<2;++role)events.push_back({18,m.id,role,uint64_t(v[role])});groupValues.erase(m.id);groupHits.erase(m.id);}
    else if(m.tag==13)''')
s=s.replace('returns.fill({});events.clear();serial=0;', 'returns.fill({});events.clear();groupValues.clear();groupHits.clear();serial=0;')
s=s.replace('else if(int(a)==effective){if(auto witness=', 'else if(int(a)==effective){if(auto operand=operandReads.find(ip);operand!=operandReads.end()){auto r=operand->second;if(a!=r.address||r.role>1)valid=false;groupValues[r.group][r.role]=v;++groupHits[r.group][r.role];}else if(auto witness=')
s=s.replace('else if(pointerAt[a]>=0){', '''else if(auto store=dynamicStores.find(ip);store!=dynamicStores.end()){auto s=store->second;if(a!=s.address||op!=(s.byte?0x8e:0x8d)||v!=value(s.byte))valid=false;}
  else if(pointerAt[a]>=0){''')
needle='uint64_t cyclesA=0,cyclesB=0,events=0;'
s=s.replace(needle,'''unsigned nOperands,nDynamic;if(!(in>>nOperands))return 4;for(unsigned i=0;i<nOperands;++i){unsigned ph,pc;OperandRead r;if(!(in>>ph>>pc>>r.address>>r.group>>r.role)||ph>1)return 4;(ph?b:a).operandReads[pc]=r;}
 if(!(in>>nDynamic))return 4;for(unsigned i=0;i<nDynamic;++i){unsigned pc;DynamicStore r;if(!(in>>pc>>r.address>>r.byte)||r.byte>1)return 4;a.dynamicStores[pc]=r;}
 '''+needle)
Path('build/opt-after/round211/proof/compare.cpp').write_text(s)
