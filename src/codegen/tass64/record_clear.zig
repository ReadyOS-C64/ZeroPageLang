// Select the first full local record initialization before layout. The normal
// emitter has already validated every field and selected all scalar stores.
const std = @import("std");
const ast = @import("../../ast.zig");
const storage = @import("storage_model.zig");
const machine = @import("instruction.zig");
const Text = []const u8;
const loop = "zeropage_record_clear_loop";

fn same(a: Text, b: Text) bool {
    return std.mem.eql(u8, a, b);
}

fn width(p: ast.Program, name: Text, depth: usize) ?usize {
    if (depth == 0) return null;
    const record = p.findStruct(name) orelse return null;
    var count: usize = 0;
    for (record.fields) |field| {
        count += switch (field.ty) {
            .bool, .u8, .i8 => @as(usize, 1),
            .u16, .i16, .usize => 2,
            .custom => |ty| if (p.findEnum(ty) != null) 1 else width(p, ty, depth - 1) orelse return null,
            .array => |ty| if (ty.elem == .scalar and ty.elem.scalar == .u8) ty.len else return null,
            else => return null,
        };
        if (count > 256) return null;
    }
    return count;
}

const Plan = struct {
    lanes: usize,
    trips: usize,
    tail: usize,
    bytes: usize,

    fn choose(n: usize) ?Plan {
        // An absolute indexed store takes five cycles. Count the worst
        // possible branch page crossing on every taken iteration.
        // Spend at most one sixth of the scalar size on the fast variant.
        // If no loop fits, prefer the smallest cycle-safe alternative.
        const budget = 5 * n / 6;
        var best: ?Plan = null;
        var best_cycles: usize = 6 * n;
        for (7..17) |lanes| {
            var trips = n / lanes;
            while (trips >= 2) : (trips -= 1) {
                const tail = n - trips * lanes;
                const cycles = 4 + (5 * lanes + 6) * trips - 2 + 4 * tail;
                const bytes = 7 + 3 * (lanes + tail);
                if (cycles > 6 * n or bytes >= 5 * n) continue;
                if (best) |old| {
                    if (bytes > budget) {
                        if (bytes >= old.bytes) continue;
                    } else if (old.bytes <= budget and
                        (cycles > best_cycles or (cycles == best_cycles and bytes >= old.bytes))) continue;
                }
                best = .{ .lanes = lanes, .trips = trips, .tail = tail, .bytes = bytes };
                best_cycles = cycles;
            }
        }
        return best;
    }

    fn emit(self: Plan, w: *std.Io.Writer, root: Text) !void {
        const bias = 256 - self.trips;
        try w.print("    lda #0\n    ldx #{d}\n" ++ loop ++ ":\n", .{bias});
        for (0..self.lanes) |i| {
            const offset = i * self.trips;
            try w.print("    sta {s}{s}{d},x\n", .{ root, if (offset < bias) "-" else "+", if (offset < bias) bias - offset else offset - bias });
        }
        try w.writeAll("    inx\n    bne " ++ loop ++ "\n");
        for (0..self.tail) |i| try w.print("    sta {s}+{d}\n", .{ root, self.trips * self.lanes + i });
    }
};

fn stored(line: Text, op: machine.Op, model: storage.Model, origin: storage.Location, offset: usize) bool {
    const inst = machine.Instruction.parse(line) orelse return false;
    if (inst.op != op or inst.operand != .direct) return false;
    const loc = model.resolveObject(inst.operand.direct, 1) orelse return false;
    return loc.frame == origin.frame and loc.offset == origin.offset + offset;
}

