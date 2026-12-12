const std = @import("std");
const ast = @import("../../ast.zig");
const ranges = @import("source_integer_ranges.zig");
const reachability = @import("reachability.zig");

/// A conditional source origin, NOT a native alias/effect/image certificate.
/// Names/types borrow the complete original Program. The consumer must prove
/// scope, all reaching definitions/call contexts, escapes and actual carriers.
pub const LiteralPointer = struct {
    declaration: []const u8,
    base: u16,
    ty: ast.PointerType,
};
pub const Binding = struct { name: []const u8, origin: LiteralPointer };

/// Half-open enclosure of architectural pointee bytes only. Dummy bus reads,
/// pointer carriers, IRQ/IO effects and complete image safety are separate.
pub const Span = struct {
    start: u32,
    end: u32,
    element_bytes: u16,
    index: ranges.Range,
    is_volatile: bool,
};

fn width(program: ast.Program, child: ast.PointerChildType) ?u16 {
    return switch (child) {
        .scalar => |ty| switch (ty) {
            .bool, .u8, .i8 => 1,
            .u16, .i16, .usize => 2,
        },
        // Struct/union/object-field layout is deliberately not guessed here.
        .custom => |name| if (program.findEnum(name) != null) 1 else null,
    };
}

fn sameType(a: ast.PointerType, b: ast.PointerType) bool {
    if (a.is_volatile != b.is_volatile or a.is_many != b.is_many or std.meta.activeTag(a.child) != std.meta.activeTag(b.child)) return false;
    return switch (a.child) {
        .scalar => |ty| ty == b.child.scalar,
        .custom => |name| std.mem.eql(u8, name, b.child.custom),
    };
}

/// First tier: immutable explicitly typed fixed-address declarations. Mutable,
/// computed, integerized, pointer arithmetic and unsupported pointees decline.
pub fn fromDeclaration(program: ast.Program, decl: ast.VarDecl) ?LiteralPointer {
    const ty = decl.ty orelse return null;
    if (decl.mutable or ty != .pointer or width(program, ty.pointer.child) == null or decl.init != .ptr_from_int) return null;
    const address = decl.init.ptr_from_int.*;
    if (address != .value or address.value != .int) return null;
    return .{ .declaration = decl.name, .base = address.value.int, .ty = ty.pointer };
}

/// One actual original source call edge. This does not join or select incoming
/// contexts: a later whole-program consumer must supply EVERY incoming edge.
/// No implicit pointee-width, volatility or single/many-pointer conversion.
pub fn argument(program: ast.Program, call: ast.CallExpr, parameter: usize, bindings: []const Binding) ?LiteralPointer {
    const f = reachability.findFunctionForCall(program, call.target) orelse return null;
    if (f.params.len != call.args.len or parameter >= f.params.len or f.params[parameter].ty != .pointer) return null;
    const expr = call.args[parameter];
    if (expr != .value or expr.value != .ident) return null;
    var result: ?LiteralPointer = null;
    for (bindings, 0..) |binding, i| {
        // Ambiguous bindings indicate incomplete lexical/reaching-def proof.
        for (bindings[0..i]) |previous| if (std.mem.eql(u8, previous.name, binding.name)) return null;
        if (!std.mem.eql(u8, binding.name, expr.value.ident)) continue;
        if (!sameType(binding.origin.ty, f.params[parameter].ty.pointer) or width(program, binding.origin.ty.child) == null) return null;
        result = binding.origin;
    }
    return result;
}

fn span(program: ast.Program, pointer: LiteralPointer, index: ranges.Range) ?Span {
    if (index.minimum > index.maximum) return null;
    const bytes = width(program, pointer.ty.child) orelse return null;
    // Use host-wide exact arithmetic before admitting any 16-bit result.
    // Reject wrapping index scaling, base addition OR the last pointee byte.
    const first = @as(u32, pointer.base) + @as(u32, index.minimum) * bytes;
    const end = @as(u32, pointer.base) + @as(u32, index.maximum) * bytes + bytes;
    if (end > 65536) return null;
    return .{ .start = first, .end = end, .element_bytes = bytes, .index = index, .is_volatile = pointer.ty.is_volatile };
}

pub fn indexed(program: ast.Program, pointer: LiteralPointer, index: ranges.Range) ?Span {
    if (!pointer.ty.is_many) return null;
    return span(program, pointer, index);
}

pub fn dereferenced(program: ast.Program, pointer: LiteralPointer) ?Span {
    return span(program, pointer, ranges.Range.literal(0));
}

const parser = @import("../../parser.zig");
const ta = std.testing.allocator;

