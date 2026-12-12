"""Unaccepted R257 loop-exit scratch publication experiment against installed R256."""
import json,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from call_calibration_measure import labels
w=Path('build/opt-after/round257');p=w/'prototype';p.mkdir(exist_ok=True)
for name in ('original','idiomatic'):
 old=Path('build/opt-after/round256/applications')/('tictactoe_'+name+'-after.prg');raw=Path(str(old)+'.asm').read_text();start=raw.index('drawCell:\n');end=raw.index('; zeropage_section_end owner=function:drawCell kind=code',start);body=raw[start:end];pair='    sta zeropage_ptr_value\n    stx zeropage_ptr_value+1\n';assert body.count(pair)==4;body=body.replace(pair,'')
 flush='''for_8_done:
    lda drawCell_offset
    sta zeropage_ptr_value
    lda drawCell_offset+1
    sta zeropage_ptr_value+1
    lda #9
    cmp #9'''
 assert body.count('for_8_done:')==1;body=body.replace('for_8_done:',flush);raw=raw[:start]+body+raw[end:];marker='; zeropage_section_end owner=function:drawCell kind=code';raw=raw.replace(marker,marker+'\n    .fill 8,0');asm=p/(name+'.asm');new=p/(name+'.prg');asm.write_text(raw);q=subprocess.run(['../zeropage-tooling/bin/64tass','--m65xx','--cbm-prg','--vice-labels','-l',str(new)+'.labels','-o',str(new),str(asm)],capture_output=True,text=True);Path(str(new)+'.log').write_text(q.stdout+q.stderr);q.check_returncode();assert new.stat().st_size==old.stat().st_size
 lab=labels(Path(str(new)+'.labels'));inventory=json.load(open('build/opt-after/round256/source-inventory-'+name+'.json'));owner=next(i for i,f in enumerate(inventory['functions'])if f['name']=='drawCell');plan=Path('build/opt-after/round256/native-'+name+'.plan').read_text().splitlines();assert plan[-5]=='4';plan=plan[:-5]+['0',f"{lab['zeropage_ptr_value']} {lab['drawCell_offset']} {owner}"];(p/(name+'.plan')).write_text('\n'.join(plan)+'\n')
raw=Path('build/opt-after/round256/native.cpp').read_text()
def replace(a,b):
 global raw
 assert raw.count(a)==1,(a[:90],raw.count(a));raw=raw.replace(a,b)
replace('std::vector<Packet>packets;', 'unsigned stageAt=0,stageOffset=0,stageOwner=0;bool stageActive=false;uint64_t stageGroups=0,stageWrites=0;std::vector<unsigned>stagePre;\n std::vector<Packet>packets;')
replace(' bool observe(){\n', ''' bool observe(){
  if(reg.pc==functions[stageOwner].first){if(stageActive)return false;stageActive=true;++stageGroups;stagePre.push_back(word(stageAt));}
  if(reg.pc>=functions[stageOwner].first&&reg.pc<functions[stageOwner].end&&memory[reg.pc]==0x60){if(!stageActive||word(stageAt)!=word(stageOffset))return false;stageActive=false;}
''')
replace('inlineActive=false;activePacket=0;', 'inlineActive=false;stageActive=false;stagePre.clear();activePacket=0;')
replace('if(!valid||activePacket||inStep', 'if(!valid||stageActive||activePacket||inStep')
replace('if(audit&&at>=0xd000)', 'if(audit&&stageActive&&at>=stageAt&&at<stageAt+2)valid=false;\n if(audit&&at>=0xd000)')
replace('if(audit){if(code[at])valid=false;', 'if(audit){if(code[at])valid=false;\n   if(stageActive&&at>=stageAt&&at<stageAt+2){++stageWrites;ZeroPagePeddleMachine::write(at,value);return;}')
replace('if(!(plan>>n)||n!=4)return 4;', 'if(!(plan>>n)||n!=0)return 4;')
replace(' std::vector<std::pair<unsigned,unsigned>>data;', ''' if(!(plan>>a.stageAt>>a.stageOffset>>a.stageOwner)||a.stageOwner>=a.functions.size())return 4;b.stageAt=a.stageAt;b.stageOffset=a.stageOffset;b.stageOwner=a.stageOwner;
 std::vector<std::pair<unsigned,unsigned>>data;''')
replace('a.peak<=b.peak&&','a.peak<=b.peak&&') if 'a.peak<=b.peak&&'in raw else None
replace('a.packetPre==b.packetPre&&', 'a.stagePre==b.stagePre&&a.packetPre==b.packetPre&&')
replace(' std::printf("{\\"status', ''' std::fprintf(stderr,"stage groups=%llu/%llu writes=%llu/%llu\\n",(unsigned long long)a.stageGroups,(unsigned long long)b.stageGroups,(unsigned long long)a.stageWrites,(unsigned long long)b.stageWrites);
 std::printf("{\\"status''')
(p/'native.cpp').write_text(raw);cmd=['/usr/bin/clang++','-std=c++20','-O2','-Ithird_party/peddle',str(p/'native.cpp'),*[str(Path('third_party/peddle/Peddle')/n)for n in('Peddle.cpp','PeddleDebugger.cpp','PeddleDisassembler.cpp','StrWriter.cpp')],'-o',str(p/'native')];q=subprocess.run(cmd,capture_output=True,text=True);(p/'native-build.log').write_text(q.stdout+q.stderr);q.check_returncode()
for name in ('original','idiomatic'):
 for mode in ('renderer','startup','keys','kernels'):
  old=Path('build/opt-after/round256/applications')/('tictactoe_'+name+'-after.prg');args=[str(p/'native'),str(old),str(p/(name+'.prg')),str(p/(name+'.plan')),mode,str(p/(name+'-'+mode+'.jsonl'))];q=subprocess.run(args,capture_output=True,text=True);(p/(name+'-'+mode+'.log')).write_text(q.stdout);(p/(name+'-'+mode+'-diagnostics.log')).write_text(q.stderr);q.check_returncode();d=json.loads(q.stdout);print(name,mode,d['cycles'],d['regressions'],d['hardware_peak'],q.stderr.strip(),flush=True)
