import contextlib,io,json,runpy,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
w=Path('build/opt-after/round199');out=Path('AgentWorking/optimization');main=out/'round199-compiler-comparison.json';r=json.loads(main.read_text());hashes=dict(r['sha256']);hashes.update(r['prototype']['sha256'])
for p,sha in hashes.items():assert digest(p)==sha,p
for s in r['source_archive']:assert digest(s['source'])==s['sha256']==digest(s['archive'])
with contextlib.redirect_stdout(io.StringIO()):runpy.run_path(str((w/'record.py').resolve()),run_name='__main__')
assert json.loads(main.read_text())==r
pub=[]
for name in('AgentWorking/COMPILER_COMPARISON_R199.md','AgentWorking/BRANCHING_INLINE_DESIGN_R199.md','AgentWorking/NEXT_FEATURE_PLAN.md','AgentWorking/LEARNINGS.md','AgentWorking/OPTIMIZATION_FINDINGS.md','AgentWorking/SESSION_NOTES.md','examples/benchmarks/calls/README.md'):
 p=Path(name);archive=out/('round199-publication-'+name.replace('/','-'));text=p.read_text()
 if archive.exists():assert archive.read_text()==text
 else:archive.write_text(text)
 pub.append(dict(source=name,archive=str(archive),sha256=digest(archive)))
audit=dict(status='green',evidence_hashes=len(hashes),source_archives=len(r['source_archive']),exact_record_replay=True,compiler_changed=False,compiler_sha256=r['compiler_sha256'],publication=pub,sha256={str(main):digest(main),str(Path(__file__)):digest(Path(__file__))})
text=json.dumps(audit,indent=2)+'\n';(w/'final-audit.json').write_text(text);p=out/'round199-final-audit.json'
if p.exists():assert p.read_text()==text
else:p.write_text(text)
print(len(hashes),'evidence hashes;',len(r['source_archive']),'source archives; exact replay/publication green; production compiler unchanged')
