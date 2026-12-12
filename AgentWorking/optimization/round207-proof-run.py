"""Actual pointer-value/publication, retained CPU, effective RAM and hardware replay."""
import json,re,subprocess,sys
from pathlib import Path
from certify import instruction,PUB
sys.path.insert(0,'build/opt-after/round201/proof');from bind import assemble
sys.path.insert(0,'scripts');from optimization_report import digest
from call_calibration_protocol import oracle as word_oracle
from byte_call_protocol import oracle as byte_oracle
from parameter_alias_protocol import oracle as xor_oracle
w=Path('build/opt-after/round207');out=w/'proof';rows=[];files=[Path(__file__),out/'compare.cpp',out/'compare',out/'build.log',out/'static-proof.json'];static=json.loads((out/'static-proof.json').read_text())
def cases(workload):
 edges=(0,1,127,128,255,256,257,32767,32768,33023,33024,33025,65279,65280,65534,65535)
 for seed,count in [(s,1)for s in range(65536)]+[(s,c)for s in edges for c in range(256)]:
  if workload.startswith('byte_'):
   inputs=[seed&255,seed>>8,count,0];expected=byte_oracle(workload,seed&255,seed>>8,count)
  elif workload=='branch':
   sample=(seed^(seed>>8)^count)&255;inputs=[seed&255,seed>>8,sample,count];expected=word_oracle(workload,seed,count,sample)
  else:
   inputs=[seed&255,seed>>8,count,0];expected=xor_oracle(seed,count)if workload=='xor'else word_oracle(workload,seed,count)
  yield [*inputs,count,expected]
for row in static['rows']:
 folder=Path(row['certificate']).parent;cert=json.loads(Path(row['certificate']).read_text());inventory=json.loads(Path(cert['inventory']).read_text());images=list(map(Path,cert['images']));texts=[Path(str(p)+'.asm').read_text()for p in images];asm=[assemble('phase-'+str(ph),text,images[ph],folder)for ph,text in enumerate(texts)];labels=[s['labels']for s in asm];cells=list(cert['fresh'].values());cell_ids={r['label']:i for i,r in enumerate(cells)};markers=[];edges=[];checks=[];called=sorted(set(re.findall(r'(?m)^\s*jsr (\w+)\s*$',texts[0])));assert called==sorted(set(re.findall(r'(?m)^\s*jsr (\w+)\s*$',texts[1])));targets=[[labels[0][n],labels[1][n],i]for i,n in enumerate(called)];removed={s[0]for c in cells for s in c['stores']}
 for phase,a in enumerate(asm):
  lines=a['lines'];label_lines={s.strip()[:-1]:i for i,s in enumerate(lines)if re.fullmatch(r'\w+:',s.strip())};pc=a['pc']
  for i,line in enumerate(lines):
   text=line.strip();m=re.search(r'\bregister=([axy])\b',text)if text.startswith(';')else None
   if m:
    fields=dict(t.split('=',1)for t in text.split()[2:]if'='in t)
    if phase==1 and fields.get('label')in cell_ids:
     ci=cell_ids[fields['label']];assert PUB.fullmatch(text);markers.append([phase,pc(i),i,1,ci,int(fields['byte']),'axy'.index(m[1])])
    else:markers.append([phase,pc(i),i,2,i,0,'axy'.index(m[1])])
   if text.startswith('; zeropage_inline_begin function=')or text.startswith('; zeropage_inline_end function='):markers.append([phase,pc(i),i,3,i,0,0])
   item=instruction(line)
   if not item:continue
   op,arg=item
   if phase==1 or i not in removed:checks.append([phase,pc(i),i])
   if op in('jmp','jsr','bcc','bcs','beq','bne','bmi','bpl','bvc','bvs'):assert arg in label_lines;edges.append([phase,pc(i),labels[phase][arg],label_lines[arg]])
 stack=inventory['stack'];base=stack['base']if stack else 0;capacity=stack['size']if stack else 0;equates=[]
 for symbol in('zeropage_stack_sp','zeropage_stack_fp'):
  found=[re.findall(r'(?m)^'+symbol+r' = \$([0-9a-fA-F]+)$',t)for t in texts];assert found[0]==found[1];equates.append(int(found[0][0],16)if found[0]else 0)
 assert bool(stack)==bool(equates[0])
 for symbol,key in zip(equates,('sp','fp')):
  if stack:assert symbol==stack['zp'][key]
 header=[labels[0]['benchmark'],labels[1]['benchmark'],*equates,base,capacity,len(cert['spans']),len(cells),len(markers),len(targets),len(edges),len(checks),69632];text=' '.join(map(str,header))+'\n'+''.join(' '.join(map(str,s))+'\n'for s in cert['spans'])
 for c in cells:text+=' '.join(map(str,[c['old_address'],c['literal'],asm[0]['pc'](c['stores'][0][0]),asm[0]['pc'](c['stores'][1][0])]))+'\n'
 for group in(markers,targets,edges,checks):text+=''.join(' '.join(map(str,r))+'\n'for r in group)
 text+=''.join(' '.join(map(str,r))+'\n'for r in cases(row['workload']));plan=folder/'plan.txt';plan.write_text(text);q=subprocess.run([str(out/'compare'),*map(str,images),str(plan)],capture_output=True,text=True);log=folder/'run.log';log.write_text(q.stdout+q.stderr);q.check_returncode();observed=json.loads(q.stdout);assert observed['pairs']==69632 and observed['pointer_cells']==row['pointer_slots'];rows.append(dict(profile=row['profile'],workload=row['workload'],observed=observed,certificate=row['certificate'],plan=str(plan)));files.extend([plan,log,Path(row['certificate']),Path(cert['inventory']),*[Path(str(p)+ext)for p in images for ext in('','.asm','.labels','.zpmap.json')]])
 for s in asm:files+=s['files']
 print(row['profile'],row['workload'],observed,flush=True)
assert len(rows)==21
(out/'source-proof.json').write_text(json.dumps(dict(status='green',source_pairs=sum(r['observed']['pairs']for r in rows),rows=rows,method='Actual MOS6510 Peddle before/after executions for all21 changed static/stack profiles, every65536 word seed (or byte seed/sample pair) at count1 plus16edges/all256counts each. Independent integer oracles, original full pointer type/literal certificates and actual old RAM writes/new register publications prove all pointer values. Every retained instruction raw A/X/Y/P/SP is compared by original line identity, as are ordered existing source-register publications/logical CPU boundaries, all effective data reads with actual callback values and canonical object-byte addresses, all nonpointer writes, raw physical calls/root CPU, actual hardware events and mapped/external RAM. New pointer shadow observations never supply CPU inputs. Every actual read/other write aliasing removed pointer storage rejects. Validated real JSR return-address bytes normalize only code relocation identities. Ordinary discarded opcode/address fetches are not source data reads; hardware/MMIO callbacks remain observed, subject to pinned Peddle PLA callback limit. D-clear source domain, four rotating SPs; not an all-word-pair/register/status/SP Cartesian grid or a general independent static pointer-range theorem.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n')
