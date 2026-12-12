"""Restore optional R213 prototype/unit shims without changing production sources."""
import shutil
from pathlib import Path
w=Path('build/opt-after/round213')
for p in (w/'temporary').rglob('*'):
 if not p.is_file():continue
 target=Path(p.relative_to(w/'temporary'));target.parent.mkdir(parents=True,exist_ok=True)
 if target.exists():assert target.read_bytes()==p.read_bytes(),target
 else:shutil.copy2(p,target)
print('R213 optional shims restored; production pipeline unchanged')
