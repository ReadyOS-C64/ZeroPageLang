const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const storage = @import("storage_model.zig");
const loops = @import("loop_invariants.zig");
const private = @import("private_stack_memory.zig");
const pointers = @import("stack_pointer_proof.zig");
const image = @import("unreachable_code.zig");
const cfg = @import("cfg_dead_values.zig");
const Predecessors = @import("cfg_predecessors.zig").Graph;

fn ordinary(first: u16, last: u16) bool {
    return first <= last and first >= 0x200 and (last < 0xa000 or (first >= 0xc000 and last < 0xd000));
}
fn exact(certificate: pointers.Certificate, raw: usize, inst: machine.Instruction) ?u16 {
    if (inst.operand == .address) return inst.operand.address;
    const bound = certificate.access_bounds[raw];
    return if (bound == .known and bound.known.minimum == bound.known.maximum) bound.known.minimum else null;
}
fn stackField(inst: machine.Instruction) bool {
    return inst.operand == .direct and inst.operand.direct.offset >= 0 and inst.operand.direct.offset < 2 and
        (std.mem.eql(u8, inst.operand.direct.name, "zeropage_stack_sp") or std.mem.eql(u8, inst.operand.direct.name, "zeropage_stack_fp"));
}
fn preserves(node: layout.Line, model: storage.Model, certificate: pointers.Certificate, address: u16, register: u16) bool {
    if (layout.label(node.text) != null) return true;
    const inst = machine.Instruction.parse(node.text) orelse return false;
    if (layout.conditional(inst.op) or inst.op == .jmp) return inst.operand == .direct and inst.operand.direct.offset == 0;
    const effect = inst.effects();
    if (effect.barrier or effect.memory == .stack or (effect.reads | effect.writes) & machine.sp != 0 or effect.writes & register != 0) return false;
    if (effect.memory == .none or stackField(inst)) return true;
    if (exact(certificate, node.index, inst)) |touched| {
        if (!ordinary(touched, touched)) return false;
        return effect.memory == .read or touched != address;
    }
    // Symbolic compiler storage is disjoint only when its whole ordinary frame
    // is below the independently certified C000-D000 software arena.
    if (inst.operand == .direct) {
        const loc = model.resolve(inst.operand.direct, 1) orelse return false;
        const frame = model.frames.items[loc.frame];
        return frame.valid and frame.ordinary_ram and frame.lower >= 0x200 and frame.upper <= 0xa000;
    }
    const bound = certificate.access_bounds[node.index];
    if (bound != .known or !ordinary(bound.known.minimum, bound.known.maximum)) return false;
    return effect.memory == .read or address < bound.known.minimum or address > bound.known.maximum;
}

// The original program must load the same byte on every predecessor path.
// No incoming register value is assumed. Strictly decreasing edges reject
// unrooted loops; a real matching load terminates that path's value proof.
fn available(a: std.mem.Allocator, incoming: *Predecessors, graph: layout.Analysis, model: storage.Model, certificate: pointers.Certificate, candidate: usize, address: u16, register: u16) !bool {
    @memset(incoming.seen, false);
    incoming.pending.clearRetainingCapacity();
    try incoming.pending.append(a, candidate);
    incoming.seen[candidate] = true;
    var roots: usize = 0;
    while (incoming.pending.pop()) |node| {
        var edge = incoming.heads[node];
        if (edge == Predecessors.absent) return false;
        while (edge != Predecessors.absent) {
            const p = incoming.edges.items[edge].from;
            edge = incoming.edges.items[edge].next;
            const prior = graph.nodes.items[p];
            if (p >= node or prior.zone != .code or prior.runtime or prior.scope != graph.nodes.items[candidate].scope) return false;
            if (machine.Instruction.parse(prior.text)) |inst| {
                const value_register: u16 = switch (inst.op) {
                    .lda, .sta => machine.a,
                    .ldx, .stx => machine.x,
                    .ldy, .sty => machine.y,
                    else => 0,
                };
                // A real retained load OR store establishes register == byte.
                // No initializer value, declared width or ABI input is assumed.
                if (value_register == register and exact(certificate, prior.index, inst) == address) {
                    roots += 1;
                    continue;
                }
            }
            if (!preserves(prior, model, certificate, address, register)) return false;
            if (!incoming.seen[p]) {
                incoming.seen[p] = true;
                try incoming.pending.append(a, p);
            }
        }
    }
    return roots != 0;
}

