"""Isolated late unread-parameter mode using the existing storage proof."""
import shutil
from pathlib import Path
w=Path('build/opt-after/round204');d=Path('src/codegen/tass64')
for name in('private_local_stores.zig','readonly_parameter_alias.zig','pipeline.zig'):
 target=w/(Path(name).stem+'-before.zig')
 if not target.exists():shutil.copy2(d/name,target)
s=(d/'readonly_parameter_alias.zig').read_text().replace('const Span = struct','pub const Span = struct').replace('fn closedSpan(', 'pub fn closedSpan(').replace('fn closedWindow(', 'pub fn closedWindow(').replace('source: storage.Location, target: storage.Location, stores: usize, width: u2) bool {','source: ?storage.Location, target: storage.Location, stores: usize, width: u2) bool {').replace('if (!model.disjoint(source, width, location, 1)) return false;', 'if (source) |borrowed| if (!model.disjoint(borrowed, width, location, 1)) return false;',1)
(d/'.r204_parameter_closure.zig').write_text(s)
s=(d/'private_local_stores.zig').read_text();s=s.replace('const reachability =', 'const closed = @import(".r204_parameter_closure.zig");\nconst purity = @import("scalar_purity.zig");\nconst cfg = @import("cfg_dead_values.zig");\nconst reachability =')
s=s.replace('real_call: bool = false };','real_call: bool = false, span: ?closed.Span = null };')
s=s.replace('assembly, false, false);','assembly, false, false, false);').replace('assembly, true, false);','assembly, true, false, false);').replace('assembly, true, true);','assembly, true, true, false);')
s=s.replace('fn rewriteForStorage(','''pub fn rewriteLateParametersWithStorage(a: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    if (std.mem.indexOf(u8, assembly, "; zeropage_inline_begin function=") == null or
        std.mem.indexOf(u8, assembly, "; inline asm") != null or program.zeropage_options.stack != null or
        program.zeropage_options.abi.default_frame != .static) return null;
    for (program.functions) |f| if (frames.effectivePolicy(program, f.name) != .static) return null;
    return rewriteForStorage(a, program, assembly, true, false, true);
}

fn logicalOwner(a: std.mem.Allocator, lines: []const []const u8, at: usize) !?[]const u8 {
    var stack: std.ArrayList([]const u8) = .empty;
    defer stack.deinit(a);
    for (lines[0..at]) |raw| {
        const text = std.mem.trim(u8, raw, " \\t\\r");
        if (storage.sectionOwner(text, "code")) |owner| {
            if (stack.items.len != 0) return null;
            try stack.append(a, owner);
        } else if (std.mem.startsWith(u8, text, "; zeropage_section_end ") and stack.items.len != 0) {
            if (stack.items.len != 1) return null;
            _ = stack.pop();
        } else if (std.mem.startsWith(u8, text, "; zeropage_inline_begin function=")) {
            if (stack.items.len == 0) return null;
            try stack.append(a, text["; zeropage_inline_begin function=".len..]);
        } else if (std.mem.startsWith(u8, text, "; zeropage_inline_end function=")) {
            if (stack.items.len < 2 or !std.mem.eql(u8, stack.items[stack.items.len - 1], text["; zeropage_inline_end function=".len..])) return null;
            _ = stack.pop();
        }
    }
    return if (stack.items.len != 0) stack.items[stack.items.len - 1] else null;
}

fn rewriteForStorage(''')
s=s.replace('reclaim: bool, real_only: bool)', 'reclaim: bool, real_only: bool, late_only: bool)')
s=s.replace('    var real_parameters =', '''    var source_purity: ?purity.Analysis = if (late_only) try purity.Analysis.init(a, program) else null;
    defer if (source_purity) |*p| p.deinit();
    var source_query: ?cfg.OutputQuery = if (late_only) try cfg.OutputQuery.initWithSourceConsumers(a, assembly) else null;
    defer if (source_query) |*q| q.deinit();
    var real_parameters =''')
s=s.replace('        var plan = frames.planFunction', '''        const late_span: ?closed.Span = if (late_only) blk: {
            if (reachability.rootReason(program, function) != null or function.params.len == 0) continue;
            const span = (try closed.closedSpan(a, program, graph.raw.items, function.name)) orelse continue;
            if (!try source_purity.?.isPure(function.name)) continue;
            break :blk span;
        } else null;
        var plan = frames.planFunction''')
s=s.replace('var parameter_site = if (!real_only', 'var parameter_site = if (late_span) |span| ParameterSite{ .caller = span.caller, .index = span.begin, .span = span } else if (!real_only')
s=s.replace('if (real_only and slot.kind != .param)', 'if ((real_only or late_only) and slot.kind != .param)')
s=s.replace('!std.mem.eql(u8, caller.?, site.caller)', '!std.mem.eql(u8, caller.?, if (site.span) |span| span.physical orelse return null else site.caller)')
s=s.replace('// A single byte immediately followed by', '''if (late_only) {
                                        const owner = (try logicalOwner(a, graph.raw.items, index)) orelse { local.dead = false; continue; };
                                        if (!std.mem.eql(u8, owner, site.caller)) local.dead = false;
                                    }
                                    // A single byte immediately followed by''')
needle='    var candidates: usize = 0;'
s=s.replace(needle,'''    if (late_only) for (locals.items) |*local| {
        if (!local.dead or local.parameter == null) continue;
        var first: ?usize = null;
        for (graph.raw.items, 0..) |raw, index| {
            const text = std.mem.trim(u8, raw, " \\t\\r");
            if (std.mem.startsWith(u8, text, "; zeropage_readonly_parameter_") and layout.tokenPresent(text, local.label)) local.dead = false;
            const inst = machine.Instruction.parse(text) orelse continue;
            if (inst.op == .sta and inst.operand == .direct and inst.operand.direct.offset == 0 and std.mem.eql(u8, inst.operand.direct.name, local.label)) first = index;
        }
        const stores = first orelse { local.dead = false; continue; };
        if (local.width == 2) {
            if (stores + 1 >= graph.raw.items.len) { local.dead = false; continue; }
            const high = machine.Instruction.parse(std.mem.trim(u8, graph.raw.items[stores + 1], " \\t\\r")) orelse { local.dead = false; continue; };
            if (high.op != .stx or high.operand != .direct or high.operand.direct.offset != 1 or !std.mem.eql(u8, high.operand.direct.name, local.label)) local.dead = false;
        }
        if (!closed.closedWindow(graph, model, &source_query.?, local.parameter.?.span.?, null, local.location, stores, @intCast(local.width))) local.dead = false;
    };
'''+needle)
(d/'.r204_unread_probe.zig').write_text(s)
