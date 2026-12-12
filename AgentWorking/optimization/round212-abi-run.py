"""Direct actual-static-ABI word/count grid; assembler-owned endpoints and allocations."""
import importlib.util,json,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
sys.path.insert(0,'build/opt-after/round201/proof');from bind import assemble
w=Path('build/opt-after/round212');out=w/'abi'
tasks=[r for r in json.loads((w/'stage-prototype/profile-builds.json').read_text()) if r['changed']]
families=json.loads((w/'families/proof.json').read_text())['rows']
for name in ('a3-b0','a9-b773','a129-b65535'):
 r=next(r for r in families if r['name']==name);tasks.append(dict(compiler=name,workload='family',reference_artifact=r['images'][0],artifact=r['images'][1],source=r['source'],factor=r['factor'],bias=r['bias']))
rows=[]
for task in tasks:
 name=task['compiler']+'-'+task['workload'];folder=out/name;folder.mkdir(parents=True,exist_ok=True);images=[Path(task[key])for key in('reference_artifact','artifact')];asm=[assemble(phase,Path(str(p)+'.asm').read_text(),p,folder)for phase,p in zip(('old','new'),images)];owner='run'if task['workload']=='family'else'workload_run';private=('update','mix')if owner=='run'else('workload_update','workload_mix');plan=str(task.get('factor',9))+' '+str(task.get('bias',773))+'\n'
 for emission in asm:
  lab=emission['labels'];lines=emission['lines'];assert owner in lab;start=next(i for i,l in enumerate(lines)if l.strip()==owner+':');assert [l.strip()for l in lines[start+1:start+5]]==['ldx '+owner+'_seed+1','lda '+owner+'_seed','sta '+owner+'_state','stx '+owner+'_state+1'];done=next(i for i,l in enumerate(lines)if l.strip()=='while_0_done:');assert [l.strip()for l in lines[done+1:done+4]]==['ldx '+owner+'_state+1','lda '+owner+'_state','rts'];plan+=' '.join(map(str,[lab[owner],lab['while_0_top'],emission['pc'](done+3),lab[owner+'_seed'],lab[owner+'_count'],lab[owner+'_state'],lab[owner+'_i']]))+'\n'
 old=[s for s in asm[0]['inventory']['sections']if s['kind']!='code'and s['owner']not in ['function:'+p for p in private]];new=[s for s in asm[1]['inventory']['sections']if s['kind']!='code'and s['owner']not in ['function:'+p for p in private]];assert len(old)==len(new);spans=[]
 for a,b in zip(old,new):
  assert (a['owner'],a['kind'],a['size'],a['labels'])==(b['owner'],b['kind'],b['size'],b['labels']);
  if a['size']:spans.append([a['start'],b['start'],a['size']])
 plan+=str(len(spans))+'\n'+''.join(' '.join(map(str,s))+'\n'for s in spans)
 for emission in asm:
  import re
  accesses=[]
  # Every actual data read/write must match this independent assembler-bound operand.
  for i,line in enumerate(emission['lines']):
   m=re.fullmatch(r'\s*(lda|ldx|ldy|adc|sbc|and|ora|eor|cmp|cpx|cpy|bit|sta|stx|sty|inc|dec|asl|lsr|rol|ror) (\w+)(?:\+(\d+))?\s*',line)
   if not m or m[2]not in emission['labels']:continue
   op=m[1];accesses.append([emission['pc'](i),emission['labels'][m[2]]+int(m[3]or 0),int(op not in ('sta','stx','sty')),int(op in ('sta','stx','sty','inc','dec','asl','lsr','rol','ror'))])
  plan+=str(len(accesses))+'\n'+''.join(' '.join(map(str,row))+'\n'for row in accesses)
 path=folder/'plan.txt';path.write_text(plan);q=subprocess.run([str(out/'compare'),*map(str,images),str(path)],capture_output=True,text=True);(folder/'run.log').write_text(q.stdout+q.stderr);print(name,q.returncode,q.stdout.strip(),q.stderr.strip(),flush=True);q.check_returncode();rows.append(dict(name=name,source=task['source'],images=list(map(str,images)),proof=json.loads(q.stdout),spans=spans,files=[str(p)for e in asm for p in e['files']]+[str(path)]))
(out/'proof.json').write_text(json.dumps(dict(status='green',rows=rows,pairs=sum(r['proof']['pairs']for r in rows),method='Actual static ABI entry with real RAM arguments; all word seeds at count1 plus16 edge seeds at every byte count. Independent original iterative integer oracle; old actual state/index checked at each iteration. Exact raw AXYP/SP at first header, final return-load boundary and RTS; every actual operand read/write bound independently to its instruction/address, actual JSR return addresses, SP and PHA/PLA values (Peddle PLA direct-memory limitation checked at instruction boundary); retained assembler sections, external RAM and live caller stack. Private helper data excluded explicitly, requiring separate original-source/closed-edit certificate. Binary D-clear source domain; targeted endpoint proof, not complete retained-event proof.',sha256={str(p):digest(p)for p in[Path(__file__),out/'compare.cpp',out/'compare',*[Path(p)for r in rows for p in r['images']+r['files']]]}),indent=2)+'\n')
