"""Retain exact R270 source bytes; inverse changes must match saved baseline hashes."""
import json,hashlib,shutil
from pathlib import Path
w=Path('build/opt-after/round271');dest=w/'before-sources';dest.mkdir(exist_ok=True);old=json.load(open('AgentWorking/optimization/round270-loop-word-high-arguments.json'));new=json.load(open(w/'build-proof.json'));rows=[]
for name,h in old['production_sha256'].items():
 if new['production_sha256'].get(name)==h:continue
 raw=Path(name).read_text()
 if name=='src/root.zig':raw=Path('AgentWorking/optimization/round270-code-root.zig').read_text()
 elif name.endswith('pipeline.zig'):
  a=raw.index('pub fn emitBeforeRecurrenceInlineForTest(');b=raw.index('pub fn emitBeforeStackRegisterPacketsForTest',a);raw=raw[:a]+raw[b:];raw=raw.replace('before_stack_packets, before_recurrence_inline, final','before_stack_packets, final');a=raw.index('    if (@import("builtin").is_test and stop == .before_recurrence_inline)');b=raw.index('    return optimized;',a);raw=raw[:a]+raw[b:]
 elif name.endswith('selector_word_add.zig'):
  raw=raw.replace(', tail: ?CertifiedTail) bool {', ') bool {');a=raw.index('                // A consumer supplies this ONLY');b=raw.index('                if (layout.tokenPresent',a);raw=raw[:a]+raw[b:];raw=raw.replace('pub const CertifiedTail = struct { raw: usize, owner: []const u8 };\n\n','');a=raw.index('pub fn guardedLookups(');b=raw.index('    var arena =',a);sig=raw[a:raw.index('\n',a)+1];raw=raw[:a]+sig+raw[b:];raw=raw.replace('function.name, lo, hi, tail)','function.name, lo, hi)').replace('function.name, start, end, null)','function.name, start, end)')
 elif name in ['src/loop_word_recurrence_tests.zig','src/word_recurrence_continuation_tests.zig']:raw=raw.replace('pipeline.emitBeforeRecurrenceInlineForTest(', 'pipeline.emitProgram(')
 else:raise AssertionError(name)
 assert hashlib.sha256(raw.encode()).hexdigest()==h,(name,'baseline recovery mismatch');path=dest/name;path.parent.mkdir(parents=True,exist_ok=True);path.write_text(raw);rows.append(dict(source=name,archived=str(path),sha256=h))
assert len(rows)==5;(w/'before-source-proof.json').write_text(json.dumps(dict(status='green',rows=rows,method='Exact byte recovery of every changed pre-existing R270 production source, each independently matching its saved R270 SHA256. All other pre-existing production files remain exact; two new R271 files have no pre-R271 stand-in. No baseline working source was edited.'),indent=2)+'\n');print('Retained five exact changed-before source snapshots',flush=True)
