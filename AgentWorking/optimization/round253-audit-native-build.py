from pathlib import Path
import json,subprocess,sys
sys.path.insert(0,'scripts');from run_call_calibration import sha
w=Path('build/opt-after/round253');raw=Path('build/opt-after/round247/native.cpp').read_text()
def replace(old,new):
 global raw
 assert raw.count(old)==1,(old,raw.count(old));raw=raw.replace(old,new)
replace('std::vector<Output>outputs;', 'std::vector<Output>outputs,writes,hardwareWrites;')
replace('trace.clear();outputs.clear();returns.clear();','trace.clear();outputs.clear();writes.clear();hardwareWrites.clear();returns.clear();')
replace('hardware[at-0x100]=normalized;++hwWrites;', 'hardware[at-0x100]=normalized;hardwareWrites.push_back({unsigned(at),normalized});++hwWrites;')
replace('else if(!allowed[at])valid=false;\n  }ZeroPagePeddleMachine::write(at,value);','else if(!allowed[at])valid=false;\n   if(!(at>=0x100&&at<0x200))writes.push_back({logical[at],unsigned(value)});\n  }ZeroPagePeddleMachine::write(at,value);')
replace('auto left=a.filtered(false),right=b.filtered(true);','auto left=a.trace,right=b.trace;')
replace('a.callCounts(false)&&b.callCounts(true)','a.callCounts(true)&&b.callCounts(true)')
replace('a.callCounts(false),b.callCounts(true)','a.callCounts(true),b.callCounts(true)')
replace('a.hardware==b.hardware&&a.data()==b.data()', 'a.hardware==b.hardware&&a.hardwareWrites==b.hardwareWrites&&a.writes==b.writes&&a.data()==b.data()&&std::memcmp(a.memory,b.memory,0x100)==0&&std::memcmp(a.memory+0x200,b.memory+0x200,a.origin-0x200)==0&&std::memcmp(a.memory+std::max(a.limit,b.limit),b.memory+std::max(a.limit,b.limit),65536-std::max(a.limit,b.limit))==0')
# The failure diagnostic also exposes the new actual ordered journals.
replace('if(!equal){std::fprintf(stderr,"case=', 'if(!equal){std::fprintf(stderr,"journals ordinary=%u hardware=%u\\n",a.writes==b.writes,a.hardwareWrites==b.hardwareWrites);std::fprintf(stderr,"case=')
(w/'native.cpp').write_text(raw);cmd=['/usr/bin/clang++','-std=c++20','-O2','-Ithird_party/peddle',str(w/'native.cpp'),*[str(Path('third_party/peddle/Peddle')/p)for p in ('Peddle.cpp','PeddleDebugger.cpp','PeddleDisassembler.cpp','StrWriter.cpp')],'-o',str(w/'native')];q=subprocess.run(cmd,capture_output=True,text=True);(w/'native-build.log').write_text(q.stdout+q.stderr);q.check_returncode();(w/'native-build-evidence.json').write_text(json.dumps(dict(status='green',command=cmd,method='Both actual normal phases already have same accepted retained prefix; NO trace projection, compare every actual boundary full raw CPU/HWSP/FP/SP/full formals and actual call counts. Whole loaded data compares by source object identity, software arena/ZP/free RAM outside union of both image extents raw. Actual ordered ordinary and hardware write journals compare; JSR own PC+2 bytes/SP independently validated then normalized only by identical bound static site/SP/byte role. Hardware comparison shadow never supplies CPU reads. No synthetic boundary, state or parameter substitution.',sha256={str(p):sha(p)for p in [Path(__file__),w/'native.cpp',w/'native',w/'native-build.log',Path('third_party/peddle/zeropage_peddle.cpp'),*[Path('third_party/peddle/Peddle')/p for p in ('Peddle.cpp','PeddleExec_cpp.h','PeddleDebugger.cpp','PeddleDisassembler.cpp','StrWriter.cpp')]]}),indent=2)+'\n');print('Actual source/ABI/full write/arena/own-return native checker built',flush=True)
