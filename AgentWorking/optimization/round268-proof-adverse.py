"""Actual opcode faults plus separately identified raw-HW attribution fault."""
import json,subprocess
from pathlib import Path
w=Path('build/opt-after/round268');out=w/'adverse';out.mkdir(exist_ok=True);rows=[]
for r in json.load(open(w/'binding-proof.json'))['rows']:
 plan=json.load(open(w/'binding-proof.json'));packet=r['packets'][0];images=[Path(p)for p in r['images']];cases=w/'native'/('quick-'+r['name']+'.cases')
 for phase,kind in [(0,'wrong-return-cell-read'),(1,'wrong-cleanup-value'),(1,'wrong-common-flag-instruction')]:
  blob=bytearray(images[phase].read_bytes());origin=int.from_bytes(blob[:2],'little')
  if kind=='wrong-return-cell-read':at=packet[2]-6+1;blob[at-origin+2]^=1
  elif kind=='wrong-cleanup-value':at=packet[1]+1;blob[at-origin+2]^=1
  else:at=packet[3];assert blob[at-origin+2]==0x18;blob[at-origin+2]=0x38
  mutation=out/(r['name']+'-'+kind+'.prg');mutation.write_bytes(blob);args=[str(p)for p in images];args[phase]=str(mutation);p=subprocess.run([str(w/'native-compare'),*args,r['plan'],str(cases)],capture_output=True,text=True);log=out/(r['name']+'-'+kind+'.log');log.write_text(p.stdout+p.stderr);assert p.returncode!=0;rows.append(dict(name=r['name'],kind=kind,phase=phase,actual_opcode_byte_address=at,mutant=str(mutation),log=str(log),exit_code=p.returncode))
# This fault changes checker provenance metadata only, after actual CPU work.
# It is not a target opcode test and has no timing/size benefit.
s=(w/'native.cpp').read_text();point='  for(unsigned at=0x100;at<0x200;++at){';assert s.count(point)==1;s=s.replace(point,'  for(unsigned at=0x100;at<0x200;++at)if(a.memory[at]!=b.memory[at]){b.last[at-0x100].site^=1;break;}\n'+point);cpp=out/'hardware-provenance-metadata.cpp';cpp.write_text(s);binary=out/'hardware-provenance-metadata';cmd=['/usr/bin/clang++','-std=c++20','-O2','-Ithird_party/peddle',str(cpp),*[str(Path('third_party/peddle/Peddle')/n)for n in ['Peddle.cpp','PeddleDebugger.cpp','PeddleDisassembler.cpp','StrWriter.cpp']],'-o',str(binary)];p=subprocess.run(cmd,capture_output=True,text=True);(out/'metadata-build.log').write_text(p.stdout+p.stderr);p.check_returncode();r=json.load(open(w/'binding-proof.json'))['rows'][0];p=subprocess.run([str(binary),*r['images'],r['plan'],str(w/'native/quick-xor.cases')],capture_output=True,text=True);(out/'hardware-provenance-metadata.log').write_text(p.stdout+p.stderr);assert p.returncode!=0 and 'unattributed hardware byte'in p.stderr
(out/'proof.json').write_text(json.dumps(dict(status='green',actual_opcode_faults=rows,metadata_fault=dict(kind='last-writer site identity corrupted without changing CPU or target image',log=str(out/'hardware-provenance-metadata.log'),exit_code=p.returncode)),indent=2)+'\n');print('Six actual opcode faults and separate raw-HW provenance metadata fault rejected',flush=True)
