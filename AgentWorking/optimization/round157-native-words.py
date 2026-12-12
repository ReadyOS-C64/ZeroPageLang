import json,os,re,subprocess,sys
from pathlib import Path
if not __debug__:raise SystemExit('Verification requires assertions')
sys.path.insert(0,'scripts')
from optimization_report import digest
w=Path('build/opt-after/round157');n=w/'native';n.mkdir(exist_ok=True)
parts=['memory { region frames:c64 at 0xc800 size 256; stack in frames; image prg { address_limit=0xc000; } }'];functions=[]
for value in(0,0x100,0x7f00,0x8000,0x8100,0xff00,0x101,0xffff):
 for subtract,op in enumerate(('+','-')):
  name=('sub'if subtract else'add')+f'_{value:04x}';parts.append(f'fn {name}(value:u16) callconv(.static) u16 {{ return value {op} {value}; }}');functions.append((name,subtract,value,0))
parts+=['fn identity(value:u16) callconv(.stack) u16 { return value; }','fn generalAdd(value:u16) callconv(.stack) u16 { return identity(value)+256; }','fn generalSub(value:u16) callconv(.stack) u16 { return identity(value)-0x8000; }','fn nested(value:u16) callconv(.stack) u16 { return (identity(value)+1)+256; }','fn commuted(value:u16) callconv(.stack) u16 { return 256+identity(value); }','fn recursive(value:u16,depth:u8) callconv(.stack) u16 { if(depth==0){return value;} return recursive(value,depth-1)+256; }']
for name,callee,subtract,value in(('general_add','generalAdd(value)',0,256),('general_sub','generalSub(value)',1,0x8000),('nested_add','nested(value)',0,257),('commuted_control','commuted(value)',0,256),('recursive_add','recursive(value,3)',0,768)):
 parts.append(f'fn {name}(value:u16) callconv(.static) u16 {{ return {callee}; }}');functions.append((name,subtract,value,1))
parts.append('export fn main() void {'+''.join(f'_={name}(1);'for name,*_ in functions)+'}');source=n/'word-domain.zp64';source.write_text('\n'.join(parts)+'\n');images=[];maps=[];labs=[];files=[Path(__file__),n/'words.cpp',n/'words',source]
env=dict(os.environ,ZEROPAGE_64TASS=str(Path('../zeropage-tooling/bin/64tass').resolve()))
for phase in('before','after'):
 compiler=w/('zp64c-'+phase);p=n/('words-'+phase+'.prg');r=subprocess.run([str(compiler),'compile',str(source),'-o',str(p)],env=env,capture_output=True,text=True);assert r.returncode==0,r.stderr
 images.append(p);maps.append(json.loads(Path(str(p)+'.zpmap.json').read_text()));labs.append({m[2]:int(m[1],16)for line in Path(str(p)+'.labels').read_text().splitlines()if(m:=re.fullmatch(r'al ([0-9a-fA-F]+) \.(.+)',line))});files.append(compiler);files.extend(Path(str(p)+s)for s in('','.asm','.labels','.zpmap.json'))
for lab,p in zip(labs,images,strict=True):
 for name in('zeropage_stack_sp','zeropage_stack_fp'):
  lab[name]=int(re.search(r'(?m)^'+name+r' = \$([0-9a-fA-F]+)$',Path(str(p)+'.asm').read_text())[1],16)
def sections(m):return[x for x in m['sections']if x['kind']in('static_frame','scratch','data','bss','return_slot')and x['start']is not None and x['size']]
spans=[]
for a,b in zip(sections(maps[0]),sections(maps[1]),strict=True):
 assert[a[k]for k in('kind','owner','size','labels')]==[b[k]for k in('kind','owner','size','labels')];spans.append((a['start'],b['start'],a['size']))
plan=n/'words.txt';plan.write_text(' '.join(map(str,[len(spans),len(functions),labs[0]['zeropage_stack_sp'],labs[0]['zeropage_stack_fp'],labs[1]['zeropage_stack_sp'],labs[1]['zeropage_stack_fp']]))+'\n'+''.join(' '.join(map(str,s))+'\n'for s in spans)+''.join(' '.join(map(str,[name,labs[0][name],labs[1][name],labs[0][name+'_value'],labs[1][name+'_value'],subtract,value,general]))+'\n'for name,subtract,value,general in functions));files.append(plan)
r=subprocess.run([str(n/'words'),*map(str,images),str(plan)],capture_output=True,text=True);log=n/'words.log';log.write_text(r.stdout+r.stderr);assert r.returncode==0,(r.returncode,r.stderr);files.append(log)
proof=json.loads(r.stdout);assert len(proof['rows'])==21 and all(row['binary_oracles']==65536 for row in proof['rows'])
(n/'words-proof.json').write_text(json.dumps(dict(status='green',paired_calls=sum(row['cases']for row in proof['rows']),decimal_cases=sum(row['decimal_cases']for row in proof['rows']),binary_oracles=sum(row['binary_oracles']for row in proof['rows']),rows=proof['rows'],method='Actual paired CLI images with sixteen protected static add/sub roots across zero, page/sign/overflow limits and nonzero-low controls, plus five static roots entering complex/commuted/recursive software-stack expressions. Every 16-bit input in binary mode with independent integer oracles. Primitive decimal differential checks cover valid BCD low bytes for low-zero literals and all inputs for unchanged nonzero-low controls; general stack cases use the source D-clear ABI. Four hardware SP contexts, nonzero owned cells, initialized software SP/FP, exact A/X/Y/P/SP, full owner-relative static/scratch bytes and ordinary RAM including software-frame stores. Only executable image bytes and inactive hardware-stack bytes excluded; live caller bytes and peaks match.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n');print('word-domain native proof',len(proof['rows']),'functions',sum(row['cases']for row in proof['rows']),'pairs',flush=True)
