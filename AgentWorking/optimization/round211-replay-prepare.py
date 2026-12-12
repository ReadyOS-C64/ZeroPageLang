from pathlib import Path
w=Path('build/opt-after/round211');root=Path('src/codegen/tass64')
for name,target in [('commutative_operands.zig','.r211_commute_probe.zig'),('private_local_stores.zig','.r211_local_probe.zig'),('cfg_dead_values.zig','.r211_cfg_probe.zig'),('widening_carry.zig','.r211_carry_probe.zig')]:
 p=root/target;data=(w/('candidate-'+name)).read_bytes();assert not p.exists()or p.read_bytes()==data;p.write_bytes(data)
