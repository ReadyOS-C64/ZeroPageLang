import collections,json,re
from pathlib import Path
w=Path('build/opt-after/round266');old=Path('build/opt-after/round265');data=json.loads((old/'prototype-images.json').read_text());results=[]
for row in data['rows']:
 kind=row['name'];source=Path('build/opt-after/round264/applications')/f'tictactoe_{kind}-after.prg.zpmap.json';meta=json.loads(source.read_text());code=[s for s in meta['sections']if s['kind']=='code'and s['start']is not None];ins={r[1]:r[4]for r in row['instructions']}
 for mode in ['renderer','keys']:
  prof={int(t[1]):(int(t[2]),int(t[3]))for l in (w/f'{kind}-{mode}.log').read_text().splitlines()if (t:=l.split())and t[0]=='profile'};owners=collections.Counter();opcodes=collections.Counter();pointer=collections.Counter()
  for pc,(n,cy) in prof.items():
   owner=next((s['owner']for s in code if s['start']<=pc<s['end']),'runtime');owners[owner]+=cy;txt=ins.get(pc,'external');opcodes[txt.split()[0]]+=cy
   if re.fullmatch(r'(?:lda|ldx|ldy) (?:recordSnapshot|applyMove|handleKey|applyAiIfNeeded|chooseAiMove)_game(?:\+1)?',txt):pointer[owner]+=2*n
  total=sum(c for n,c in prof.values());top=[dict(pc=p,instruction=ins.get(p,'external'),visits=n,cycles=c)for p,(n,c)in sorted(prof.items(),key=lambda v:-v[1][1])[:35]]
  result=dict(name=kind,mode=mode,total_profile_cycles_including_external_call=total,owner_cycles=dict(owners.most_common()),opcode_cycles=dict(opcodes.most_common()),hypothetical_owned_game_load_saving=dict(pointer),top_instructions=top);results.append(result)
  print(kind,mode,'total',total,'game pointer ideal saving',sum(pointer.values()),'percent',round(100*sum(pointer.values())/total,3));print('owners',owners.most_common(8))
  if mode=='renderer':print('hot',[(r['instruction'],r['visits'],r['cycles'])for r in top[:16]])
(w/'profile-analysis.json').write_text(json.dumps(dict(status='green actual profiles; savings are estimates only',rows=results),indent=2)+'\n')
