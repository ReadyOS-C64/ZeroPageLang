// Use gaps left by the fixed-extent call scheduler. Only the closed
// display pipeline reaches this pass. Retain exact ordinary call PCs.
// GETIN can move only with the complete, private keyboard routine.
const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const placement = @import("constant_placement.zig");
const display = @import("display_placement.zig");
const runtime = @import("runtime.zig");
const loops = @import("loop_invariants.zig");
const Image = placement.Image;
const Text = []const u8;
const Allocator = std.mem.Allocator;
const fmt = std.fmt.allocPrint;

const scratch = "; zeropage_section_begin owner=compiler kind=scratch lifetime=static address=near\n";
const end = "; zeropage_section_end owner=compiler kind=scratch\n";
const data = "; global static compiler/runtime slots\n" ++ scratch ++ "zeropage_math_tmp:\n    .word 0\n" ++ end ++
    "; zeropage_section_begin owner=runtime kind=data lifetime=static address=near\nzeropage_keyboard_key:\n    .byte 0\n; zeropage_section_end owner=runtime kind=data\n" ++
    scratch ++ "zeropage_ptr_value:\n    .word 0\n" ++ end ++ scratch ++ "zeropage_call_arg_0:\n    .word 0\nzeropage_call_arg_1:\n    .word 0\n" ++ end;
const staged = "zeropage_forward_staged";
const gap = "    jmp " ++ staged ++ "\n    .fill 9,0\n" ++ staged ++ ":";
const short = "clearScreen:\n    ldx #0\n    lda #32\nclearScreenLoop:\n    jmp zeropage_clear_unrolled\n";

fn same(a: Text, b: Text) bool {
    return std.mem.eql(u8, a, b);
}
fn at(im: Image, name: Text) u32 {
    return im.labels.get(name) orelse 0;
}

// Every hardware pull must recover its matching local spill with no
// entry or transfer in between. Thus a previous GETIN payload left
// above SP is never a value source. The address audit separately
// excludes raw stack reads, TSX/TXS, foreign calls and IRQ hooks.
pub fn privateStack(im: Image) bool {
    var stack: [8]machine.Op = undefined;
    var depth: usize = 0;
    var inputs: usize = 0;
    for (im.lines) |raw| {
        const t = std.mem.trim(u8, raw, " \t\r");
        if (t.len == 0 or t[0] == ';') continue;
        const ins = machine.Instruction.parse(t) orelse {
            if (depth != 0) return false;
            continue;
        };
        switch (ins.op) {
            .pha, .php => {
                if (depth == stack.len) return false;
                stack[depth] = ins.op;
                depth += 1;
            },
            .pla, .plp => {
                if (depth == 0) return false;
                depth -= 1;
                if ((stack[depth] == .pha) != (ins.op == .pla)) return false;
            },
            .jsr, .jmp, .rts, .bcc, .bcs, .beq, .bne, .bpl, .bmi, .bvc, .bvs => {
                if (depth != 0) return false;
                if (same(t, "jsr $ffe4")) inputs += 1;
            },
            .tsx, .txs, .brk, .rti, .cli, .sei => return false,
            else => {},
        }
    }
    return inputs == 2 and depth == 0;
}

// Finish and reopen the containing function so the map records each
// relocated object with its actual owner and lifetime.
fn insert(a: Allocator, owner: Text, contents: Text) !Text {
    return fmt(a, "; zeropage_section_end owner=function:{s} kind=code\n{s}; zeropage_section_begin owner=function:{s} kind=code lifetime=static address=near\n", .{ owner, contents, owner });
}

const Slot = struct { owner: Text, label: Text, packet: Text };
fn codeSlot(a: Allocator, im: Image, fs: []const loops.Function, text: Text) !?Slot {
    for (fs) |f| {
        for (im.lines[f.first..f.end]) |raw| {
            if (!std.mem.startsWith(u8, raw, "    jmp zeropage_scheduled_call_")) continue;
            const label = raw["    jmp ".len..];
            const packet = try fmt(a, "{s}\n" ++ "    nop\n" ** 29 ++ "{s}:", .{ raw, label });
            const pc = at(im, label);
            if (std.mem.count(u8, text, packet) != 1 or pc < im.pc[f.first] + 32 or pc >= im.pc[f.end] or !placement.unobserved(im, pc - 29, pc)) return null;
            return .{ .owner = f.name, .label = label, .packet = packet };
        }
    }
    return null;
}

const names = [_]Text{ "zeropage_math_tmp", "zeropage_keyboard_key", "zeropage_ptr_value", "zeropage_call_arg_0", "zeropage_call_arg_1" };
const routines = [_]Text{ "keyboardWaitPetscii", "keyboardWaitPetsciiDown", "keyboardWaitPetsciiUp", "clearScreen", "clearScreenLoop" };

