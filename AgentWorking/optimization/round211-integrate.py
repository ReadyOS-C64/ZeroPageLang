from pathlib import Path
w=Path('build/opt-after/round211');root=Path('src/codegen/tass64')
for name,probe in [('commutative_operands.zig','.r211_commute_probe.zig'),('private_local_stores.zig','.r211_local_probe.zig'),('cfg_dead_values.zig','.r211_cfg_probe.zig'),('widening_carry.zig','.r211_carry_probe.zig')]:
 target=root/name
 if target.exists():assert target.read_bytes()==(w/(name[:-4]+'-before.zig')).read_bytes()
 (w/('candidate-'+name)).write_bytes((root/probe).read_bytes());target.write_bytes((root/probe).read_bytes())
p=root/'pipeline.zig';assert p.read_bytes()==(w/'pipeline-before.zig').read_bytes();s=(root/'.r211_pipeline_d.zig').read_text().replace('.r211_commute_probe.zig','commutative_operands.zig').replace('.r211_local_probe.zig','private_local_stores.zig').replace('.r211_carry_probe.zig','widening_carry.zig');s=s.replace('label=workload_step_input byte=1 register=a','label=workload_step_input byte=1 register=c');p.write_text(s)
