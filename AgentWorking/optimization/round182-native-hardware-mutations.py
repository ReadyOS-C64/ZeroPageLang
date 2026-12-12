import json,os,re,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
from assignments import symbols
w=Path('build/opt-after/round182');n=w/'native';p=n/'hardware-mutations';p.mkdir(exist_ok=True)
original=w/'public/public-static-after.prg';text=Path(str(original)+'.asm').read_text();old='    pla\n    rts\n\n; zeropage_section_end owner=function:widened';assert text.count(old)==1
asm=p/'extra-stack.asm';asm.write_text(text.replace(old,'    pla\n    php\n    plp\n    rts\n\n; zeropage_section_end owner=function:widened'));image=p/'extra-stack.prg';lab=Path(str(image)+'.labels')
q=subprocess.run(['../zeropage-tooling/bin/64tass','--m65xx','--cbm-prg','--vice-labels','-l',str(lab),'-o',str(image),str(asm)],capture_output=True,text=True);log=p/'assemble.log';log.write_text(q.stdout+q.stderr);q.check_returncode()
labels=[symbols(original),symbols(image)];m=json.loads(Path(str(original)+'.zpmap.json').read_text());spans=[]
for section in m['sections']:
 if section['kind']=='code' or not section['size']:continue
 label=section['labels'][0];assert labels[0][label]==section['start'];spans.append((section['start'],labels[1][label],section['size']))
plan=p/'plan.txt';plan.write_text(' '.join(map(str,[*[l['widened']for l in labels],*[l['widened_value']for l in labels],15,1,0,0,0,0,0,0,0,len(spans),0]))+'\n'+''.join(' '.join(map(str,s))+'\n'for s in spans)+'0 0 0 0\n0\n')
q=subprocess.run([str(n/'compare-public'),str(original),str(image),str(plan)],capture_output=True,text=True);log2=p/'compare.log';log2.write_text(q.stdout+q.stderr);assert q.returncode==5,q.stderr
for reg in('A','X','Y','P'):
 a,b=map(int,re.search(reg+r'=(\d+)/(\d+)',q.stderr).groups());assert a==b,(reg,q.stderr)
a,b=map(int,re.search(r'result=(\d+) expected=(\d+)',q.stderr).groups());assert a==b and 'assignments_equal=1 calls_equal=1 bus_equal=1'in q.stderr
protocol=n/'hardware-protocol';r=subprocess.run([str(protocol)],capture_output=True,text=True);protocol_log=n/'hardware-protocol.log';protocol_log.write_text(r.stdout+r.stderr);r.check_returncode()
files=[Path(__file__),original,Path(str(original)+'.asm'),Path(str(original)+'.labels'),Path(str(original)+'.zpmap.json'),asm,image,lab,log,log2,plan,n/'compare-public.cpp',n/'compare-public',n/'hardware-protocol.cpp',protocol,protocol_log,n/'build-public-provenance.json']
(p/'proof.json').write_text(json.dumps(dict(status='green',mutation_cases=1,hardware_protocol_checks=8,method='Insert PHP/PLP into actual optimized public helper: return result, raw A/X/Y/P, generic call/return state and ordinary I/O remain equal, but complete hardware bytes/bus verification rejects the extra physical stack events. Eight focused protocol categories cover relocated real JSR bytes, PHA/PHP last writers, untouched and overwritten bytes, wrong JSR address/value, non-JSR writes and corrupted tagged RAM. Minimal marker-free direct-helper negative is intentional; normal source matrix separately retains full typed ownership.',sha256={str(f):digest(f)for f in files}),indent=2)+'\n');print('extra actual stack events rejected despite equal result/raw ABI; hardware protocols passed')
