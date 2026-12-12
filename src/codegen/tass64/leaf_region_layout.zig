const std = @import("std");
const machine = @import("instruction.zig");
const storage = @import("storage_model.zig");
const layout = @import("branch_layout.zig");

pub const Span = struct { first: u32, end: u32 };
pub const Code = struct { owner: []const u8, span: Span };
test "runtime data write bounds do not turn runtime bytes into ordinary value identities" {
    const a = std.testing.allocator;
    const text = "* = $2000\n; zeropage_section_begin owner=runtime kind=data\nruntime_byte:\n .byte 0\n; zeropage_section_end owner=runtime kind=data\n; zeropage_section_begin owner=function:f kind=static_frame\nowned:\n .word 0\n; zeropage_section_end owner=function:f kind=static_frame\n";
    var model = storage.Model.init(a);
    defer model.deinit();
    try model.collect(text);
    var lines: std.ArrayList([]const u8) = .empty;
    defer lines.deinit(a);
    var split = std.mem.splitScalar(u8, text, '\n');
    while (split.next()) |raw| try lines.append(a, raw);
    var bounds = try collect(a, lines.items, model) orelse return error.ExpectedPhysicalRuntimeBounds;
    defer bounds.deinit(a);
    try std.testing.expectEqualDeep(Span{ .first = 0x2000, .end = 0x2001 }, bounds.runtime_data_labels.get("runtime_byte").?);
    try std.testing.expect(bounds.runtime_data_labels.get("owned") == null);
    try std.testing.expect(model.resolveObject(.{ .name = "runtime_byte" }, 1) == null);
    try std.testing.expect(model.resolveObject(.{ .name = "owned" }, 2) != null);
}
pub const Bounds = struct {
    frames: []?Span,
    code: std.ArrayList(Code) = .empty,
    // Physical write targets only; these are never ordinary/constant RAM
    // identities in storage.Model. Runtime data remain opaque to value passes.
    runtime_data_labels: std.StringHashMapUnmanaged(Span) = .empty,
    pub fn deinit(self: *Bounds, a: std.mem.Allocator) void {
        a.free(self.frames);
        self.code.deinit(a);
        self.runtime_data_labels.deinit(a);
    }
    pub fn function(self: Bounds, owner: []const u8) ?Span {
        var result: ?Span = null;
        for (self.code.items) |code| if (std.mem.eql(u8, code.owner, owner)) {
            if (result != null) return null;
            result = code.span;
        };
        return result;
    }
    /// All source-owned address origins and native indexed data objects must
    /// stay apart from changed code even under the global source index bound.
    /// The whole containing frame and a preceding dummy-read page are included.
    pub fn disjointOrigins(self: Bounds, model: storage.Model, lines: []const []const u8, region: Span, index_bytes: u32) bool {
        for (lines) |raw| {
            const text = trim(raw);
            const inst = machine.Instruction.parse(text) orelse continue;
            const reference: ?machine.Symbol = switch (inst.operand) {
                .indexed => |indexed| indexed.base,
                .immediate => |operand| if (operand.len > 1 and (operand[0] == '<' or operand[0] == '>')) blk: {
                    const value = machine.parseOperand(operand[1..]);
                    break :blk if (value == .direct) value.direct else return false;
                } else null,
                else => null,
            };
            const origin = reference orelse continue;
            const location = model.resolve(origin, 1) orelse return false;
            const frame = self.frames[location.frame] orelse return false;
            const first = frame.first -| 255;
            const end = @as(u64, frame.end) + index_bytes;
            if (end > 65536 or (first < region.end and region.first < end)) return false;
        }
        return true;
    }

    /// Refine only physical absolute-indexed operands into storage AFTER the
    /// complete edited code. X/Y are unsigned bytes: all value-carrying reads
    /// and writes stay after code without an array-length assumption. NMOS
    /// wrong-page dummy reads can reach earlier ordinary RAM, but their value
    /// is ignored. The consumer must separately exclude physical/bus observers
    /// and retain the complete source/immediate-pointer origin proof.
    pub fn disjointOriginsWithFollowingIndexed(self: Bounds, model: storage.Model, lines: []const []const u8, owner: []const u8, index_bytes: u32) bool {
        const region = self.function(owner) orelse return false;
        if (self.disjointOrigins(model, lines, region, index_bytes)) return true;
        var code_end: ?usize = null;
        var active = false;
        for (lines, 0..) |raw, i| {
            const text = trim(raw);
            if (storage.sectionOwner(text, "code")) |name| active = std.mem.eql(u8, owner, name);
            if (active and std.mem.startsWith(u8, text, "; zeropage_section_end ")) {
                if (code_end != null) return false;
                code_end = i;
                active = false;
            }
        }
        const last = code_end orelse return false;
        for (lines) |raw| {
            if (self.disjointOrigins(model, &.{raw}, region, index_bytes)) continue;
            const inst = machine.Instruction.parse(trim(raw)) orelse return false;
            if (inst.operand != .indexed) return false;
            switch (inst.op) {
                .lda, .ldx, .ldy, .sta, .adc, .sbc, .cmp, .@"and", .ora, .eor, .asl, .lsr, .rol, .ror, .inc, .dec => {},
                else => return false,
            }
            const indexed = inst.operand.indexed;
            if ((indexed.register != machine.x and indexed.register != machine.y) or indexed.base.offset < 0) return false;
            switch (inst.op) {
                .ldx => if (indexed.register != machine.y) return false,
                .ldy, .asl, .lsr, .rol, .ror, .inc, .dec => if (indexed.register != machine.x) return false,
                else => {},
            }
            const loc = model.resolve(indexed.base, 1) orelse return false;
            const frame = model.frames.items[loc.frame];
            const span = self.frames[loc.frame] orelse return false;
            // Both real effective accesses and ALL possible wrong-page reads
            // lie in ordinary 0200..7fff RAM; neither wraps or reaches MMIO.
            if (!frame.valid or !frame.ordinary_ram or span.first < 0x200 or @as(u64, span.end) + 255 > 0x8000) return false;
            var anchored = false;
            for (lines, 0..) |line, i| {
                const name = layout.label(trim(line)) orelse continue;
                const label = model.labels.get(name) orelse continue;
                if (label.frame != loc.frame or label.offset != 0) continue;
                if (i <= last) return false;
                anchored = true;
            }
            if (!anchored) return false;
        }
        return true;
    }
};
fn trim(s: []const u8) []const u8 {
    return std.mem.trim(u8, s, " \t\r");
}
pub fn dataWidth(text: []const u8) ?u32 {
    if (std.mem.startsWith(u8, text, ".text ")) {
        const value = trim(text[6..]);
        if (value.len < 2 or value[0] != '"' or value[value.len - 1] != '"') return null;
        for (value[1 .. value.len - 1]) |c| if (c == '"' or c == '\\' or c < 32 or c > 126) return null;
        return @intCast(value.len - 2);
    }
    const unit: u32 = if (std.mem.startsWith(u8, text, ".byte ")) 1 else if (std.mem.startsWith(u8, text, ".word ")) 2 else return null;
    var fields = std.mem.splitScalar(u8, text[6..], ',');
    var count: u32 = 0;
    while (fields.next()) |field| {
        const value = trim(field);
        const extracted = value.len > 0 and (value[0] == '<' or value[0] == '>');
        const scalar = if (extracted) value[1..] else value;
        if (machine.integer(scalar)) |number| {
            // < and > select a byte of a representable word BEFORE .byte
            // range checking. Numeric row tables use this just like labels.
            if (number > (if (extracted or unit == 2) @as(u32, 65535) else 255)) return null;
        } else if (machine.parseOperand(scalar) != .direct) return null;
        count += unit;
    }
    return count;
}

