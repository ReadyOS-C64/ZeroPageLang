const std = @import("std");
const layout = @import("branch_layout.zig");
const machine = @import("instruction.zig");

// Complete literal incoming control edges and same-scope fallthrough.
pub const Graph = struct {
    pub const absent = std.math.maxInt(usize);
    const Edge = struct { from: usize, next: usize };
    heads: []usize,
    edges: std.ArrayList(Edge) = .empty,
    seen: []bool,
    pending: std.ArrayList(usize) = .empty,

    pub fn init(a: std.mem.Allocator, graph: layout.Analysis) !Graph {
        const heads = try a.alloc(usize, graph.nodes.items.len);
        errdefer a.free(heads);
        @memset(heads, absent);
        const seen = try a.alloc(bool, heads.len);
        errdefer a.free(seen);
        var result: Graph = .{ .heads = heads, .seen = seen };
        errdefer result.edges.deinit(a);
        for (graph.nodes.items, 0..) |node, i| {
            const inst = machine.Instruction.parse(node.text);
            if (inst) |op| {
                if (op.op == .rts or op.op == .rti or op.op == .brk) continue;
                if (op.op == .jmp or op.op == .jsr or layout.conditional(op.op)) {
                    if (op.operand == .direct and op.operand.direct.offset == 0) {
                        if (graph.target(op.operand.direct.name)) |target| try result.add(a, i, target);
                    }
                    // External calls still return through the next node. A
                    // path through that call must reach preserves and fail,
                    // rather than silently disappearing from a later meet.
                    if (op.op == .jmp) continue;
                }
            }
            if (node.zone == .code and i + 1 < heads.len and graph.nodes.items[i + 1].zone == .code and graph.nodes.items[i + 1].scope == node.scope)
                try result.add(a, i, i + 1);
        }
        return result;
    }
    pub fn deinit(self: *Graph, a: std.mem.Allocator) void {
        a.free(self.heads);
        a.free(self.seen);
        self.edges.deinit(a);
        self.pending.deinit(a);
    }
    fn add(self: *Graph, a: std.mem.Allocator, from: usize, to: usize) !void {
        try self.edges.append(a, .{ .from = from, .next = self.heads[to] });
        self.heads[to] = self.edges.items.len - 1;
    }
};

test "CFG predecessors retain unsectioned calls into a function interior" {
    const a = std.testing.allocator;
    var graph = try layout.parseForSize(a, "* = $2000\n; zeropage_section_begin owner=function:main kind=code\nmain:\n    nop\ninside:\n    nop\n    rts\n; zeropage_section_end owner=function:main kind=code\nhook:\n    jsr inside\n    rts\n");
    defer graph.deinit(a);
    try std.testing.expect(graph.complete);
    var incoming = try Graph.init(a, graph);
    defer incoming.deinit(a);
    const target = graph.target("inside") orelse return error.ExpectedInteriorLabel;
    var edge = incoming.heads[target];
    while (edge != Graph.absent) {
        const from = incoming.edges.items[edge].from;
        if (graph.nodes.items[from].zone == .unsectioned and std.mem.eql(u8, graph.nodes.items[from].text, "jsr inside")) return;
        edge = incoming.edges.items[edge].next;
    }
    return error.MissingUnsectionedCallEdge;
}
