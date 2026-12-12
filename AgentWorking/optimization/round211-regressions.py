import os,subprocess
from pathlib import Path
w=Path('build/opt-after/round211');baseline=Path('src/codegen/tass64/.r211_baseline_pipeline.zig');baseline.write_bytes((w/'pipeline-before.zig').read_bytes())
raw=r'''const std=@import("std");const parser=@import("parser.zig");const pipeline=@import("codegen/tass64/PIPELINE");
test "r211 regression complete carry argument retains original word type"{
 const a=std.testing.allocator;const src=try std.Io.Dir.cwd().readFileAlloc(std.testing.io,"examples/benchmarks/calls/leaf_static.zp64",a,.limited(1024*1024));defer a.free(src);const p=try parser.parseSource(a,src);defer p.deinit(a);const text=try pipeline.emitProgram(a,p.program);defer a.free(text);try std.testing.expect(std.mem.indexOf(u8,text,"label=workload_step_input byte=1 register=c")!=null);try std.testing.expect(p.program.findFunction("workload_step").?.params[1].ty==.u16);
}
test "r211 regression all three real mutable local assignments retain actual publications"{
 const a=std.testing.allocator;const raw=try std.Io.Dir.cwd().readFileAlloc(std.testing.io,"examples/benchmarks/calls/nested_static.zp64",a,.limited(1024*1024));defer a.free(raw);const src=try std.mem.replaceOwned(u8,a,raw,"fn benchmark() callconv(.static)","fn benchmark()");defer a.free(src);const p=try parser.parseSource(a,src);defer p.deinit(a);const text=try pipeline.emitProgram(a,p.program);defer a.free(text);try std.testing.expect(std.mem.indexOf(u8,text,"\nworkload_update_delta:\n")==null);try std.testing.expectEqual(@as(usize,3),std.mem.count(u8,text,"owner=workload_update binding=delta label=workload_update_delta byte=1 register=x"));try std.testing.expect(p.program.findFunction("workload_update").?.body[0].var_decl.mutable);
}
'''
for name,filename in [('red','.r211_baseline_pipeline.zig'),('green','pipeline.zig')]:
 text=raw.replace('PIPELINE',filename);source=Path('src/.r211_regressions.zig');source.write_text(text);(w/('regressions-'+name+'.zig')).write_text(text);q=subprocess.run(['../zeropage-tooling/bin/zig','test',str(source),'--test-filter','r211 regression','--sysroot','/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk','--libc',str(Path('build/opt-after/round137/libc-sdk26.txt').resolve())],capture_output=True,text=True,env=dict(os.environ,DEVELOPER_DIR='/Library/Developer/CommandLineTools'));(w/('unit-'+name+'.log')).write_text(q.stdout+q.stderr);assert(q.returncode!=0 and'TestUnexpectedResult'in q.stderr)if name=='red'else(q.returncode==0 and'All 2 tests passed'in q.stderr)
print('two emitted pipeline regressions red before / green after')