/// Reuse actual A/X/Y values from loads/stores for private arena reads,
/// retaining all Y setup and real stores. A deletion still needs NZ death;
/// TXA/TYA refresh the exact loaded value and NZ without a memory read.
/// Pointer identity and byte availability are separate mandatory proofs.
pub fn rewrite(a: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    return rewriteInternal(a, program, assembly, .reads);
}

pub fn rewriteStores(a: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    return rewriteInternal(a, program, assembly, .stores);
}

/// Share one pointer analysis for load availability and idempotent pointer writes.
pub fn rewriteWithStores(a: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    return rewriteInternal(a, program, assembly, .combined);
}

const Mode = enum { reads, stores, combined };
fn redundantStore(certificate: pointers.Certificate, raw: usize, inst: machine.Instruction) bool {
    if (!stackField(inst) or (inst.op != .sta and inst.op != .stx and inst.op != .sty)) return false;
    return certificate.stored_values[raw].equality == .equal;
}

fn rewriteInternal(a: std.mem.Allocator, program: ast.Program, assembly: []const u8, mode: Mode) !?[]u8 {
    const reads = mode != .stores;
    if (program.zeropage_options.stack == null) return null;
    // The effect parser can normalize forced-byte operands. Their actual ZP
    // wrapping must never become an absolute arena-address fact.
    var encoded = std.mem.splitScalar(u8, assembly, '\n');
    while (encoded.next()) |raw| {
        const text = std.mem.trim(u8, raw, " \t\r");
        if (machine.Instruction.parse(text) != null and std.mem.indexOf(u8, text, "@b") != null) return null;
    }
    var graph = try layout.parseForSize(a, assembly);
    defer graph.deinit(a);
    if (!graph.complete) return null;
    const domain = (try private.prove(a, program, graph.raw.items)) orelse return null;
    if (!try image.permitsPrivateStackRewriteWithOverflowTrap(a, graph, program)) return null;
    var model = storage.Model.init(a);
    defer model.deinit();
    try model.collectWithPromotedParameters(assembly, graph.raw.items);
    var functions = try loops.collectFunctions(a, graph.raw.items);
    defer functions.deinit(a);
    const certificate = (if (mode == .reads) try pointers.prove(a, graph, &model, domain, functions.items) else try pointers.proveWithStoredValues(a, graph, &model, domain, functions.items)) orelse return null;
    defer certificate.deinit(a);
    var incoming: ?Predecessors = if (reads) try Predecessors.init(a, graph) else null;
    defer if (incoming) |*value| value.deinit(a);
    const removed = try a.alloc(bool, graph.raw.items.len);
    defer a.free(removed);
    @memset(removed, false);
    const replacements = try a.alloc(?[]const u8, graph.raw.items.len);
    defer a.free(replacements);
    @memset(replacements, null);
    var count: usize = 0;
    var transfers: usize = 0;
    var stores: usize = 0;
    for (graph.nodes.items, 0..) |node, i| {
        if (node.zone != .code or node.runtime) continue;
        const load = machine.Instruction.parse(node.text) orelse continue;
        if (mode != .reads and redundantStore(certificate, node.index, load)) {
            removed[node.index] = true;
            stores += 1;
            continue;
        }
        if (!reads or load.op != .lda or (load.operand != .address and (load.operand != .indirect or !certificate.accesses[node.index]))) continue;
        const address = exact(certificate, node.index, load) orelse continue;
        if (address < domain.start or address >= domain.end) continue;
        if (try available(a, &incoming.?, graph, model, certificate, i, address, machine.a)) {
            removed[node.index] = true;
            count += 1;
        } else for ([_]u16{ machine.x, machine.y }, [_][]const u8{ "    txa", "    tya" }) |register, transfer| {
            if (try available(a, &incoming.?, graph, model, certificate, i, address, register)) {
                replacements[node.index] = transfer;
                transfers += 1;
                break;
            }
        }
    }
    if (count == 0 and stores == 0 and transfers == 0) return null;
    var changed = stores != 0 or transfers != 0;
    if (count != 0) {
        var demand = try cfg.OutputQuery.initWithLiteralIndex(a, assembly);
        defer demand.deinit();
        // A store reads no NZ flags and defines none. Retaining its demand
        // model also keeps every producer's register/flag definition explicit.
        for (graph.nodes.items) |node| if (removed[node.index]) {
            if (machine.Instruction.parse(node.text).?.op == .lda) demand.markRemoved(node.index);
        };
        var at = graph.nodes.items.len;
        while (at != 0) {
            at -= 1;
            const node = graph.nodes.items[at];
            if (!removed[node.index]) continue;
            if (machine.Instruction.parse(node.text).?.op == .lda) {
                removed[node.index] = try demand.deadAfterLine(node.index, machine.nz);
                if (!removed[node.index]) {
                    // A already equals the original RAM byte. ORA #0 exactly
                    // refreshes its N/Z while preserving C/V/D/I/X/Y/SP, even
                    // in decimal mode. Keep that real flag kill in later
                    // liveness proofs; do not silently omit demanded flags.
                    replacements[node.index] = "    ora #0";
                    demand.restoreLine(node.index);
                }
            }
            changed = true;
        }
    }
    if (!changed) return null;
    var out: std.Io.Writer.Allocating = .init(a);
    errdefer out.deinit();
    for (graph.raw.items, removed, 0..) |line, drop, raw| {
        if (drop) continue;
        try out.writer.writeAll(replacements[raw] orelse line);
        if (raw + 1 < graph.raw.items.len) try out.writer.writeByte('\n');
    }
    return try out.toOwnedSlice();
}

