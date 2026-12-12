import subprocess
from pathlib import Path
w=Path('build/opt-after/round266');s=Path('build/opt-after/round265/native.cpp').read_text()
s=s.replace('unsigned status(unsigned bits)', 'std::array<uint64_t,65536> visits{},costs{};\nunsigned status(unsigned bits)')
s=s.replace('++steps;','++visits[a.pc];costs[a.pc]+=a.clock-clockA;\n   ++steps;')
s=s.replace('for(unsigned pad=0;pad<16;++pad)std::fprintf(stderr,', 'for(unsigned at=0;at<65536;++at)if(visits[at])std::fprintf(stderr,"profile %u %llu %llu\\n",at,(unsigned long long)visits[at],(unsigned long long)costs[at]);\n for(unsigned pad=0;pad<16;++pad)std::fprintf(stderr,')
(w/'profile.cpp').write_text(s)
cmd=['/usr/bin/clang++','-std=c++20','-O2','-Ithird_party/peddle','-Ithird_party/peddle/Peddle',str(w/'profile.cpp'),*[str(p) for p in sorted(Path('third_party/peddle/Peddle').glob('*.cpp'))],'-o',str(w/'profile')]
p=subprocess.run(cmd,capture_output=True,text=True);(w/'profile-build.log').write_text(p.stdout+p.stderr);p.check_returncode();print('built actual-image instruction profiler',flush=True)
for kind in ['original','idiomatic']:
 for mode in ['renderer','keys']:
  r=Path('build/opt-after/round265');cmd=[str(w/'profile'),str(r/f'{kind}-before.prg'),str(r/f'{kind}-after.prg'),str(r/f'{kind}.plan'),mode]
  with (w/f'{kind}-{mode}.log').open('w') as log:
   p=subprocess.run(cmd,stdout=log,stderr=log);p.check_returncode()
  print(kind,mode,'profiled with all original relocation comparisons',flush=True)
