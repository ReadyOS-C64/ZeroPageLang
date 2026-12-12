"""Compare the complete current two-phase protocol to the saved after protocol."""
from pathlib import Path
def phases(path):
 lines=iter(Path(path).read_text().splitlines());header=list(map(int,next(lines).split()));assert len(header)==15
 spans=[list(map(int,next(lines).split()))for _ in range(header[13])];frames=[]
 for _ in range(header[14]):
  row=next(lines).split();slots=[next(lines).split()for _ in range(int(row[-1]))];frames.append((row,slots))
 counts=list(map(int,next(lines).split()));assert len(counts)==4
 cells=[next(lines).split()for _ in range(counts[0])]
 markers=[list(map(int,next(lines).split()))for _ in range(counts[1])]
 calls=[next(lines).split()for _ in range(counts[2])]
 controls=[list(map(int,next(lines).split()))for _ in range(counts[3])]
 extra=list(lines);bridges=[];reads=[]
 if extra and extra[0].startswith('READS '):
  count=int(extra[0].split()[1]);reads=[list(map(int,l.split()))for l in extra[1:count+1]];extra=extra[count+1:]
 if extra:
  assert len(extra)==1+int(extra[0]);bridges=[list(map(int,l.split()))for l in extra[1:]]
 # Read points are a PC-indexed lookup table, not an event sequence. Keep
 # uniqueness and every field exact, then canonicalize only table ordering.
 for phase in(0,1):
  pcs=[r[1]for r in reads if r[0]==phase];assert len(pcs)==len(set(pcs)),('duplicate read PC',path,phase)
 result=[]
 for phase in(0,1):
  frame_rows=[(r[0],int(r[1+phase]),int(r[3+phase]),int(r[5]),[(s[0],int(s[1]),int(s[2+phase]),int(s[4+phase]))for s in slots])for r,slots in frames]
  cell_rows=sorted((c[-1],int(c[phase]),*[int(c[k])for k in range(2,8)],int(c[8+phase]),int(c[10+phase]))for c in cells)
  marker_rows=[(m[1],cells[m[2]][-1],*m[3:])for m in markers if m[0]==phase]
  span_bytes=sorted(a[phase]+i for a in spans for i in range(a[2]));assert len(set(span_bytes))==len(span_bytes)
  result.append(dict(entry=header[phase],parameter=header[2+phase],mode=header[4],literal=header[5],sp=header[6+2*phase],fp=header[7+2*phase],arena=header[10:13],spans=span_bytes,frames=frame_rows,cells=cell_rows,markers=marker_rows,calls=[(c[2],int(c[phase]))for c in calls],controls=[tuple(c[1:])for c in controls if c[0]==phase],bridges=[tuple(b[1:])for b in bridges if b[0]==phase],reads=sorted((r[1],cells[r[2]][-1],*r[3:])for r in reads if r[0]==phase)))
 return result
def assert_identity(current,previous):
 now=phases(current);old=phases(previous)[1]
 for phase,p in enumerate(now):
  for key in old:assert p[key]==old[key],('source protocol identity',current,phase,key)
