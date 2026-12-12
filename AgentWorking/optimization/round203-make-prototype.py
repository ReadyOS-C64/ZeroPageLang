"""Isolated width-aware candidate; production remains R202 until measured/proved."""
from pathlib import Path
s=Path('src/codegen/tass64/readonly_parameter_alias.zig').read_text()
s=s.replace('fn ownedWord(model: storage.Model, owner: []const u8, label: []const u8)', 'fn ownedWord(model: storage.Model, owner: []const u8, label: []const u8, width: u2)')
s=s.replace('model.resolveObject(.{ .name = label }, 2)', 'model.resolveObject(.{ .name = label }, width)')
s=s.replace('label: []const u8, location: storage.Location) ?usize', 'label: []const u8, location: storage.Location, width: u2) ?usize')
s=s.replace('!same(trim(graph.raw.items[index + 1]), ".word 0")', '!same(trim(graph.raw.items[index + 1]), if (width == 2) ".word 0" else ".byte 0")')
s=s.replace('location.offset + 2','location.offset + width')
s=s.replace('source: storage.Location, target: storage.Location, stores: usize) bool', 'source: storage.Location, target: storage.Location, stores: usize, width: u2) bool')
s=s.replace('model.disjoint(source, 2, location, 1)', 'model.disjoint(source, width, location, 1)').replace('model.disjoint(target, 2, location, 1)', 'model.disjoint(target, width, location, 1)')
s=s.replace('const SnapshotSource = struct', '''fn scalarWidth(ty: ast.Type) ?u2 {
    return switch (ty) { .u16 => 2, .u8, .i8, .bool => 1, else => null };
}
const SnapshotSource = struct''')
s=s.replace('stores: usize) ?SnapshotSource {', '''stores: usize, width: u2) ?SnapshotSource {
    if (width == 1) {
        if (stores == 0) return null;
        const load = machine.Instruction.parse(trim(lines[stores - 1])) orelse return null;
        if (load.op != .lda or load.operand != .direct or load.operand.direct.offset != 0) return null;
        return .{ .name = load.operand.direct.name, .equality_mask = 1 };
    }''')
s=s.replace('source: storage.Location, mode: Mode, query:', 'source: storage.Location, width: u2, mode: Mode, query:')
s=s.replace('snapshotSource(lines, stores)', 'snapshotSource(lines, stores, width)')
s=s.replace('stores < 2 or stores + 1 >= span.begin or !model.disjoint(source, 2, target, 2)', 'stores < width or stores + width - 1 >= span.begin or !model.disjoint(source, width, target, width)')
s=s.replace('!calls.exact(trim(lines[stores + 1]), .stx, formal, 1)', '(width == 2 and !calls.exact(trim(lines[stores + 1]), .stx, formal, 1))')
s=s.replace('model.disjoint(location, 1, target, 2)', 'model.disjoint(location, 1, target, width)').replace('model.disjoint(location, 256, target, 2)', 'model.disjoint(location, 256, target, width)')
s=s.replace('ref.offset > 1','ref.offset >= width').replace('index != stores and index != stores + 1','(index < stores or index >= stores + width)')
s=s.replace('closedWindow(graph, model, query.?, span, source, target, stores)', 'closedWindow(graph, model, query.?, span, source, target, stores, width)')
s=s.replace('function.return_type != .u16) continue;', 'scalarWidth(function.return_type) == null) continue;')
s=s.replace('if (param.ty != .u16) continue;', 'const width = scalarWidth(param.ty) orelse continue;\n            if (mode == .early and width != 2) continue;')
s=s.replace('ownedWord(model, function.name, formal)', 'ownedWord(model, function.name, formal, width)').replace('allocation(graph, model, formal, target)', 'allocation(graph, model, formal, target, width)').replace('ownedWord(model, span.caller, actual.name)', 'ownedWord(model, span.caller, actual.name, width)').replace('snapshotSource(graph.raw.items, stores)', 'snapshotSource(graph.raw.items, stores, width)').replace('allocation(graph, model, actual.name, source)', 'allocation(graph, model, actual.name, source, width)')
s=s.replace('slot.ty == .u16 and slot.size == 2', 'std.meta.activeTag(slot.ty) == std.meta.activeTag(param.ty) and slot.size == width')
s=s.replace('stores, actual, source, mode,', 'stores, actual, source, width, mode,')
s=s.replace('const Candidate = struct {', 'const Candidate = struct {\n    width: u2,')
s=s.replace('.caller = span.caller, .owner = function.name', '.width = width, .caller = span.caller, .owner = function.name')
s=s.replace('candidate.equality_mask == 3', '(candidate.width == 1 or candidate.equality_mask == 3)')
s=s.replace('actual={s} width=2{s}', 'actual={s} width={d}{s}').replace('label={s} width=2", .{ kind', 'label={s} width={d}", .{ kind')
s=s.replace('candidate.actual, mask, candidate.owner, candidate.binding, candidate.formal', 'candidate.actual, candidate.width, mask, candidate.owner, candidate.binding, candidate.formal, candidate.width')
s=s.replace('index == candidate.stores or index == candidate.stores + 1', 'index >= candidate.stores and index < candidate.stores + candidate.width')
Path('src/codegen/tass64/.r203_alias_probe.zig').write_text(s)
