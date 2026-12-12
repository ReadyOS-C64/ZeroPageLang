import json,os,re,subprocess,sys
from pathlib import Path
if not __debug__:raise SystemExit('Verification requires assertions')
sys.path.insert(0,'scripts')
from optimization_report import digest
w=Path('build/opt-after/round153');n=w/'native';env=dict(os.environ,ZEROPAGE_64TASS=str(Path('../zeropage-tooling/bin/64tass').resolve()));files=[Path(__file__),n/'compare.cpp',n/'compare'];rows=[]
def labels(p):return{m[2]:int(m[1],16)for l in Path(str(p)+'.labels').read_text().splitlines()if(m:=re.fullmatch(r'al ([0-9a-fA-F]+) \.(.+)',l))}
for name,source,target in(('ordinary',0xc100,0xc310),('crossing',0xc1ff,0xc3ff),('near-end',0xc2fe,0xc400),('input-crossing',0xc2ff,0xc4fe)):
 s=n/(name+'.zp64');s.write_text(f'''memory {{
    region inputs: c64 at {source} size 2;
    region outputs: c64 at {target} size 2;
    image prg {{ address_limit = 0xc000; }}
}}
fn transfer() callconv(.static) u16 {{
    const input: *volatile u16 = @ptrFromInt({source});
    const output: *volatile u16 = @ptrFromInt({target});
    output.* = input.*;
    return input.*;
}}
export fn main() void {{ _ = transfer(); }}
''');files.append(s);prgs=[];maps=[];lab=[]
 for phase in('before','after'):
  p=n/(name+'-'+phase+'.prg');compiler=w/('zp64c-before'if phase=='before'else'zp64c-final');r=subprocess.run([str(compiler),'compile',str(s),'-o',str(p)],env=env,capture_output=True,text=True);assert r.returncode==0,r.stderr;prgs.append(p);maps.append(json.loads(Path(str(p)+'.zpmap.json').read_text()));lab.append(labels(p));files.extend([compiler,*[Path(str(p)+f)for f in('','.asm','.labels','.zpmap.json')]])
  assert '\ntransfer:\n' in Path(str(p)+'.asm').read_text()
 oldasm,newasm=[Path(str(p)+'.asm').read_text()for p in prgs]
 assert oldasm.count('    pha\n')==2 and '    pha\n'not in newasm,(name,oldasm,newasm)
 def sections(m):return[r for r in m['sections']if r['kind']!='code'and r['size']and r['start']is not None]
 spans=[]
 for a,b in zip(sections(maps[0]),sections(maps[1]),strict=True):
  assert[a[k]for k in('owner','kind','size','labels')]==[b[k]for k in('owner','kind','size','labels')];spans.append([a['start'],b['start'],a['size']])
 plan=n/(name+'.txt');plan.write_text(' '.join(map(str,[lab[0]['transfer'],lab[1]['transfer'],source,target,len(spans)]))+'\n'+''.join(' '.join(map(str,span))+'\n'for span in spans));files.append(plan)
 r=subprocess.run([str(n/'compare'),*map(str,prgs),str(plan)],capture_output=True,text=True);(n/(name+'.log')).write_text(r.stdout+r.stderr);assert r.returncode==0,(name,r.returncode,r.stderr,r.stdout)
 proof=json.loads(r.stdout);assert proof['pairs']==131072 and proof['decimal_pairs']==65536 and proof['elided_output_ram_reads']==262144 and proof['cycles_saved_per_call']>0;rows.append(dict(name=name,source_address=source,target_address=target,prg_bytes=[p.stat().st_size for p in prgs],observed=proof));print(name,proof,flush=True)
(n/'proof.json').write_text(json.dumps(dict(status='green',paired_calls=sum(r['observed']['pairs']for r in rows),rows=rows,method='Actual compiler-produced explicitly static transfer entries. Every word input in both decimal modes, varied initial registers/status/hardware SP and nonzero preseeded writable cells. Exact A/X/Y/P/SP, independent returned/stored word oracle, live caller RAM and owner-relative non-code storage. Input read sequence (including crossing dummy reads) is identical; exactly the two output ordinary-RAM dummy reads disappear and low/high writes retain order. Only the single inactive spill byte is normalized after verifying its before/after content.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n')
