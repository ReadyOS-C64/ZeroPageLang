from pathlib import Path
import shutil
n=Path('build/opt-after/round188/native')
for filename in ('compare.cpp','compare-public.cpp'):
 p=n/filename;shutil.copy2(p,n/(filename+'.before-read-proof'));s=p.read_text()
 def edit(old,new):
  global s
  assert s.count(old)==1,(filename,old[:80],s.count(old));s=s.replace(old,new)
 edit('struct CallTarget {', 'struct ReadPoint {unsigned pc,cell,byte,address;};\nstruct CallTarget {')
 edit(' std::vector<Assignment>assignments;', ' std::vector<ReadPoint>readPoints;std::array<int,65536>readAt{};std::vector<Assignment>readEvents;std::vector<std::array<bool,2>>assigned;\n std::vector<Assignment>assignments;')
 edit(' void assignment(unsigned cell,', ''' void configureReads(const std::vector<ReadPoint>&points){
  readPoints=points;readAt.fill(-1);assigned.resize(staticCells.size());
  for(unsigned i=0;i<points.size();++i){auto r=points[i];
   if(r.pc<origin||r.pc+2>=end||r.cell>=staticCells.size()||staticCells[r.cell].kind||r.byte>=staticCells[r.cell].size||r.address<origin||r.address>=end||readAt[r.pc]!=-1)std::abort();
   // These are actual ordinary-RAM absolute read opcodes, never indexed,
   // indirect, RMW, immediate, executable data or a producer-supplied mask.
   auto op=image[r.pc-origin];bool direct=op==0xad||op==0xae||op==0xac||op==0x6d||op==0xed||op==0x2d||op==0x0d||op==0x4d||op==0xcd||op==0xec||op==0xcc||op==0x2c;
   unsigned address=image[r.pc-origin+1]|unsigned(image[r.pc-origin+2])<<8;
   if(!direct||address!=r.address)std::abort();readAt[r.pc]=i;
  }
 }
 void assignment(unsigned cell,''')
 edit('  shadow[cell][byte]=value;', '  assigned[cell][byte]=true;shadow[cell][byte]=value;')
 edit('  int readAddress=effectiveRead();if(cellAt[reg.pc]>=0||(readAddress>=0&&cellAt[readAddress]>=0)){valid=false;return;}', '''  int readAddress=effectiveRead();if(cellAt[reg.pc]>=0){valid=false;return;}
  if(readAt[reg.pc]>=0){auto r=readPoints[readAt[reg.pc]];
   if(readAddress!=int(r.address)||!assigned[r.cell][r.byte]||memory[r.address]!=shadow[r.cell][r.byte]){valid=false;return;}
   readEvents.push_back({r.cell,r.byte,memory[r.address],0});
  }else if(readAddress>=0&&cellAt[readAddress]>=0){valid=false;return;}''')
 edit('  assignments.clear();calls.clear();', '  readEvents.clear();for(auto&v:assigned)v={false,false};assignments.clear();calls.clear();')
 edit(' if(result!=expected||old.reg.a', ' if(old.readEvents!=now.readEvents||result!=expected||old.reg.a')
 config=' old.configure(cells,markers[0],targets,controls[0],false);now.configure(cells,markers[1],targets,controls[1],true);'
 if filename=='compare.cpp':anchor=config
 else:anchor=' unsigned bridgeCount;'
 prefix=''' std::vector<ReadPoint>readPoints[2];in>>std::ws;if(in.peek()=='R'){
  std::string tag;unsigned count;if(!(in>>tag>>count)||tag!="READS")return 4;
  for(unsigned i=0;i<count;++i){unsigned phase;ReadPoint r;if(!(in>>phase>>r.pc>>r.cell>>r.byte>>r.address)||phase>1)return 4;readPoints[phase].push_back(r);}
 }
'''
 if filename=='compare.cpp':edit(anchor,prefix+anchor+'\n old.configureReads(readPoints[0]);now.configureReads(readPoints[1]);')
 else:
  edit(anchor,prefix+anchor)
  edit(config,config+'\n old.configureReads(readPoints[0]);now.configureReads(readPoints[1]);')
 p.write_text(s)
p=n/'assignments.py';s=p.read_text();s=s.replace(' entries=bind_entries(texts,lab,maps,catalog,observers)', ''' entries=bind_entries(texts,lab,maps,catalog,observers)
 from readonly_alias import bind as bind_aliases
 aliases=bind_aliases(texts,lab,maps,catalog)''');s=s.replace(' markers=[];controls=[]',' markers=[];controls=[];reads=[]');s=s.replace('  for order,raw in enumerate(text.splitlines(keepends=True)):', '''  alias_points={point[phase]: (r['label'],point[2]) for r in aliases['aliases'] for point in r['reads']}
  for order,raw in enumerate(text.splitlines(keepends=True)):
   if order in alias_points:annotated.append(f'zeropage_r188_read_{order}:\\n')''');s=s.replace('  markers.extend((phase,labels[label]', '''  for order,(formal,byte) in alias_points.items():
   ci=next(i for i,c in enumerate(cells)if c['name']==formal)
   alias=next(r for r in aliases['aliases']if r['label']==formal)
   address=lab[phase][formal if phase==0 else alias['actual']]+byte
   reads.append((phase,labels[f'zeropage_r188_read_{order}'],ci,byte,address))
  markers.extend((phase,labels[label]''');s=s.replace('cells=cells,markers=markers,controls=controls,calls=targets,annotation_bytes_equal','cells=cells,markers=markers,controls=controls,calls=targets,reads=reads,readonly_aliases=aliases[\'proof\'],annotation_bytes_equal');s=s.replace('return dict(cells=cells,markers=markers,controls=controls,calls=targets,files=files)','return dict(cells=cells,markers=markers,controls=controls,calls=targets,reads=reads,files=files)');s=s.replace("n/'source_liveness.py'", "n/'source_liveness.py'") # driver files below
s=s.replace("Path(__file__).with_name('allocation.py')","Path(__file__).with_name('readonly_alias.py'),Path(__file__).with_name('allocation.py')");p.write_text(s)
for name in ('support.py','public_support.py'):
 p=n/name;s=p.read_text();anchor=" for control in assignments['controls']:text+=' '.join(map(str,control))+'\\n'";assert anchor in s
 s=s.replace(anchor,anchor+"\n if assignments['reads']:text+='READS '+str(len(assignments['reads']))+'\\n'+''.join(' '.join(map(str,row))+'\\n'for row in assignments['reads'])");p.write_text(s)
p=n/'protocol_identity.py';s=p.read_text().replace(' extra=list(lines);bridges=[]',''' extra=list(lines);bridges=[];reads=[]
 if extra and extra[0].startswith('READS '):
  count=int(extra[0].split()[1]);reads=[list(map(int,l.split()))for l in extra[1:count+1]];extra=extra[count+1:]''');s=s.replace('bridges=[tuple(b[1:])for b in bridges if b[0]==phase]', 'bridges=[tuple(b[1:])for b in bridges if b[0]==phase],reads=[tuple(r[1:])for r in reads if r[0]==phase]');p.write_text(s)
