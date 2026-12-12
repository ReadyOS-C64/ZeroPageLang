const std = @import("std");
const ast = @import("../../ast.zig");
const frames = @import("frame_layout.zig");
const machine = @import("instruction.zig");
const storage = @import("storage_model.zig");

/// Fixed machine operands only. This does not certify any pointee reached
/// through FP/SP, nor infer a pointer value from its compiler-looking name.
pub const Domain = struct {
    start: u32,
    end: u32,

    pub fn covers(self: Domain, model: storage.Model, source: storage.Location, width: u32, inst: machine.Instruction) bool {
        const owner = model.frames.items[source.frame];
        // Permanently visible induction storage is disjoint from both the
        // verified ZP fields and the C000-D000 software arena.
        if (!owner.valid or !owner.ordinary_ram or owner.lower < 0x200 or owner.upper > 0xa000 or
            @as(u64, source.offset) + width > owner.bytes) return false;
        return switch (inst.operand) {
            .address => |address| address >= self.start and address < self.end,
            .direct => |ref| ref.offset >= 0 and ref.offset < 2 and
                (std.mem.eql(u8, ref.name, "zeropage_stack_sp") or std.mem.eql(u8, ref.name, "zeropage_stack_fp")),
            else => false,
        };
    }
};

fn binding(lines: []const []const u8, name: []const u8, expected: u8) bool {
    var found = false;
    for (lines) |raw| {
        const line = std.mem.trim(u8, raw, " \t\r");
        if (!std.mem.startsWith(u8, line, name)) continue;
        const tail = line[name.len..];
        if (!std.mem.startsWith(u8, tail, " = ")) continue;
        if (found or (machine.integer(tail[3..]) orelse return false) != expected) return false;
        found = true;
    }
    return found;
}

pub fn prove(a: std.mem.Allocator, program: ast.Program, lines: []const []const u8) !?Domain {
    const stack = program.zeropage_options.stack orelse return null;
    if (stack.zp.sp < 2 or stack.zp.sp > 254 or stack.zp.fp < 2 or stack.zp.fp > 254 or
        (@as(u16, stack.zp.sp) < @as(u16, stack.zp.fp) + 2 and @as(u16, stack.zp.fp) < @as(u16, stack.zp.sp) + 2) or
        !binding(lines, "zeropage_stack_sp", stack.zp.sp) or !binding(lines, "zeropage_stack_fp", stack.zp.fp)) return null;
    if (!try frames.canElideLiteralMathScratch(a, program)) return null;
    const end = @as(u32, stack.base) + stack.size;
    if (stack.base < 0xc000 or end > 0xd000 or end <= stack.base) return null;
    return .{ .start = stack.base, .end = end };
}