fn verify(a: Allocator, p: ast.Program, im: Image, edited: Text, root: Text, checked: []const usize, code: ?u32) !bool {
    const out = try Image.scan(a, p, edited, im.index_bytes) orelse return false;
    const moved: u32 = if (code != null) 50 else 9;
    if (out.pc[out.lines.len] + moved != im.pc[im.lines.len] or im.labels.count() != out.labels.count()) return false;
    const first = at(im, staged) - 9;
    var it = im.labels.iterator();
    while (it.next()) |entry| {
        const key = entry.key_ptr.*;
        var want = entry.value_ptr.*;
        for (names, [_]u32{ 0, 2, 3, 5, 7 }) |name, off| if (same(name, key)) {
            want = first + off;
        };
        if (code) |pc| {
            for (routines, [_]u32{ 0, 0, 10, 21, 25 }) |name, off| if (same(name, key)) {
                want = pc + off;
            };
        }
        if (at(out, key) != want) return false;
    }
    return display.finalAddresses(im, out, root, checked);
}

pub fn rewrite(a: Allocator, p: ast.Program, text: Text, index: u32, owner: Text) !?Text {
    if (std.mem.count(u8, text, gap) != 1 or std.mem.count(u8, text, data) != 1) return null;
    const proof = try @import("occupancy.zig").prove(a, p) orelse return null;
    const root = try std.mem.concat(a, u8, &.{ "main_", proof.root });
    const im = try Image.scan(a, p, text, index) orelse return null;
    const fs = (try loops.collectFunctions(a, im.lines)).items;
    const here = at(im, staged);
    const last = im.pc[im.lines.len];
    if (here < 0x810 or here >= last or last != at(im, names[0]) + 9 or !placement.unobserved(im, here - 9, here)) return null;
    for (fs) |f| {
        if (same(owner, f.name) and im.pc[f.first] + 12 <= here and im.pc[f.end] > here) break;
    } else return null;
    const checked = try placement.checkedReads(a, p, im, fs) orelse return null;
    const replacement = try std.mem.concat(a, u8, &.{ "    jmp " ++ staged ++ "\n", try insert(a, owner, data), staged ++ ":" });
    const stripped = try std.mem.replaceOwned(u8, a, text, data, "");
    const packed_data = try std.mem.replaceOwned(u8, a, stripped, gap, replacement);
    if (!try verify(a, p, im, packed_data, root, checked, null)) return null;
    if (!privateStack(im)) return packed_data;
    const slot = try codeSlot(a, im, fs, text) orelse return packed_data;
    const pc = at(im, slot.label) - 29;
    // The two taken GETIN backedges cost three cycles each. Both
    // post-operand PCs must share a page with the respective header.
    if (pc >> 8 != (pc + 7) >> 8 or (pc + 10) >> 8 != (pc + 17) >> 8) return packed_data;
    var clear: std.Io.Writer.Allocating = .init(a);
    try runtime.emitClearScreenRoutine(&clear.writer);
    const old = try std.mem.replaceOwned(u8, a, clear.written(), "clearScreenLoop:\n    sta $0400,x\n", "clearScreenLoop:\n    jmp zeropage_clear_unrolled\n");
    var keys: std.Io.Writer.Allocating = .init(a);
    try runtime.emitKeyboardWaitRoutine(&keys.writer);
    const tail = try std.mem.concat(a, u8, &.{ old, keys.written() });
    if (std.mem.count(u8, text, tail) != 1 or at(im, "clearScreen") + 50 != last or !placement.unobserved(im, last - 50, last - 9)) return packed_data;
    // Only the emitted alignment jump and now unreachable backedge
    // may name the old loop. The live entry always jumps to the copy.
    if (std.mem.count(u8, text, "clearScreenLoop") != 3 or std.mem.count(u8, text, "keyboardWaitPetsciiDown") != 2 or std.mem.count(u8, text, "keyboardWaitPetsciiUp") != 2) return packed_data;
    const code = try std.mem.concat(a, u8, &.{ "; zeropage_section_begin owner=runtime kind=code lifetime=static address=near\n", keys.written(), short, "    nop\n; zeropage_section_end owner=runtime kind=code\n" });
    const block = try fmt(a, "    jmp {s}\n{s}{s}:", .{ slot.label, try insert(a, slot.owner, code), slot.label });
    const body = try std.mem.replaceOwned(u8, a, packed_data, tail, "");
    const edited = try std.mem.replaceOwned(u8, a, body, slot.packet, block);
    if (!try verify(a, p, im, edited, root, checked, pc)) return packed_data;
    return edited;
}
