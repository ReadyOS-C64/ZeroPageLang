const std = @import("std");
const machine = @import("instruction.zig");
const storage = @import("storage_model.zig");
const layout = @import("branch_layout.zig");

pub const Span = struct { first: u32, end: u32 };
pub const Code = struct { owner: []const u8, span: Span };
pub const Bounds = struct {
    frames: []?Span,
    code: std.ArrayList(Code) = .empty,
    pub fn deinit(self: *Bounds, a: std.mem.Allocator) void {
        a.free(self.frames);
        self.code.deinit(a);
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
};
fn trim(s: []const u8) []const u8 {
    return std.mem.trim(u8, s, " \t\r");
}
fn dataWidth(text: []const u8) ?u32 {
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
        const scalar = if (value.len > 0 and (value[0] == '<' or value[0] == '>')) value[1..] else value;
        if (machine.integer(scalar)) |number| {
            if (number > (if (unit == 1) @as(u32, 255) else 65535)) return null;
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
    for (lines) |raw| {
        const text = trim(raw);
        if (storage.sectionOwner(text, "code")) |owner| {
            if (active != null or !started or depth != 0) return null;
            active = .{ .owner = owner, .span = .{ .first = minimum, .end = maximum } };
            code_started = true;
        }
        if (std.mem.startsWith(u8, text, "; zeropage_section_end ")) {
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
                    const index = layout.literalIndex(text) orelse return null;
                    low = if (index.address <= 255) 2 else 3;
                    high = low;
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
