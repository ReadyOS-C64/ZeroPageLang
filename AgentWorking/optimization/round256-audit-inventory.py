"""Use the actual CLI loader, original full AST and shared production pipeline."""
import json,subprocess,os,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
w=Path('build/opt-after/round256');shim=Path('src/.r256_inventory.zig');raw=Path('src/cli.zig').read_text()+r'''
test "R256 actual CLI original source interfaces and shared word recurrence consumer" {
 var arena=std.heap.ArenaAllocator.init(std.heap.page_allocator);defer arena.deinit();const a=arena.allocator();
 for ([_][2][]const u8{.{"original","sampleapps/tictactoe/tictactoe.zp64"},.{"idiomatic","sampleapps/tictactoe/tictactoe_idiomatic.zp64"}}) |row| {
 var diagnostics:std.Io.Writer.Allocating=.init(a);const src=try source.load(a,row[1]);var loaded=try loadProgram(a,src.path,src.bytes,&diagnostics.writer);defer loaded.deinit();const p=loaded.program;
 const original=try std.json.Stringify.valueAlloc(a,.{.functions=p.functions,.type_declarations=p.type_decls,.arrays=p.array_constants,.options=p.zeropage_options,.module=p.zeropage_module},.{});
 const pipe=@import("codegen/tass64/pipeline.zig");const before=try pipe.emitBeforeStoreSchedulingForTest(a,p);
 const old_final=try @import("codegen/tass64/loop_word_recurrence.zig").rewrite(a,p,before) orelse return error.ExpectedOldRecurrence;
 const scheduled=try @import("codegen/tass64/store_value_scheduling.zig").rewrite(a,p,before) orelse return error.ExpectedScheduling;
 const middle=try @import("codegen/tass64/loop_word_recurrence.zig").rewrite(a,p,scheduled) orelse return error.ExpectedNewRecurrence;
 const final=try pipe.emitProgram(a,p);
 const old=try source.load(a,try std.fmt.allocPrint(a,"build/opt-after/round256/applications/tictactoe_{s}-before.prg.asm",.{row[0]}));const actual=try source.load(a,try std.fmt.allocPrint(a,"build/opt-after/round256/applications/tictactoe_{s}-after.prg.asm",.{row[0]}));
 if(!std.mem.eql(u8,old_final,old.bytes))return error.OldNormalBinding;
 if(!std.mem.eql(u8,middle,final))return error.SharedConsumerBinding;
 if(!std.mem.eql(u8,final,actual.bytes))return error.FinalNormalBinding;
 const current=try std.json.Stringify.valueAlloc(a,.{.functions=p.functions,.type_declarations=p.type_decls,.arrays=p.array_constants,.options=p.zeropage_options,.module=p.zeropage_module},.{});
 if(!std.mem.eql(u8,original,current))return error.SourceMutation;
 const path=try std.fmt.allocPrint(a,"build/opt-after/round256/source-inventory-{s}.json",.{row[0]});try std.Io.Dir.cwd().writeFile(std.testing.io,.{.sub_path=path,.data=original});
 }
}
''';copy=w/'source-inventory.zig';copy.write_text(raw);assert not shim.exists();shim.write_text(raw)
try:
 cmd=['../zeropage-tooling/bin/zig','test',str(shim),'-O','ReleaseSafe','--test-filter','R256 actual CLI','--sysroot','/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk','--libc',str(Path('build/opt-after/round137/libc-sdk26.txt').resolve())];q=subprocess.run(cmd,capture_output=True,text=True,env=dict(os.environ,DEVELOPER_DIR='/Library/Developer/CommandLineTools'));(w/'source-inventory.log').write_text(q.stdout+q.stderr);q.check_returncode()
finally:shim.unlink()
for name in('original','idiomatic'):
 current=json.load(open(w/('source-inventory-'+name+'.json')));old=json.load(open('build/opt-after/round251/source-inventory-'+name+'.json'));assert all(current[k]==old[k]for k in current)
(w/'source-inventory.json').write_text(json.dumps(dict(status='green',applications=2,source_functions_per_application=31,full_original_AST_types_options_arrays_module_equal=True,shared_before_and_final_normal_CLI_binding=True,method='Actual CLI loadProgram resolves original unchanged complete source. Snapshot full functions/types/arrays/options/module BEFORE any emission; shared pre-scheduling stage plus unchanged recurrence consumer equals saved accepted R255 output, shared scheduling and recurrence consumers equal final pipeline and current CLI output; full source state byte-equal afterward and equal accepted earlier full inventories. No copied pipeline, argument/type narrowing, source replacement, ABI/arena changes.'),indent=2)+'\n');print('Full original CLI source/AST/shared consumer/final normal emission bound for both apps',flush=True)
