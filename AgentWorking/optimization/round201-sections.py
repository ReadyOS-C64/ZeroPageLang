from pathlib import Path
p=Path('build/opt-after/round200/sections.py').read_text().replace('round200','round201');exec(compile(p,__file__,'exec'))
