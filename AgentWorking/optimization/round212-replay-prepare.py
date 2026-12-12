"""Restore optional prototype shims without touching the production pipeline."""
import shutil
from pathlib import Path
w=Path('build/opt-after/round212');temporary=w/'temporary'
for p in temporary.rglob('*'):
 if not p.is_file():continue
 target=Path(p.relative_to(temporary));target.parent.mkdir(parents=True,exist_ok=True)
 if target.exists():assert target.read_bytes()==p.read_bytes(),target
 else:shutil.copy2(p,target)
# Raw machine tests explicitly use R211 input, independently of current production.
raw=Path('src/.r212_machine_tests.zig');raw.write_text(raw.read_text().replace('codegen/tass64/pipeline.zig','codegen/tass64/.r212_before.zig'));Path('src/codegen/tass64/.r212_before.zig').write_bytes((w/'pipeline-before.zig').read_bytes())
print('R212 optional prototype shims restored; production untouched')