/// Monotonic NMOS encoded-address intervals, independent of reachability.
/// Only the compiler's known page-padding grammar may be location dependent.
/// All unknown directives, overlays, aliases and out-of-image bounds decline.
pub fn collect(a: std.mem.Allocator, lines: []const []const u8, model: storage.Model) !?Bounds {
    var result = Bounds{ .frames = try a.alloc(?Span, model.frames.items.len) };
    @memset(result.frames, null);
    var success = false;
    defer if (!success) result.deinit(a);
    var minimum: u32 = 0;
    var maximum: u32 = 0;
    var started = false;
    var code_started = false;
    var depth: usize = 0;
    var active: ?Code = null;
    var runtime_data = false;
    for (lines) |raw| {
        const text = trim(raw);
        if (std.mem.startsWith(u8, text, "; zeropage_section_begin ")) {
            var owner = false;
            var data = false;
            var fields = std.mem.tokenizeScalar(u8, text, ' ');
            while (fields.next()) |field| {
                if (std.mem.eql(u8, field, "owner=runtime")) owner = true;
                if (std.mem.eql(u8, field, "kind=data")) data = true;
            }
            runtime_data = owner and data;
        }
        if (storage.sectionOwner(text, "code")) |owner| {
            if (active != null or !started or depth != 0) return null;
            active = .{ .owner = owner, .span = .{ .first = minimum, .end = maximum } };
            code_started = true;
        }
        if (std.mem.startsWith(u8, text, "; zeropage_section_end ")) {
            runtime_data = false;
            if (active) |code| {
                var complete = code;
                complete.span.end = maximum;
                try result.code.append(a, complete);
                active = null;
            }
        }
        if (text.len == 0 or text[0] == ';') continue;
        if (std.mem.startsWith(u8, text, "* = ")) {
            const address = machine.integer(trim(text[4..])) orelse return null;
            if (code_started or address > 65535 or address < maximum) return null;
            minimum = address;
            maximum = address;
            started = true;
            continue;
        }
        if (!started) return null;
        if (std.mem.startsWith(u8, text, ".if ")) {
            if (!std.mem.eql(u8, text, ".if (* & $ff) > $f0") and !std.mem.eql(u8, text, ".if (* & $ff) > $db")) return null;
            depth += 1;
            continue;
        }
        if (std.mem.eql(u8, text, ".endif")) {
            if (depth == 0) return null;
            depth -= 1;
            continue;
        }
        if (layout.label(text)) |name| {
            if (runtime_data and depth == 0 and maximum < 65536) {
                const entry = try result.runtime_data_labels.getOrPut(a, name);
                if (entry.found_existing) return null;
                entry.value_ptr.* = .{ .first = minimum, .end = maximum + 1 };
            }
            if (model.labels.get(name)) |location| {
                if (depth != 0 or !model.frames.items[location.frame].valid or minimum < location.offset or maximum < location.offset) return null;
                if (result.frames[location.frame] == null) result.frames[location.frame] = .{ .first = minimum - location.offset, .end = maximum - location.offset + model.frames.items[location.frame].bytes };
            }
            continue;
        }
        if (std.mem.indexOfScalar(u8, text, '=')) |equal| {
            var value = trim(text[equal + 1 ..]);
            if (std.mem.startsWith(u8, value, "address(") and std.mem.endsWith(u8, value, ")")) value = value[8 .. value.len - 1];
            if (machine.integer(value) == null and machine.parseOperand(value) != .direct) return null;
            continue;
        }
        var low: u32 = 0;
        var high: u32 = 0;
        if (machine.Instruction.parse(text)) |inst| {
            if (layout.conditional(inst.op)) {
                low = 2;
                high = 2;
            } else if (inst.op == .jmp or inst.op == .jsr) {
                low = 3;
                high = 3;
            } else switch (inst.operand) {
                .none => {
                    low = 1;
                    high = 1;
                },
                .immediate => {
                    low = 2;
                    high = 2;
                },
                .address => |address| {
                    low = if (address <= 255) 2 else 3;
                    high = low;
                },
                .direct => |reference| {
                    low = if (model.resolve(reference, 1)) |location| (if (model.frames.items[location.frame].lower >= 256) @as(u32, 3) else 2) else 2;
                    high = 3;
                },
                .indexed => {
                    low = 2;
                    high = 3;
                },
                .indirect => {
                    low = 2;
                    high = 3;
                },
                .unknown => {
                    if (layout.literalIndex(text)) |index| {
                        low = if (index.address <= 255) 2 else 3;
                        high = low;
                    } else if (@import("absolute_index_bounds.zig").parse(text) != null) {
                        low = 3;
                        high = 3;
                    } else return null;
                },
            }
        } else if (dataWidth(text)) |width| {
            low = width;
            high = width;
        } else if (std.mem.startsWith(u8, text, ".fill ")) {
            if (std.mem.eql(u8, text, ".fill (($100 - (* & $ff)) & $ff),0")) {
                if (depth == 0) return null;
                high = 255;
            } else {
                const comma = std.mem.indexOfScalar(u8, text, ',') orelse return null;
                const count = machine.integer(trim(text[6..comma])) orelse return null;
                const value = machine.integer(trim(text[comma + 1 ..])) orelse return null;
                if (count > 65536 or value > 255) return null;
                low = count;
                high = count;
            }
        } else return null;
        if (depth == 0) minimum += low;
        maximum += high;
        if (maximum > 65536) return null;
    }
    if (depth != 0 or active != null) return null;
    success = true;
    return result;
}