const parser = @import("../../parser.zig");
const source = "memory {region frames:c64 at 0xc800 size 256;stack in frames;image prg {address_limit=0xc000;}} fn f(p:u8)callconv(.stack)u8{return p;} export fn main()void{_=f(7);}";
const prefix = "* = $2000\nzeropage_stack_sp = $f7\nzeropage_stack_fp = $f9\n; zeropage_section_begin owner=function:main kind=code\nmain:\n    lda #0\n    sta zeropage_stack_sp\n    sta zeropage_stack_fp\n    lda #$c8\n    sta zeropage_stack_sp+1\n    sta zeropage_stack_fp+1\n    jsr f\n    rts\n; zeropage_section_end owner=function:main kind=code\n; zeropage_section_begin owner=function:f kind=code\nf:\n";
const suffix = "    rts\n; zeropage_section_end owner=function:f kind=code\n";
const read = "    ldy #2\n    lda (zeropage_stack_fp),y\n    cmp #160\n";
fn check(text: []const u8, body: []const u8, want: ?[]const u8) !void {
    const a = std.testing.allocator;
    const parsed = try parser.parseSource(a, text);
    defer parsed.deinit(a);
    const input = try std.mem.concat(a, u8, &.{ prefix, body, suffix });
    defer a.free(input);
    const result = try rewrite(a, parsed.program, input);
    defer if (result) |r| a.free(r);
    if (want) |expected| {
        const full = try std.mem.concat(a, u8, &.{ prefix, expected, suffix });
        defer a.free(full);
        try std.testing.expectEqualStrings(full, result orelse return error.ExpectedStackReadRemoval);
    } else try std.testing.expect(result == null);
}
test "available stack load keeps live Y after both sample comparison paths" {
    const start = "    lda $c802\n    cmp #64\n    bcc done\n";
    try check(source, start ++ read ++ "done:\n", start ++ "    ldy #2\n    cmp #160\ndone:\n");
}
test "available stack load requires every path to establish the same byte" {
    const start = "    lda $c803\n    cmp #1\n    beq other\n    lda $c802\n    jmp join\nother:\n";
    try check(source, start ++ "    lda $c802\njoin:\n" ++ read, start ++ "    lda $c802\njoin:\n    ldy #2\n    cmp #160\n");
    // The final C802 read must remain: the incoming bytes disagree. The C803
    // reload on the other edge itself becomes dead after the shared LDY.
    try check(source, start ++ "    lda $c803\njoin:\n" ++ read, start ++ "join:\n" ++ read);
}
test "available stack load distinguishes disjoint writes and target aliases" {
    try check(source, "    lda $c802\n    inc $c803\n" ++ read, "    lda $c802\n    inc $c803\n    ldy #2\n    cmp #160\n");
    try check(source, "    lda $c802\n    inc $c802\n" ++ read, null);
    // The fresh STX invalidates old A, but independently establishes X.
    try check(source, "    lda $c802\n    ldx #7\n    stx $c802\n" ++ read, "    lda $c802\n    ldx #7\n    stx $c802\n    ldy #2\n    txa\n    cmp #160\n");
    try check(source, "    lda $c802\n    ldx #7\n    stx $c802\n    inx\n" ++ read, null);
}
test "available stack load rejects one edge clobbering register or memory" {
    const start = "    lda $c802\n    cmp #1\n    beq other\n    nop\n    jmp join\nother:\n";
    try check(source, start ++ "    lda #9\njoin:\n" ++ read, null);
    try check(source, start ++ "    inc $c802\njoin:\n" ++ read, null);
}
test "available stack load checks actual changed Y and FP addresses" {
    try check(source, "    lda $c802\n    ldy #3\n    lda (zeropage_stack_fp),y\n    cmp #160\n", null);
    try check(source, "    lda $c802\n    inc zeropage_stack_fp\n" ++ read, null);
    try check(source, "    lda $c802\n    ldy $c100\n    lda (zeropage_stack_fp),y\n    cmp #160\n", null);
    // Compensated pointer/index drift still reads the same actual cell.
    try check(source, "    lda $c802\n    ldx #1\n    stx zeropage_stack_fp\n    ldy #1\n    lda (zeropage_stack_fp),y\n    cmp #160\n    ldx #0\n    stx zeropage_stack_fp\n", "    lda $c802\n    ldx #1\n    stx zeropage_stack_fp\n    ldy #1\n    cmp #160\n    ldx #0\n    stx zeropage_stack_fp\n");
}
test "available stack load refreshes demanded NZ and retains a real simultaneous flag definition" {
    try check(source, "    lda $c802\n    ldy #2\n    lda (zeropage_stack_fp),y\n    beq done\n    nop\ndone:\n", "    lda $c802\n    ldy #2\n    ora #0\n    beq done\n    nop\ndone:\n");
    try check(source, "    lda $c802\n    ldy #2\n    lda (zeropage_stack_fp),y\n    lda (zeropage_stack_fp),y\n", "    lda $c802\n    ldy #2\n    ora #0\n");
}
test "available stack load can use an actual prior indirect load" {
    const start = "    ldy #2\n    lda (zeropage_stack_fp),y\n    cmp #64\n";
    try check(source, start ++ "    lda (zeropage_stack_fp),y\n    cmp #160\n", start ++ "    cmp #160\n");
    try check(source, "    lda $c802\n    ldy #2\n    lda (zeropage_stack_fp),y\n    lda (zeropage_stack_fp),y\n    cmp #160\n", "    lda $c802\n    ldy #2\n    cmp #160\n");
}
test "available stack load rejects loops calls unknown effects and missing producers" {
    try check(source, "    lda $c802\nloop:\n    cmp #0\n    bne loop\n" ++ read, null);
    try check(source, read, null);
    try check(source, "    lda $c802\n    adc #0\n" ++ read, null);
    try check(source, "    lda $c802\n    sta (opaque),y\n" ++ read, null);
    try check(source, "    lda $c802\n    jsr $ffd2\n" ++ read, null);
    try check(source, "    lda $c802\n    pha\n    pla\n" ++ read, null);
}
test "available stack load protects public and physical observer programs" {
    const a = std.testing.allocator;
    const exported = try std.mem.replaceOwned(u8, a, source, "fn f(", "export fn f(");
    defer a.free(exported);
    try check(exported, "    lda $c802\n" ++ read, null);
    for ([_][]const u8{ "0xc802", "0x0100", "0x2000" }) |address| {
        const body = try std.fmt.allocPrint(a, "const p:*volatile u8=@ptrFromInt({s});_=p.*;_=f(7);", .{address});
        defer a.free(body);
        const observing = try std.mem.replaceOwned(u8, a, source, "_=f(7);", body);
        defer a.free(observing);
        try check(observing, "    lda $c802\n" ++ read, null);
    }
}

