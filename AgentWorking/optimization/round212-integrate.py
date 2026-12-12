from pathlib import Path
import shutil
w=Path('build/opt-after/round212');probe=Path('src/codegen/tass64/.r212_loop_probe.zig');target=probe.with_name('closed_word_recurrence.zig');assert not target.exists();target.write_text(probe.read_text())
p=Path('src/codegen/tass64/pipeline.zig');raw=p.read_text();assert raw==(w/'pipeline-before.zig').read_text();candidate=Path('src/codegen/tass64/.r212_pipeline.zig').read_text().replace('.r212_loop_probe.zig','closed_word_recurrence.zig');assert raw!=candidate;p.write_text(candidate)
# Keep original native inputs for backend guard regressions; source ASTs remain live.
testdata=Path('src/codegen/tass64/testdata');testdata.mkdir(exist_ok=True)
for name,compiler in [('primary','zeropage-static'),('default','zeropage-default-static')]:
 source=Path('build/opt-after/round211/production/profiles')/compiler/'nested/workload.prg.asm';shutil.copy2(source,testdata/('closed_word_recurrence_'+name+'.asm'))
tests=Path('src/.r212_machine_tests.zig').read_text();tests=tests.replace('const std = @import("std");\n','').replace('const parser = @import("parser.zig");','const parser = @import("../../parser.zig");').replace('const before = @import("codegen/tass64/pipeline.zig");','''const before = struct {
    fn emitProgram(a: std.mem.Allocator, program: ast.Program) ![]u8 {
        const policy = @import("reachability.zig").rootReason(program, program.findFunction("benchmark").?);
        return a.dupe(u8, if (policy != null) @embedFile("testdata/closed_word_recurrence_primary.asm") else @embedFile("testdata/closed_word_recurrence_default.asm"));
    }
};''').replace('const pass = @import("codegen/tass64/.r212_loop_probe.zig");','const pass = struct { const rewrite = @import("closed_word_recurrence.zig").rewrite; };');target.write_text(target.read_text()+'\n// Frozen R211 native inputs isolate machine guards from later pipeline choices.\n'+tests)
