"""Separate commute+late-parameter candidate, leaving installed R204 intact."""
import os,shutil,subprocess
from pathlib import Path
w=Path('build/opt-after/round205')
for source,name in[('src/codegen/tass64/.r205_commute_probe.zig','commute-prototype.zig'),('src/codegen/tass64/.r205_values_probe.zig','values-prototype.zig')]:shutil.copy2(source,w/name)
raw=Path('src/cli.zig').read_text();needle='''    return tass64.emitProgramWithOptions(allocator, loaded.program, options) catch |err| {
        try renderLowerError(path, err, stderr);
        return err;
    };
''';assert raw.count(needle)==1
raw=raw.replace(needle,'''    const before = tass64.emitProgramWithOptions(allocator, loaded.program, options) catch |err| {
        try renderLowerError(path, err, stderr);
        return err;
    };
    defer allocator.free(before);
    const commuted = (try @import("codegen/tass64/.r205_commute_probe.zig").rewrite(allocator, loaded.program, before)) orelse return try allocator.dupe(u8, before);
    defer allocator.free(commuted);
    return (try @import("codegen/tass64/private_local_stores.zig").rewriteLateParametersWithStorage(allocator, loaded.program, commuted)) orelse try allocator.dupe(u8,commuted);
''');raw+=Path('src/main.zig').read_text().replace('const std = @import("std");','').replace('const cli = @import("cli.zig");','').replace('cli.run(','run(');shim=Path('src/.r205_compiler_probe.zig');assert not shim.exists();shim.write_text(raw);(w/'probe-cli.zig').write_text(raw)
try:
 q=subprocess.run(['../zeropage-tooling/bin/zig','build-exe',str(shim),'-lc','--sysroot','/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk','--libc',str(Path('build/opt-after/round137/libc-sdk26.txt').resolve()),'-femit-bin='+str(w/'zp64c-prototype')],env=dict(os.environ,DEVELOPER_DIR='/Library/Developer/CommandLineTools'),capture_output=True,text=True);(w/'probe-cli-build.log').write_text(q.stdout+q.stderr);q.check_returncode()
finally:shim.unlink()