fn checkStoreMode(text: []const u8, head: []const u8, body: []const u8, want: ?[]const u8, mode: Mode) !void {
    const a = std.testing.allocator;
    const parsed = try parser.parseSource(a, text);
    defer parsed.deinit(a);
    const input = try std.mem.concat(a, u8, &.{ head, body, suffix });
    defer a.free(input);
    const result = try rewriteInternal(a, parsed.program, input, mode);
    defer if (result) |r| a.free(r);
    if (want) |expected| {
        const full = try std.mem.concat(a, u8, &.{ head, expected, suffix });
        defer a.free(full);
        try std.testing.expectEqualStrings(full, result orelse return error.ExpectedIdempotentPointerStore);
    } else try std.testing.expect(result == null);
}
fn checkStores(body: []const u8, want: ?[]const u8) !void {
    try checkStoreMode(source, prefix, body, want, .stores);
}
test "idempotent pointer stores retain all producers and unknown startup writes" {
    try checkStores("    ldy #$c8\n    sty zeropage_stack_sp+1\n", "    ldy #$c8\n");
    try checkStores("    lda #$c8\n    sta zeropage_stack_fp+1\n", "    lda #$c8\n");
    try checkStores("    ldx #0\n    stx zeropage_stack_sp\n", "    ldx #0\n");
    try checkStores("    ldy #0\n    sty zeropage_stack_fp\n", "    ldy #0\n");
    // The expected full prefix retains SP/FP initialization from unknown main.
}
test "idempotent pointer stores keep necessary different bytes and unknown registers" {
    try checkStores("    ldy #$c9\n    sty zeropage_stack_sp+1\n", null);
    try checkStores("    ldy #1\n    sty zeropage_stack_fp\n", null);
    try checkStores("    ldy $c100\n    sty zeropage_stack_sp+1\n", null);
    try checkStores("    ldy #$c8\n    iny\n    sty zeropage_stack_sp+1\n", null);
}
test "idempotent pointer stores meet all source register paths" {
    const start = "    lda $c100\n    cmp #1\n    beq other\n    ldy #$c8\n    jmp join\nother:\n";
    try checkStores(start ++ "    ldy #$c8\njoin:\n    sty zeropage_stack_sp+1\n", start ++ "    ldy #$c8\njoin:\n");
    try checkStores(start ++ "    ldy #$c9\njoin:\n    sty zeropage_stack_sp+1\n", null);
}
test "idempotent pointer stores retain alias clobbers and unrelated writes" {
    try checkStores("    ldy #$c8\n    lda #$c9\n    sta $f8\n    sty zeropage_stack_sp+1\n", null);
    try checkStores("    ldy #$c8\n    sty $c800\n", null);
    try checkStores("    ldy #0\n    sty (zeropage_stack_sp),y\n", null);
}
test "idempotent pointer stores preserve actual hardware events and live NZ" {
    try checkStores("    ldy #$c8\n    pha\n    pla\n    sty zeropage_stack_sp+1\n    php\n    pla\n", "    ldy #$c8\n    pha\n    pla\n    php\n    pla\n");
}
test "idempotent pointer stores distinguish a same-page range from varying low bytes" {
    const a = std.testing.allocator;
    const head = try std.mem.replaceOwned(u8, a, prefix, "    jsr f\n", "    jsr f\n    lda #1\n    sta zeropage_stack_sp\n    jsr f\n");
    defer a.free(head);
    try checkStoreMode(source, head, "    ldy #$c8\n    sty zeropage_stack_sp+1\n", "    ldy #$c8\n", .stores);
    try checkStoreMode(source, head, "    ldy #0\n    sty zeropage_stack_sp\n", null, .stores);
    // Equal values can vary between calls; no single constant is required.
    try checkStoreMode(source, head, "    ldy zeropage_stack_sp\n    sty zeropage_stack_sp\n", "    ldy zeropage_stack_sp\n", .stores);
}
test "idempotent pointer stores retain high-byte restores across incoming pages" {
    const a = std.testing.allocator;
    const head = try std.mem.replaceOwned(u8, a, prefix, "    jsr f\n", "    jsr f\n    lda #$c9\n    sta zeropage_stack_sp+1\n    jsr f\n");
    defer a.free(head);
    try checkStoreMode(source, head, "    ldy #$c8\n    sty zeropage_stack_sp+1\n", null, .stores);
    try checkStoreMode(source, head, "    ldy zeropage_stack_sp+1\n    sty zeropage_stack_sp+1\n", "    ldy zeropage_stack_sp+1\n", .stores);
}
test "idempotent pointer stores retain known high bytes when low is unknown" {
    try checkStores("    inc zeropage_stack_sp\n    ldy #$c8\n    sty zeropage_stack_sp+1\n", "    inc zeropage_stack_sp\n    ldy #$c8\n");
}
test "idempotent pointer stores retain cross-page allocation and deallocation" {
    const a = std.testing.allocator;
    const text = try std.mem.replaceOwned(u8, a, source, "0xc800", "0xc8fd");
    defer a.free(text);
    const head = try std.mem.replaceOwned(u8, a, prefix, "    lda #0\n", "    lda #$fd\n");
    defer a.free(head);
    const body = "    lda #0\n    sta zeropage_stack_sp\n    lda #$c9\n    sta zeropage_stack_sp+1\n    ldy #$fd\n    sty zeropage_stack_sp\n    ldy #$c8\n    sty zeropage_stack_sp+1\n";
    try checkStoreMode(text, head, body, null, .stores);
}
test "idempotent pointer stores use actual relocated ZP bindings" {
    const a = std.testing.allocator;
    const text = try std.mem.replaceOwned(u8, a, source, "stack in frames;", "stack in frames zp sp 0xe0 fp 0xe2;");
    defer a.free(text);
    const one = try std.mem.replaceOwned(u8, a, prefix, "$f7", "$e0");
    defer a.free(one);
    const head = try std.mem.replaceOwned(u8, a, one, "$f9", "$e2");
    defer a.free(head);
    try checkStoreMode(text, head, "    ldy #$c8\n    sty zeropage_stack_sp+1\n", "    ldy #$c8\n", .stores);
    try checkStoreMode(text, prefix, "    ldy #$c8\n    sty zeropage_stack_sp+1\n", null, .stores);
}
test "idempotent pointer stores keep public and source-observed pointer programs" {
    const a = std.testing.allocator;
    const exported = try std.mem.replaceOwned(u8, a, source, "fn f(", "export fn f(");
    defer a.free(exported);
    try checkStoreMode(exported, prefix, "    ldy #$c8\n    sty zeropage_stack_sp+1\n", null, .stores);
    for ([_][]const u8{ "0xc800", "0x100", "0x2000", "0xf7", "0xf8", "0xf9", "0xfa" }) |address| {
        const body = try std.fmt.allocPrint(a, "const p:*volatile u8=@ptrFromInt({s});_=p.*;_=f(7);", .{address});
        defer a.free(body);
        const observing = try std.mem.replaceOwned(u8, a, source, "_=f(7);", body);
        defer a.free(observing);
        try checkStoreMode(observing, prefix, "    ldy #$c8\n    sty zeropage_stack_sp+1\n", null, .stores);
    }
}
test "idempotent pointer stores combine with reads in one unchanged-state proof" {
    const body = "    lda $c802\n    ldy #2\n    lda (zeropage_stack_fp),y\n    cmp #160\n    ldy #$c8\n    sty zeropage_stack_sp+1\n";
    try checkStoreMode(source, prefix, body, "    lda $c802\n    ldy #2\n    cmp #160\n    ldy #$c8\n", .combined);
    try checkStores(body, "    lda $c802\n    ldy #2\n    lda (zeropage_stack_fp),y\n    cmp #160\n    ldy #$c8\n");
}

