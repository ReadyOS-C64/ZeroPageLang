import os,subprocess
from pathlib import Path
w=Path('build/opt-after/round212');p=(w/'pipeline-before.zig').read_text();needle='''    if (carry_words) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    return optimized;''';assert needle in p
p=p.replace(needle,'''    if (carry_words) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    const recurrence = @import(".r212_loop_probe.zig").rewrite(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (recurrence) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    return optimized;''')
modules=[(Path('src/codegen/tass64/.r212_pipeline.zig'),p),(Path('src/codegen/.r212_tass64.zig'),Path('src/codegen/tass64.zig').read_text().replace('tass64/pipeline.zig','tass64/.r212_pipeline.zig')),(Path('src/.r212_cli.zig'),Path('src/cli.zig').read_text().replace('codegen/tass64.zig','codegen/.r212_tass64.zig')),(Path('src/.r212_main.zig'),Path('src/main.zig').read_text().replace('cli.zig','.r212_cli.zig'))]
for path,text in modules:path.write_text(text);(w/path.name.lstrip('.')).write_text(text)
q=subprocess.run(['../zeropage-tooling/bin/zig','build-exe',str(modules[-1][0]),'--sysroot','/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk','--libc',str(Path('build/opt-after/round137/libc-sdk26.txt').resolve()),'-femit-bin='+str(w/'zp64c-building')],capture_output=True,text=True,env=dict(os.environ,DEVELOPER_DIR='/Library/Developer/CommandLineTools'));(w/'prototype-build.log').write_text(q.stdout+q.stderr);q.check_returncode();os.replace(w/'zp64c-building',w/'zp64c-prototype');print('complete prototype CLI built')