pub fn rewrite(allocator: std.mem.Allocator, p: ast.Program, text: Text) !?[]u8 {
    const opt = p.zeropage_options;
    if (p.zeropage_module != null or p.module_bindings.len != 0 or opt.modules != null or opt.stack != null or
        opt.abi.default_frame != .static or opt.abi.functions.len != 0 or opt.zero_page.interrupts != .system or
        opt.memory.placements.len != 0 or opt.memory.regions.len != 0 or opt.heaps.len != 0 or opt.reu.heaps.len != 0 or
        opt.image.load_addr != 0x801 or opt.image.entry_addr != 0x80d or !opt.image.basic_stub) return null;
    const main = p.findFunction("main") orelse return null;
    // Before publication, permit only literal pointer declarations. They
    // store the two address bytes locally without touching the pointee.
    var leading: usize = 0;
    for (main.body) |stmt| {
        if (stmt != .var_decl) break;
        const d = stmt.var_decl;
        if (d.init != .ptr_from_int or d.init.ptr_from_int.* != .value or d.init.ptr_from_int.value != .int) return null;
        leading += 1;
    }
    if (leading >= main.body.len or main.body[leading] != .struct_var) return null;
    const record = main.body[leading].struct_var;
    const count = width(p, record.type_name, 12) orelse return null;
    const plan = Plan.choose(count) orelse return null;
    for (p.functions) |f| if (f.exported and !same(f.name, "main")) return null;
    if (std.ascii.indexOfIgnoreCase(text, loop) != null or std.mem.indexOf(u8, text, "; inline asm") != null or
        std.mem.indexOf(u8, text, "zeropage_reu_") != null) return null;
    if (try @import("placement_domains.zig").observesRecordLayout(allocator, p)) return null;
    var arena = std.heap.ArenaAllocator.init(allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const root = try std.mem.concat(a, u8, &.{ "main_", record.name });
    var model = storage.Model.init(a);
    try model.collect(text);
    const origin = model.resolve(.{ .name = root }, @intCast(count)) orelse return null;
    const frame = model.frames.items[origin.frame];
    // Include the speculative NMOS read one page below the destination.
    if (!same(frame.owner, "main") or frame.lower < 0x0800 or frame.upper >= 0x8000) return null;
    const entry = "\nmain:\n";
    var lines = std.mem.splitScalar(u8, text, '\n');
    lines.index = (std.mem.indexOf(u8, text, entry) orelse return null) + entry.len;
    for (main.body[0..leading]) |stmt| {
        const name = try std.mem.concat(a, u8, &.{ "main_", stmt.var_decl.name });
        const local = model.resolveObject(.{ .name = name }, 2) orelse return null;
        if (local.frame != origin.frame or !model.disjoint(local, 2, origin, @intCast(count))) return null;
        for ([_]machine.Op{ .ldx, .lda }) |op| {
            const inst = machine.Instruction.parse(lines.next() orelse return null) orelse return null;
            if (inst.op != op or inst.operand != .immediate) return null;
        }
        if (!stored(lines.next() orelse return null, .sta, model, local, 0) or
            !stored(lines.next() orelse return null, .stx, model, local, 1)) return null;
    }
    const start = lines.index orelse return null;
    var index: usize = 0;
    var writes_x = false;
    while (index < count) {
        const first = lines.next() orelse return null;
        const pair = same(first, "    ldx #0");
        if (!same(if (pair) lines.next() orelse return null else first, "    lda #0") or
            !stored(lines.next() orelse return null, .sta, model, origin, index)) return null;
        index += 1;
        if (pair) {
            if (index == count or !stored(lines.next() orelse return null, .stx, model, origin, index)) return null;
            index += 1;
            writes_x = true;
        }
    }
    // X reaches zero on the last INX. A, X, N and Z match the last
    // scalar loads. No other flags, Y, scratch or stack bytes change.
    if (!writes_x) return null;
    var out: std.Io.Writer.Allocating = .init(allocator);
    errdefer out.deinit();
    try out.writer.writeAll(text[0..start]);
    try plan.emit(&out.writer, root);
    try out.writer.writeAll(lines.rest());
    return try out.toOwnedSlice();
}

test "record clear plan covers each byte once and bounds the slowest branch" {
    for (0..257) |n| {
        const plan = Plan.choose(n) orelse continue;
        var visited = [_]bool{false} ** 256;
        var cycles: usize = 4;
        for (256 - plan.trips..256) |x| {
            for (0..plan.lanes) |lane| {
                const at = lane * plan.trips + x + plan.trips - 256;
                try std.testing.expect(at < n and !visited[at]);
                visited[at] = true;
                cycles += 5;
            }
            cycles += if (x == 255) @as(usize, 4) else 6;
        }
        for (n - plan.tail..n) |at| {
            try std.testing.expect(!visited[at]);
            visited[at] = true;
            cycles += 4;
        }
        try std.testing.expect(cycles <= n * 6 and plan.bytes < n * 5);
        try std.testing.expect(std.mem.allEqual(bool, visited[0..n], true));
    }
}