test "leaf region layout bounds encoded addresses and all owned pointer origins" {
    const a = std.testing.allocator;
    const text = "* = $2000\n; zeropage_section_begin owner=function:root kind=static_frame\nroot_object:\n .word 0\n; zeropage_section_end owner=function:root kind=static_frame\n .fill 1024,0\n; zeropage_section_begin owner=function:helper kind=code\nhelper:\n lda #<root_object\n ldx root_object+1\n rts\n; zeropage_section_end owner=function:helper kind=code\n";
    var model = storage.Model.init(a);
    defer model.deinit();
    try model.collect(text);
    var lines: std.ArrayList([]const u8) = .empty;
    defer lines.deinit(a);
    var split = std.mem.splitScalar(u8, text, '\n');
    while (split.next()) |line| try lines.append(a, line);
    var bounds = try collect(a, lines.items, model) orelse return error.ExpectedBounds;
    defer bounds.deinit(a);
    const region = bounds.function("helper").?;
    try std.testing.expectEqualDeep(Span{ .first = 0x2402, .end = 0x2408 }, region);
    try std.testing.expect(bounds.disjointOrigins(model, lines.items, region, 16));
    try std.testing.expect(!bounds.disjointOrigins(model, lines.items, region, 2048));
    try std.testing.expect(!bounds.disjointOrigins(model, &.{"lda #<unknown"}, region, 16));
    try std.testing.expect(!bounds.disjointOrigins(model, &.{"lda root_object,x"}, .{ .first = 0x1f01, .end = 0x2001 }, 16));
}