test "source literal access ranges keep independent origins and original call types" {
    const parsed = try parser.parseSource(ta, "fn draw(screen:[*]volatile u8,color:[*]volatile u8,i:u16)void{screen[i]=1;color[i]=2;} export fn main()void{const screen:[*]volatile u8=@ptrFromInt(0x0400);const color:[*]volatile u8=@ptrFromInt(0xd800);draw(screen,color,624);}");
    defer parsed.deinit(ta);
    const body = parsed.program.findFunction("main").?.body;
    const screen = fromDeclaration(parsed.program, body[0].var_decl).?;
    const color = fromDeclaration(parsed.program, body[1].var_decl).?;
    const bindings = [_]Binding{ .{ .name = "screen", .origin = screen }, .{ .name = "color", .origin = color } };
    const call = body[2].call;
    const first = indexed(parsed.program, argument(parsed.program, call, 0, &bindings).?, .{ .minimum = 0, .maximum = 624 }).?;
    const second = indexed(parsed.program, argument(parsed.program, call, 1, &bindings).?, .{ .minimum = 0, .maximum = 624 }).?;
    try std.testing.expectEqual(@as(u32, 0x0400), first.start);
    try std.testing.expectEqual(@as(u32, 0x0671), first.end);
    try std.testing.expectEqual(@as(u32, 0xda71), second.end);
    try std.testing.expectEqual(@as(u16, 1), first.element_bytes);
    try std.testing.expect(first.is_volatile and second.is_volatile);
    try std.testing.expect((argument(parsed.program, call, 0, &.{ bindings[0], bindings[0] })) == null);
    try std.testing.expect((argument(parsed.program, call, 0, bindings[1..])) == null);
    try std.testing.expect((argument(parsed.program, call, 3, &bindings)) == null);
    try std.testing.expect((argument(parsed.program, .{ .target = "draw", .args = &.{} }, 0, &bindings)) == null);
}

test "source literal access ranges reject wrap and preserve complete word width" {
    const p: ast.Program = .{ .functions = &.{} };
    var byte: LiteralPointer = .{ .declaration = "byte", .base = 0, .ty = .{ .child = .{ .scalar = .u8 }, .is_many = true } };
    const full = indexed(p, byte, .{ .minimum = 0, .maximum = 65535 }).?;
    try std.testing.expectEqual(@as(u32, 65536), full.end);
    byte.base = 65535;
    try std.testing.expectEqual(@as(u32, 65536), dereferenced(p, byte).?.end);
    try std.testing.expect((indexed(p, byte, .{ .minimum = 0, .maximum = 1 })) == null);
    var word = byte;
    word.ty.child = .{ .scalar = .u16 };
    try std.testing.expect(dereferenced(p, word) == null);
    word.base = 65534;
    const last = dereferenced(p, word).?;
    try std.testing.expectEqual(@as(u16, 2), last.element_bytes);
    try std.testing.expectEqual(@as(u32, 65536), last.end);
    word.base = 0;
    try std.testing.expect((indexed(p, word, .{ .minimum = 0, .maximum = 32767 })).?.end == 65536);
    try std.testing.expect((indexed(p, word, .{ .minimum = 0, .maximum = 32768 })) == null);
    try std.testing.expect((indexed(p, word, .{ .minimum = 2, .maximum = 1 })) == null);
    word.ty.is_many = false;
    try std.testing.expect((indexed(p, word, ranges.Range.literal(0))) == null);
    try std.testing.expect(dereferenced(p, word) != null);
}

test "source literal access ranges retain unsupported origins and effects as unknown" {
    const parsed = try parser.parseSource(ta, "const S=struct{x:u8}; const E=enum(u8){a=0,b=1}; export fn main()void{var mutable:[*]u8=@ptrFromInt(0x0400);const computed:[*]u8=@ptrFromInt(0x0400+1);const object:*S=@ptrFromInt(0xc000);const enumeration:*E=@ptrFromInt(0xc000);const single:*u16=@ptrFromInt(0x0400);}");
    defer parsed.deinit(ta);
    const body = parsed.program.findFunction("main").?.body;
    for (body[0..3]) |stmt| try std.testing.expect(fromDeclaration(parsed.program, stmt.var_decl) == null);
    try std.testing.expectEqual(@as(u16, 1), dereferenced(parsed.program, fromDeclaration(parsed.program, body[3].var_decl).?).?.element_bytes);
    const single = fromDeclaration(parsed.program, body[4].var_decl).?;
    try std.testing.expectEqual(@as(u16, 2), dereferenced(parsed.program, single).?.element_bytes);
    try std.testing.expect(indexed(parsed.program, single, ranges.Range.literal(0)) == null);
}

test "source literal forwarding requires exact original pointee and qualifiers" {
    const parsed = try parser.parseSource(ta, "fn f(p:[*]volatile u8)void{} export fn main()void{const p:[*]volatile u8=@ptrFromInt(0x0400);f(p);}");
    defer parsed.deinit(ta);
    const body = parsed.program.findFunction("main").?.body;
    const origin = fromDeclaration(parsed.program, body[0].var_decl).?;
    for (0..3) |i| {
        var wrong = origin;
        switch (i) {
            0 => wrong.ty.is_volatile = false,
            1 => wrong.ty.is_many = false,
            2 => wrong.ty.child = .{ .scalar = .u16 },
            else => unreachable,
        }
        try std.testing.expect(argument(parsed.program, body[1].call, 0, &.{.{ .name = "p", .origin = wrong }}) == null);
    }
}
