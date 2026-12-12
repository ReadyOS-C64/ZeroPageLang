import os,subprocess,sys
from pathlib import Path
w=Path('build/opt-after/round213');candidate=Path('src/codegen/tass64/stack_register_packets.zig').read_text();needle='returnSave(graph.raw.items, node.index, domain) orelse highStore(graph.raw.items, node.index, domain)';assert needle in candidate
for stage in(sys.argv[1:]or['c','combined']):
 selected=candidate.replace(needle,'returnSave(graph.raw.items, node.index, domain)'if stage=='a'else'highStore(graph.raw.items, node.index, domain)')if stage in('a','b')else candidate;module=Path(f'src/codegen/tass64/.r213_packets_{stage}.zig');module.write_text(selected);(w/('candidate-'+stage+'.zig')).write_text(selected)
 pipeline=(w/'pipeline-before.zig').read_text();ending='    return optimized;\n}\n';assert pipeline.count(ending)==1;pipeline=pipeline.replace(ending,'''    const stack_packets = @import("MODULE").rewrite(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (stack_packets) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    return optimized;
}
'''.replace('MODULE',module.name))
 if stage=='c':
  pipeline=pipeline.replace('@import("'+module.name+'")','@import("stack_byte_bias.zig")')
 elif stage=='combined':
  tail='    return optimized;\n}\n';assert pipeline.count(tail)==1
  pipeline=pipeline.replace(tail,'''    const biased_stack = @import("stack_byte_bias.zig").rewrite(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (biased_stack) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    return optimized;
}
''')
 mods=[(Path(f'src/codegen/tass64/.r213_pipeline_{stage}.zig'),pipeline),(Path(f'src/codegen/.r213_tass64_{stage}.zig'),Path('src/codegen/tass64.zig').read_text().replace('tass64/pipeline.zig',f'tass64/.r213_pipeline_{stage}.zig')),(Path(f'src/.r213_cli_{stage}.zig'),Path('src/cli.zig').read_text().replace('codegen/tass64.zig',f'codegen/.r213_tass64_{stage}.zig')),(Path(f'src/.r213_main_{stage}.zig'),Path('src/main.zig').read_text().replace('cli.zig',f'.r213_cli_{stage}.zig'))]
 for p,text in mods:p.write_text(text);(w/p.name.lstrip('.')).write_text(text)
 q=subprocess.run(['../zeropage-tooling/bin/zig','build-exe',str(mods[-1][0]),'--sysroot','/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk','--libc',str(Path('build/opt-after/round137/libc-sdk26.txt').resolve()),'-femit-bin='+str(w/('zp64c-building-'+stage))],capture_output=True,text=True,env=dict(os.environ,DEVELOPER_DIR='/Library/Developer/CommandLineTools'));(w/(stage+'-build.log')).write_text(q.stdout+q.stderr);q.check_returncode();os.replace(w/('zp64c-building-'+stage),w/('zp64c-'+stage));print(stage,'complete CLI built',flush=True)