test "leaf region layout rejects unknown scopes and keeps page padding uncertain" {
    const a = std.testing.allocator;
    var model = storage.Model.init(a);
    defer model.deinit();
    for ([_][]const u8{ ".logical $3000", ".cpu \"65816\"", ".if unknown", ".fill 2*unknown,0", "* = $1000" }) |directive| {
        try std.testing.expect((try collect(a, &.{ "* = $2000", directive }, model)) == null);
    }
    var bounds = try collect(a, &.{ "* = $2000", ".if (* & $ff) > $f0", "jmp loop", ".if (* & $ff) > $f0", ".fill (($100 - (* & $ff)) & $ff),0", ".endif", ".endif", "; zeropage_section_begin owner=function:helper kind=code", "loop:", "rts", "; zeropage_section_end owner=function:helper kind=code" }, model) orelse return error.ExpectedPaddingBound;
    defer bounds.deinit(a);
    try std.testing.expectEqualDeep(Span{ .first = 0x2000, .end = 0x2103 }, bounds.function("helper").?);
}

test "following indexed data proof separates real addresses from ordinary ignored dummy reads" {
    const a = std.testing.allocator;
    const text = "* = $2000\n; zeropage_section_begin owner=function:f kind=code\nf:\n lda after,x\n sta after+1,y\n rts\n; zeropage_section_end owner=function:f kind=code\n; zeropage_section_begin owner=function:f kind=static_frame\nafter:\n .word 0\n; zeropage_section_end owner=function:f kind=static_frame\n";
    var model = storage.Model.init(a);
    defer model.deinit();
    try model.collect(text);
    var lines: std.ArrayList([]const u8) = .empty;
    defer lines.deinit(a);
    var split = std.mem.splitScalar(u8, text, '\n');
    while (split.next()) |line| try lines.append(a, line);
    var bounds = try collect(a, lines.items, model) orelse return error.ExpectedBounds;
    defer bounds.deinit(a);
    // Address intervals overlap because instruction widths are conservative;
    // native source order still proves every real indexed address follows f.
    try std.testing.expect(!bounds.disjointOrigins(model, lines.items, bounds.function("f").?, 1248));
    try std.testing.expect(bounds.disjointOriginsWithFollowingIndexed(model, lines.items, "f", 1248));
    try std.testing.expect(!bounds.disjointOriginsWithFollowingIndexed(model, lines.items, "absent", 1248));
    for ([_][2][]const u8{
        .{ "lda after,x", "lda #<after" },
        .{ "lda after,x", "lda after-1,x" },
        .{ "lda after,x", "lda missing,x" },
        .{ "lda after,x", "ldx after,x" },
        .{ "* = $2000", "* = $7f00" },
        .{ "* = $2000", "* = $0100" },
    }) |pair| {
        const changed = try std.mem.replaceOwned(u8, a, text, pair[0], pair[1]);
        defer a.free(changed);
        var other = storage.Model.init(a);
        defer other.deinit();
        try other.collect(changed);
        var altered: std.ArrayList([]const u8) = .empty;
        defer altered.deinit(a);
        var parts = std.mem.splitScalar(u8, changed, '\n');
        while (parts.next()) |line| try altered.append(a, line);
        var bounded = try collect(a, altered.items, other) orelse return error.ExpectedBounds;
        defer bounded.deinit(a);
        try std.testing.expect(!bounded.disjointOriginsWithFollowingIndexed(other, altered.items, "f", 1248));
    }
}

