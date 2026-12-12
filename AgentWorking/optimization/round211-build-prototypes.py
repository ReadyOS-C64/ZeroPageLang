"""Build real CLI pipelines for isolated A, A+B and A+B+C measurements."""
import os,subprocess,sys
from pathlib import Path
w=Path('build/opt-after/round211');stages=sys.argv[1:]or['a','b'];pipeline=(w/'pipeline-before.zig').read_text();facade=Path('src/codegen/tass64.zig').read_text();cli=Path('src/cli.zig').read_text();main=Path('src/main.zig').read_text()
for stage in stages:
 p=pipeline.replace('@import("commutative_operands.zig")','@import(".r211_commute_probe.zig")')
 if stage in('b','c','d'):
  p=p.replace('@import("private_local_stores.zig")','@import(".r211_local_probe.zig")')
  needle='''    const readonly_arguments = @import("readonly_argument_loads.zig").rewrite(allocator, program, optimized)''';assert needle in p
  p=p.replace(needle,'''    const late_constants = private_local_stores.rewriteLateConstLocalsWithStorage(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (late_constants) |text| {
        allocator.free(optimized);
        optimized = text;
    }
'''+needle)
 if stage in('c','d'):
  needle='''    if (readonly_arguments) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    return optimized;''';assert needle in p
  p=p.replace(needle,'''    if (readonly_arguments) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    const carry_words = @import(".r211_carry_probe.zig").rewrite(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (carry_words) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    return optimized;''')
 if stage=='d':p=p.replace('rewriteLateConstLocalsWithStorage','rewriteLateScalarLocalsWithStorage')
 modules=[(Path(f'src/codegen/tass64/.r211_pipeline_{stage}.zig'),p),(Path(f'src/codegen/.r211_tass64_{stage}.zig'),facade.replace('tass64/pipeline.zig',f'tass64/.r211_pipeline_{stage}.zig')),(Path(f'src/.r211_cli_{stage}.zig'),cli.replace('codegen/tass64.zig',f'codegen/.r211_tass64_{stage}.zig')),(Path(f'src/.r211_main_{stage}.zig'),main.replace('cli.zig',f'.r211_cli_{stage}.zig'))]
 for path,text in modules:path.write_text(text);(w/(stage+'-'+path.name.lstrip('.'))).write_text(text)
 q=subprocess.run(['../zeropage-tooling/bin/zig','build-exe',str(modules[-1][0]),'--sysroot','/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk','--libc',str(Path('build/opt-after/round137/libc-sdk26.txt').resolve()),'-femit-bin='+str(w/('zp64c-'+stage))],capture_output=True,text=True,env=dict(os.environ,DEVELOPER_DIR='/Library/Developer/CommandLineTools'));(w/(stage+'-build.log')).write_text(q.stdout+q.stderr);q.check_returncode();print(stage,'real pipeline built',flush=True)