test "available stack load reuses stored A and refreshes rather than deletes live NZ" {
    try check(source, "    lda $c100\n    sta $c802\n    cmp #3\n    lda $c802\n    cmp #160\n", "    lda $c100\n    sta $c802\n    cmp #3\n    cmp #160\n");
    try check(source, "    lda $c100\n    sta $c802\n    cmp #3\n    lda $c802\n    beq done\n    nop\ndone:\n", "    lda $c100\n    sta $c802\n    cmp #3\n    ora #0\n    beq done\n    nop\ndone:\n");
}
test "available stack load transfers actual stored X Y and refreshes full NZ" {
    try check(source, "    ldx $c100\n    stx $c802\n    lda $c101\n    lda $c802\n", "    ldx $c100\n    stx $c802\n    lda $c101\n    txa\n");
    try check(source, "    ldy $c100\n    sty $c802\n    lda $c101\n    lda $c802\n", "    ldy $c100\n    sty $c802\n    lda $c101\n    tya\n");
    try check(source, "    ldx $c802\n    lda $c101\n    lda $c802\n", "    ldx $c802\n    lda $c101\n    txa\n");
}
test "available stack load transfer meets all predecessors and kills aliases and source registers" {
    const start = "    lda $c100\n    cmp #1\n    beq other\n    ldx $c802\n    jmp join\nother:\n";
    try check(source, start ++ "    ldx $c802\njoin:\n    lda $c802\n", start ++ "    ldx $c802\njoin:\n    txa\n");
    try check(source, start ++ "    ldx $c803\njoin:\n    lda $c802\n", null);
    try check(source, "    ldx $c802\n    inc $c802\n    lda $c802\n", null);
    try check(source, "    ldx $c802\n    inx\n    lda $c802\n", null);
    try check(source, "    ldx $c802\n    sta (opaque),y\n    lda $c802\n", null);
    try check(source, "    ldx $c802\n    jsr f\n    lda $c802\n", null);
    try check(source, "    ldx $c802\n    pha\n    pla\n    lda $c802\n", null);
}
test "available stack load transfer preserves the actual source Y index and rejects forced byte facts" {
    try check(source, "    ldy #2\n    sty $c802\n    lda (zeropage_stack_fp),y\n", "    ldy #2\n    sty $c802\n    tya\n");
    try check(source, "    ldx $c802\n    lda @b $c802\n", null);
    try check(source, "    ldx @b $c802\n    lda $c802\n", null);
    try check(source, "    ldx $c802\n    sta @b $c802\n    lda $c802\n", null);
}