test "following indexed proof cannot admit data stored before edited code" {
    const a = std.testing.allocator;
    const text = "* = $2000\n; zeropage_section_begin owner=function:root kind=static_frame\nbefore:\n .word 0\n; zeropage_section_end owner=function:root kind=static_frame\n; zeropage_section_begin owner=function:f kind=code\nf:\n lda before,x\n rts\n; zeropage_section_end owner=function:f kind=code\n";
    var model = storage.Model.init(a);
    defer model.deinit();
    try model.collect(text);
    var lines: std.ArrayList([]const u8) = .empty;
    defer lines.deinit(a);
    var split = std.mem.splitScalar(u8, text, '\n');
    while (split.next()) |line| try lines.append(a, line);
    var bounds = try collect(a, lines.items, model) orelse return error.ExpectedBounds;
    defer bounds.deinit(a);
    try std.testing.expect(!bounds.disjointOriginsWithFollowingIndexed(model, lines.items, "f", 1248));
}

test "leaf region layout bounds checked constant indexed arithmetic and rejects unknown modes" {
    const a = std.testing.allocator;
    for ([_][]const u8{ "lda $c000-1,x", "ldx $c000 + 1,y", "lda @w $100-1,x" }) |op| {
        const text = try std.fmt.allocPrint(a, "* = $2000\n; zeropage_section_begin owner=function:f kind=code\nf:\n {s}\n rts\n; zeropage_section_end owner=function:f kind=code\n; zeropage_section_begin owner=function:f kind=static_frame\nf_value:\n .word 0\n; zeropage_section_end owner=function:f kind=static_frame\n", .{op});
        defer a.free(text);
        var model = storage.Model.init(a);
        defer model.deinit();
        try model.collect(text);
        var lines: std.ArrayList([]const u8) = .empty;
        defer lines.deinit(a);
        var split = std.mem.splitScalar(u8, text, '\n');
        while (split.next()) |line| try lines.append(a, line);
        var bounds = try collect(a, lines.items, model) orelse return error.ExpectedConstantIndexWidth;
        defer bounds.deinit(a);
        try std.testing.expectEqualDeep(Span{ .first = 0x2000, .end = 0x2004 }, bounds.function("f").?);
        const cell = model.resolveObject(.{ .name = "f_value" }, 2).?;
        try std.testing.expectEqualDeep(Span{ .first = 0x2004, .end = 0x2006 }, bounds.frames[cell.frame].?);
    }
    for ([_][]const u8{ "lda @b $c000-1,x", "lda $ffff+1,x", "ldx $c000-1,x", "lda $100-1,x" }) |op| {
        const text = try std.fmt.allocPrint(a, "* = $2000\n{s}\n", .{op});
        defer a.free(text);
        var model = storage.Model.init(a);
        defer model.deinit();
        try model.collect(text);
        const lines = [_][]const u8{ "* = $2000", op };
        try std.testing.expect((try collect(a, &lines, model)) == null);
    }
}

test "leaf region layout counts numeric low high byte tables without truncation guesses" {
    const a = std.testing.allocator;
    var buf: [96]u8 = undefined;
    for (0..65536) |n| {
        const table = try std.fmt.bufPrint(&buf, ".byte <${x},>${x}", .{ n, n });
        try std.testing.expectEqual(@as(?u32, 2), dataWidth(table));
    }
    for ([_][]const u8{ ".byte $100", ".byte <$10000", ".byte >$10000", ".byte <<$2000", ".byte >(*+1)" }) |table| try std.testing.expect(dataWidth(table) == null);
    const text = "* = $2000\n; zeropage_section_begin owner=module:main kind=rodata\nrows:\n .byte <$0400,<$0428,>$0400,>$0428\n; zeropage_section_end owner=module:main kind=rodata\n; zeropage_section_begin owner=function:f kind=code\nf:\n rts\n; zeropage_section_end owner=function:f kind=code\n";
    var model = storage.Model.init(a);
    defer model.deinit();
    try model.collect(text);
    var lines: std.ArrayList([]const u8) = .empty;
    defer lines.deinit(a);
    var split = std.mem.splitScalar(u8, text, '\n');
    while (split.next()) |line| try lines.append(a, line);
    var bounds = try collect(a, lines.items, model) orelse return error.ExpectedNumericByteTable;
    defer bounds.deinit(a);
    try std.testing.expectEqualDeep(Span{ .first = 0x2004, .end = 0x2005 }, bounds.function("f").?);
}
