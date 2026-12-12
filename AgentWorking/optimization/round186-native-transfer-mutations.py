"""Falsify byte/NZ transfer premises on actual original leaf code."""
import copy,json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
from entry_audit import audit,bind
from assignments import symbols
w=Path('build/opt-after/round186');n=w/'native';prototype='--prototype'in sys.argv;rows=[];files=[Path(__file__),n/'entry_audit.py',n/'arena_addresses.py',n/'legacy_shift_audit.py']
for profile,index,compiler in(('primary',1,'zeropage-static'),('default',7,'zeropage-default-static')):
 old=Path('build/opt-after/round184/calls/artifacts/zeropage-static/leaf/workload.prg')if profile=='primary'else Path('build/opt-after/round184/controls-after/zeropage-default-static/leaf.prg');new=w/'prototype'/(str(index)+'.prg')if prototype else(w/'calls/artifacts/zeropage-static/leaf/workload.prg'if profile=='primary'else w/'controls-after/zeropage-default-static/leaf.prg');images=[old,new];texts=[Path(str(p)+'.asm').read_text()for p in images];labels=list(map(symbols,images));maps=[json.loads(Path(str(p)+'.zpmap.json').read_text())for p in images];catalog_path=w/'prototype'/(profile+'-'+compiler+'-leaf-parameters.json')if prototype else n/(profile+'-'+compiler+'-leaf-parameters.json');catalog=json.loads(catalog_path.read_text());good=bind(texts,labels,maps,catalog);assert good['register_transfers']==1
 selected=audit(*texts)['entry_plans'][0]['old_line'];assert texts[0].splitlines()[selected-1:selected+1]==['    clc','    tay'];producer=max(i for i,line in enumerate(texts[0].splitlines()[:selected])if line.strip()=='tya')
 for kind in ('public','foreign-root','image-observer','physical-observer','byte-clobber','wrong-transfer','live-NZ','literal-live-NZ','entry-label','unknown-memory','missing-producer','non-transfer-edit','one-edge-byte','one-edge-NZ'):
  c=copy.deepcopy(catalog);lines=[t.splitlines()for t in texts]
  if kind=='public':c['closed_program']=False
  elif kind=='foreign-root':c['functions'][0]['root_reason']='module_export'
  elif kind=='image-observer':c['image_unobserved']=False
  elif kind=='physical-observer':c['stack_unobserved']=False
  elif kind=='wrong-transfer':lines[0][selected]='    tax'
  elif kind=='missing-producer':del lines[1][producer]
  elif kind=='non-transfer-edit':lines[1][selected-1]='    sec'
  else:
   before=[];after=[]
   if kind=='byte-clobber':before=['    lda #7']
   elif kind=='live-NZ':before=['    cmp #1'];after=['    php','    plp']
   elif kind=='literal-live-NZ':before=['    ldy #7','    lda #7','    cmp #1'];after=['    php','    plp']
   elif kind=='entry-label':before=['zeropage_mut_entry:']
   elif kind=='unknown-memory':before=['    lda (zeropage_ptr_tmp),y']
   elif kind in ('one-edge-byte','one-edge-NZ'):
    before=['    bcc zeropage_mut_change','    jmp zeropage_mut_join','zeropage_mut_change:','    lda #7'if kind=='one-edge-byte'else'    cmp #1','zeropage_mut_join:'];after=['    php','    plp']if kind=='one-edge-NZ'else[]
   for phase in (0,1):
    at=selected if phase==0 else selected
    # New raw stream omits only selected TAY; both common insertion points
    # therefore use selected before the omission and selected after it.
    lines[phase][at+(1 if phase==0 else 0):at+(1 if phase==0 else 0)]=after
    lines[phase][at:at]=before
  changed=['\n'.join(l)+'\n'for l in lines]
  try:bind(changed,labels,maps,c)
  except (AssertionError,KeyError)as error:rows.append(dict(profile=profile,mutation=kind,detected=True,reason=str(error)))
  else:raise AssertionError(('false transfer certificate accepted',profile,kind))
 files.extend([catalog_path,*[Path(str(p)+s)for p in images for s in ('','.asm','.labels','.zpmap.json')]])
out=w/'prototype-negative'if prototype else n/'transfer-mutations';out.mkdir(exist_ok=True)
(out/'proof.json').write_text(json.dumps(dict(status='green',prototype=prototype,mutation_cases=len(rows),rows=rows,method='Actual static leaf transfer edit in both entry profiles. Alter common byte/flag premises while retaining exact whole-transfer edit, force live NZ through PHP and test equal literals after CMP. Reject unknown memory, one-edge/entry labels, missing producer, wrong transfer and unrelated raw edits. Public/foreign/image/physical roots remain guarded. No production value certificate is used.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n');print(len(rows),'false transfer certificates rejected')
