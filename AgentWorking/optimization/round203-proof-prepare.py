"""Fork proof tools for explicit widths; never edit prior evidence."""
from pathlib import Path
old=Path('build/opt-after/round202/proof');new=Path('build/opt-after/round203/proof')
s=(old/'alias_shape.py').read_text().replace('width=2(?: read_mask=(1))?', 'width=([12])(?: read_mask=(1))?').replace('label=(\\w+) width=2$', 'label=(\\w+) width=([12])$')
s=s.replace('kind,caller,owner,binding,label,actual,low=m.groups();', 'kind,caller,owner,binding,label,actual,width,low=m.groups();width=int(width);')
s=s.replace("and(kind=='byte_alias')==bool(low)", "and(kind=='byte_alias')==bool(low)and(not low or width==2)")
s=s.replace('read_mask=1 if low else 3,line=i', 'read_mask=1 if low or width==1 else 3,width=width,line=i')
s=s.replace("and old[i].strip()==r['label']+':'and not r['allocation']", "and int(m[4])==r['width']and old[i].strip()==r['label']+':'and not r['allocation']")
s=s.replace("old[i+1].strip()=='.word 0'", "old[i+1].strip()==('.word 0'if r['width']==2 else'.byte 0')")
s=s.replace("len(r['stores'])==2 and[s[2]for s in r['stores']]==[0,1]and r['stores'][1][0]==r['stores'][0][0]+1", "len(r['stores'])==r['width']and[s[2]for s in r['stores']]==list(range(r['width']))and(r['width']==1 or r['stores'][1][0]==r['stores'][0][0]+1)")
(new/'alias_shape.py').write_text(s)
s=(old/'certify.py').read_text().replace('address+2','address+c[\'width\']')
s=s.replace("roots[label]['type_kind']=='u16'and roots[label]['width']==2", "roots[label]['width']==r['width']and roots[label]['type_kind']in(('u16',)if r['width']==2 else('u8','i8','bool'))")
s=s.replace("roots[r['actual']]['type_kind']=='u16'and roots[r['actual']]['width']==2", "roots[r['actual']]['type_kind']==roots[label]['type_kind']and roots[r['actual']]['width']==r['width']")
s=s.replace('current=label;mask=3','current=label;mask=(1<<r[\'width\'])-1').replace('logical_width=2','logical_width=r[\'width\']')
s=s.replace("old_target+2<=actual[0]or actual[0]+2<=old_target", "old_target+r['width']<=actual[0]or actual[0]+r['width']<=old_target")
s=s.replace("first+1<spans[0][0]", "first+r['width']-1<spans[0][0]")
needle=";high=lines[0][first-2].strip();assert high=="
s=s.replace(needle,"\n  if r['width']==2:\n   high=lines[0][first-2].strip();assert high==")
s=s.replace("old_target+2", "old_target+r['width']").replace("actual[0]+2", "actual[0]+r['width']").replace('full_logical_width=2',"full_logical_width=r['width']")
(new/'certify.py').write_text(s)
s=(old/'compare.cpp').read_text();needle='unsigned oracle(unsigned mode,unsigned seed,unsigned count,unsigned literal){';assert s.count(needle)==1
s=s.replace(needle,needle+'''if(mode==20||mode==21){unsigned value=seed&255,sample=seed>>8;for(unsigned i=0;i<count;++i){unsigned x=(sample+9*i)&255;value+=mode==20?(x<64?3:x<160?17:29):x+(x<128?40:54);}return value&255;}''');(new/'compare.cpp').write_text(s)
s=(old/'source-asts.py').read_text().replace('round202','round203')
start=s.index("for group in(");end=s.index("raw=Path(",start)
s=s[:start]+"rows=[r for r in json.loads((w/'byte-canonical/byte-builds.json').read_text())if r['compiler'].endswith('-static')]\n"+s[end:]
s=s.replace("r['compiler']+'-ast.json'", "r['workload']+'-ast.json'").replace("profile=r['compiler']", "profile=r['workload']")
(new/'source-asts.py').write_text(s)
