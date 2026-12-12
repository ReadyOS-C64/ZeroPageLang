// A source bound for a private record with a counted, append-only log.
// At stable points count <= number of nonempty slots <= capacity. A
// temporary insertion may increase the right hand side. Its callback
// only receives the prefix, so it cannot append or reset the record.
// Arithmetic here is the binary arithmetic of the source ABI.
const std = @import("std");
const ast = @import("../../ast.zig");
const roots = @import("reachability.zig");
const Text = []const u8;
const Expr = ast.Expr;
const Stmt = ast.Stmt;
fn same(a: Text, b: Text) bool {
    return std.mem.eql(u8, a, b);
}

pub const Proof = struct { root: Text, bytes: u16, capacity: u16 };

fn path(name: Text, base: Text, key: Text) bool {
    return name.len == base.len + 1 + key.len and name[base.len] == '_' and
        std.mem.startsWith(u8, name, base) and std.mem.endsWith(u8, name, key);
}
fn number(e: Expr, n: u16) bool {
    return e == .value and e.value == .int and e.value.int == n;
}
fn ident(e: Expr, name: Text) bool {
    return e == .value and e.value == .ident and same(e.value.ident, name);
}
fn field(e: Expr, base: Text, key: Text) bool {
    return e == .value and e.value == .field and same(e.value.field.base, base) and same(e.value.field.field, key);
}
fn flag(e: Expr, value: bool) bool {
    return e == .value and e.value == .bool and e.value.bool == value;
}
fn immutable(s: Stmt) ?ast.VarDecl {
    return if (s == .var_decl and !s.var_decl.mutable and s.var_decl.ty == null) s.var_decl else null;
}
fn array(ty: ast.Type, len: u16, elem: ast.ScalarType) bool {
    return ty == .array and ty.array.len == len and ty.array.elem == .scalar and ty.array.elem.scalar == elem;
}
fn clearFlag(s: ast.IfStmt, name: Text) bool {
    return s.payload_name == null and s.else_body.len == 0 and s.then_body.len == 1 and
        s.then_body[0] == .assign and same(s.then_body[0].assign.name, name) and flag(s.then_body[0].assign.value, false);
}

const Schema = struct {
    p: ast.Program,
    root: Text,
    record: ast.StructDecl,
    prefix: ast.StructDecl,
    entries: Text,
    nested: Text,
    tag: ast.EnumDecl,
    n: u16,

    fn init(a: std.mem.Allocator, p: ast.Program, v: ast.StructVar) !?Schema {
        const rec = p.findStruct(v.type_name) orelse return null;
        const f = rec.fields;
        if (f.len < 6 or f[0].ty != .custom or f[4].ty != .u8 or f[5].ty != .custom) return null;
        const prefix = p.findStruct(f[0].ty.custom) orelse return null;
        if (prefix.fields.len != 1 or prefix.fields[0].ty != .array) return null;
        const slots = prefix.fields[0].ty.array;
        const n = slots.len;
        if (n == 0 or n > 40 or slots.elem != .custom or !same(slots.elem.custom, f[5].ty.custom) or
            !array(f[1].ty, n, .u8) or !array(f[2].ty, n + 1, .u16) or !array(f[3].ty, n + 1, .u16)) return null;
        const tag = p.findEnum(slots.elem.custom) orelse return null;
        const entries = prefix.fields[0].name;
        const nested = try std.mem.concat(a, u8, &.{ f[0].name, "_", entries });
        if (f.len + 6 * n > 255 or v.fields.len != f.len) return null;
        for (f, v.fields, 0..) |decl, init_field, i| {
            if (same(decl.name, nested) or !same(decl.name, init_field.name)) return null;
            if (i >= 6 and decl.ty != .u8 and !(decl.ty == .custom and p.findEnum(decl.ty.custom) != null)) return null;
            if (i >= 1 and i <= 3) {
                if (init_field.value != .array_literal) return null;
                for (init_field.value.array_literal.values) |e| if (e != .value or e.value != .int) return null;
            }
            if (i >= 4 and init_field.value != .value) return null;
        }
        const schema = Schema{ .p = p, .root = v.name, .record = rec, .prefix = prefix, .entries = entries, .nested = nested, .tag = tag, .n = n };
        const first = v.fields[0].value;
        if (first != .struct_literal or !same(first.struct_literal.type_name, prefix.name) or first.struct_literal.fields.len != 1) return null;
        const cells = first.struct_literal.fields[0];
        if (!same(cells.name, entries) or cells.value != .array_literal or cells.value.array_literal.values.len != n) return null;
        for (cells.value.array_literal.values) |e| if (!schema.mark(e, false)) return null;
        if (!number(v.fields[4].value, 0) or !schema.mark(v.fields[5].value, true)) return null;
        return schema;
    }

    fn mark(s: Schema, e: Expr, occupied: bool) bool {
        if (e != .value) return false;
        const key = switch (e.value) {
            .field => |f| if (same(f.base, s.tag.name)) f.field else return false,
            .enum_literal => |l| if (same(l.enum_name orelse s.tag.name, s.tag.name)) l.tag else return false,
            else => return false,
        };
        for (s.tag.tags) |t| if (same(t.name, key)) return (t.value != 0) == occupied;
        return false;
    }

    fn nonzero(s: Schema, e: Expr) bool {
        if (s.mark(e, true)) return true;
        if (e != .call) return false;
        const f = s.p.findFunction(e.call.target) orelse return false;
        if (f.return_type != .custom or !same(f.return_type.custom, s.tag.name) or f.body.len != 1 or
            f.body[0] != .return_expr or f.body[0].return_expr != .switch_expr) return false;
        const arms = f.body[0].return_expr.switch_expr.prongs;
        if (arms.len == 0) return false;
        for (arms) |arm| if (!s.mark(arm.value, true)) return false;
        return true;
    }

    fn role(s: Schema, ty: ast.Type) ?Role {
        switch (ty) {
            .pointer => |ptr| {
                if (ptr.child == .scalar) return if (ptr.is_many and ptr.is_volatile and ptr.child.scalar == .u8) .display else null;
                if (ptr.is_many or ptr.is_volatile) return null;
                if (same(ptr.child.custom, s.record.name)) return .record;
                if (same(ptr.child.custom, s.prefix.name)) return .prefix;
                return null;
            },
            .custom => |t| return if (same(t, s.prefix.name)) .copy else if (s.p.findEnum(t) != null) .scalar else null,
            .u8, .u16, .usize, .bool => return .scalar,
            else => return null,
        }
    }
};

const Role = enum { scalar, record, prefix, copy, display };
const Binding = struct { name: Text, role: Role, limit: u32 = 65536, writable: bool = false };

const Scope = struct {
    schema: *const Schema,
    bindings: *[64]Binding,
    len: usize = 0,
    record: ?Text = null,
    prefix: ?Text = null,
    main: bool = false,

    fn get(self: Scope, name: Text) ?Binding {
        for (self.bindings[0..self.len]) |b| if (same(b.name, name)) return b;
        return null;
    }
    fn bind(self: *Scope, b: Binding) bool {
        if (self.len == self.bindings.len or self.get(b.name) != null or self.schema.p.findArray(b.name) != null or self.schema.p.findTypeDecl(b.name) != null) return false;
        if (self.record) |base| {
            if (self.main and same(base, b.name)) return false;
            if (path(b.name, base, self.schema.nested)) return false;
            for (self.schema.record.fields) |f| if (path(b.name, base, f.name)) return false;
        }
        if (self.prefix) |base| if (path(b.name, base, self.schema.entries)) return false;
        self.bindings[self.len] = b;
        self.len += 1;
        return true;
    }
    fn arg(self: Scope, e: Expr, role: Role) bool {
        if (role == .scalar) return self.expr(e);
        if (role == .copy and self.main and field(e, self.schema.root, self.schema.record.fields[0].name)) return true;
        if (e != .value or e.value != .ident) return false;
        return (self.get(e.value.ident) orelse return false).role == role;
    }
    fn call(self: Scope, c: ast.CallExpr) bool {
        const f = self.schema.p.findFunction(c.target) orelse return false;
        if (same(f.name, "main") or f.params.len != c.args.len) return false;
        for (f.params, c.args) |param, e| if (!self.arg(e, self.schema.role(param.ty) orelse return false)) return false;
        return true;
    }
    // Exclusive upper bounds survive immutable copies and constant table
    // lookups. A declaration length alone never bounds a runtime subscript.
    fn limit(self: Scope, e: Expr) u32 {
        if (e == .value) return switch (e.value) {
            .int => |n| @as(u32, n) + 1,
            .ident => |id| if (self.get(id)) |b| b.limit else 65536,
            else => 65536,
        };
        if (e != .array_index) return 65536;
        const c = self.schema.p.findArray(e.array_index.name) orelse return 65536;
        if (c.ty.elem != .scalar or c.ty.elem.scalar != .u8 or self.limit(e.array_index.index.*) > c.values.len) return 65536;
        var hi: u32 = 0;
        for (c.values) |v| {
            if (v != .value or v.value != .int) return 65536;
            hi = @max(hi, @as(u32, v.value.int) + 1);
        }
        return hi;
    }
    fn expr(self: Scope, e: Expr) bool {
        return switch (e) {
            .value => |v| switch (v) {
                .ident => |id| (self.get(id) orelse return false).role == .scalar,
                .field => |f| blk: {
                    if (self.schema.p.findEnum(f.base) != null) break :blk true;
                    if (!same(f.base, self.record orelse return false)) return false;
                    for (self.schema.record.fields[4..]) |decl| if (same(f.field, decl.name)) break :blk true;
                    break :blk false;
                },
                .int, .char, .bool, .enum_literal => true,
                else => false,
            },
            .array_index => |v| blk: {
                if (!self.expr(v.index.*)) return false;
                const bound = self.limit(v.index.*);
                if (self.schema.p.findArray(v.name)) |c| break :blk bound <= c.values.len;
                if (self.prefix) |base| if (path(v.name, base, self.schema.entries)) break :blk bound <= self.schema.n;
                break :blk false;
            },
            .call => |c| self.call(c),
            .add, .sub, .eq, .ne, .lt, .lte, .gt, .gte, .bool_and, .bool_or => |b| self.expr(b.lhs.*) and self.expr(b.rhs.*),
            .not => |v| self.expr(v.*),
            .if_expr => |v| v.payload_name == null and self.expr(v.condition.*) and self.expr(v.then_expr.*) and self.expr(v.else_expr.*),
            .switch_expr => |v| blk: {
                if (!self.expr(v.operand.*)) return false;
                for (v.prongs) |arm| if (arm.payload_name != null or !self.expr(arm.value)) return false;
                break :blk true;
            },
            .c64_wait_petscii => true,
            else => false,
        };
    }
    fn local(self: *Scope, v: ast.VarDecl) bool {
        const r = if (v.ty) |ty| self.schema.role(ty) orelse return false else Role.scalar;
        const s = self.schema;
        var hi: u32 = 65536;
        switch (r) {
            .scalar => {
                if (!self.expr(v.init)) return false;
                if (!v.mutable) {
                    hi = self.limit(v.init);
                    if (self.record) |base| if (field(v.init, base, s.record.fields[4].name)) {
                        hi = s.n + 1;
                    };
                }
            },
            .display => if (v.mutable or v.init != .ptr_from_int or !(number(v.init.ptr_from_int.*, 0x400) or number(v.init.ptr_from_int.*, 0xd800))) return false,
            .prefix, .record => {
                if (v.mutable or v.init != .address_of or v.init.address_of.index != null) return false;
                const name = v.init.address_of.name;
                if (r == .record) {
                    if (!self.main or !same(name, s.root)) return false;
                } else {
                    if (self.prefix != null or !path(name, self.record orelse return false, s.record.fields[0].name)) return false;
                    self.prefix = v.name;
                }
            },
            .copy => return false,
        }
        return self.bind(.{ .name = v.name, .role = r, .limit = hi, .writable = v.mutable });
    }

    fn scalarWrite(self: Scope, name: Text, e: Expr) bool {
        if (!self.expr(e)) return false;
        if (self.get(name)) |b| return b.role == .scalar and b.writable;
        const base = self.record orelse return false;
        const fields = self.schema.record.fields;
        if (path(name, base, fields[5].name)) return self.schema.nonzero(e);
        for (fields[6..]) |f| if (path(name, base, f.name)) return true;
        return false;
    }
    fn store(self: Scope, v: ast.ArrayAssign) bool {
        if (!self.expr(v.index) or !self.expr(v.value)) return false;
        if (self.get(v.name)) |b| return b.role == .display;
        const base = self.record orelse return false;
        for (self.schema.record.fields[1..4]) |f| if (path(v.name, base, f.name)) return self.limit(v.index) <= f.ty.array.len;
        return false;
    }

    // Clear all entries and reset the counter with no intermediate exit,
    // alias or call. Subsequent statements see the restored invariant.
    fn reset(self: Scope, body: []const Stmt) bool {
        const s = self.schema;
        const base = self.record orelse return false;
        if (body.len < 3 or body[0] != .for_stmt or body[1] != .for_stmt or body[2] != .assign) return false;
        for (body[0..2], 0..) |st, k| {
            const loop = st.for_stmt;
            const item = loop.item_name orelse return false;
            if (loop.source != .range or loop.source.range != .int or loop.source.range.int != s.n + k or
                loop.index_name != null or self.get(item) != null or loop.body.len != 2) return false;
            for (loop.body, 0..) |write, j| {
                if (write != .array_assign) return false;
                const v = write.array_assign;
                const key = 2 * k + j;
                if (!path(v.name, base, if (key == 0) s.nested else s.record.fields[key].name) or !ident(v.index, item)) return false;
                if (key == 0) {
                    if (!s.mark(v.value, false)) return false;
                } else if (v.value != .value or v.value.value != .int) return false;
            }
        }
        return path(body[2].assign.name, base, s.record.fields[4].name) and number(body[2].assign.value, 0);
    }

    // The successful arm is dominated by both tests of the same immutable
    // index. No effects are allowed between the empty test and publication.
    fn insert(self: Scope, body: []const Stmt) bool {
        const s = self.schema;
        const base = self.record orelse return false;
        if (body.len < 5 or body[0] != .var_decl or !flag(body[0].var_decl.init, true)) return false;
        const valid = body[0].var_decl.name;
        var scope = self;
        if (!scope.local(body[0].var_decl)) return false;
        for (body[1..5]) |st| if (st != .if_stmt or st.if_stmt.payload_name != null) return false;
        const guard = body[1].if_stmt;
        if (guard.condition != .gte or !clearFlag(guard, valid)) return false;
        const test_index = guard.condition.gte.lhs.*;
        if (test_index != .value or test_index.value != .ident or !number(guard.condition.gte.rhs.*, s.n)) return false;
        const index = test_index.value.ident;
        if (same(index, valid) or !self.expr(test_index) or (self.get(index) orelse return false).writable) return false;
        const extra = body[2].if_stmt;
        if (!clearFlag(extra, valid) or extra.condition != .ne or extra.condition.ne.lhs.* != .value or
            extra.condition.ne.rhs.* != .value or !self.expr(extra.condition)) return false;
        const check = body[3].if_stmt;
        if (!ident(check.condition, valid) or check.then_body.len != 1 or check.else_body.len != 0 or check.then_body[0] != .if_stmt) return false;
        const reject = check.then_body[0].if_stmt;
        if (!clearFlag(reject, valid) or reject.condition != .ne or reject.condition.ne.lhs.* != .array_index or !s.mark(reject.condition.ne.rhs.*, false)) return false;
        const read = reject.condition.ne.lhs.array_index;
        if (!path(read.name, base, s.nested) or !ident(read.index.*, index)) return false;
        const commit = body[4].if_stmt;
        const b = commit.then_body;
        if (!ident(commit.condition, valid) or b.len < 6 or b[0] != .var_decl or b[3] != .array_assign or b[4] != .array_assign or b[5] != .assign) return false;
        const tag = immutable(b[1]) orelse return false;
        const count = immutable(b[2]) orelse return false;
        if (!field(tag.init, base, s.record.fields[5].name) or !field(count.init, base, s.record.fields[4].name)) return false;
        var arm = scope;
        if (!arm.local(b[0].var_decl) or !arm.local(tag) or !arm.local(count)) return false;
        const set = b[3].array_assign;
        const log = b[4].array_assign;
        const step = b[5].assign;
        if (!path(set.name, arm.prefix orelse return false, s.entries) or !ident(set.index, index) or !ident(set.value, tag.name) or
            !path(log.name, base, s.record.fields[1].name) or !ident(log.index, count.name) or !ident(log.value, index) or
            !path(step.name, base, s.record.fields[4].name) or step.value != .add or !ident(step.value.add.lhs.*, count.name) or !number(step.value.add.rhs.*, 1)) return false;
        return arm.walk(b[6..]) and scope.walk(commit.else_body) and scope.walk(body[5..]);
    }

    fn trial(self: Scope, branch: ast.IfStmt) bool {
        const s = self.schema;
        const base = self.prefix orelse return false;
        const b = branch.then_body;
        if (branch.condition != .eq or branch.condition.eq.lhs.* != .array_index or !s.mark(branch.condition.eq.rhs.*, false) or
            !self.expr(branch.condition) or b.len < 3 or b[0] != .array_assign or b[2] != .array_assign) return false;
        const read = branch.condition.eq.lhs.array_index;
        const idx = read.index.*;
        if (!path(read.name, base, s.entries) or idx != .value or idx.value != .ident) return false;
        if ((self.get(idx.value.ident) orelse return false).writable) return false;
        const put = b[0].array_assign;
        const undo = b[2].array_assign;
        if (!same(put.name, read.name) or !same(undo.name, read.name) or !ident(put.index, idx.value.ident) or !ident(undo.index, idx.value.ident) or
            put.value != .value or !self.expr(put.value) or !s.mark(undo.value, false)) return false;
        const result = immutable(b[1]) orelse return false;
        if (result.init != .call or result.init.call.args.len != 1 or !ident(result.init.call.args[0], base)) return false;
        var arm = self;
        return arm.local(result) and arm.walk(b[3..]) and self.walk(branch.else_body);
    }
    fn walk(initial: Scope, body: []const Stmt) bool {
        var self = initial;
        for (body) |st| switch (st) {
            .var_decl => |v| if (!self.local(v)) return false,
            .assign => |v| if (!self.scalarWrite(v.name, v.value)) return false,
            .bit_or_assign => |v| if (self.get(v.name) == null or !self.scalarWrite(v.name, v.value)) return false,
            .array_assign => |v| if (!self.store(v)) return false,
            .call => |c| if (!self.call(c)) return false,
            .return_expr => |e| if (!self.expr(e)) return false,
            .if_stmt => |v| {
                if (v.payload_name != null) return false;
                if (self.trial(v)) continue;
                if (!self.expr(v.condition) or !self.walk(v.then_body) or !self.walk(v.else_body)) return false;
            },
            .while_stmt => |v| if (!self.expr(v.condition) or !self.walk(v.body)) return false,
            .for_stmt => |v| {
                if (v.source != .range or v.index_name != null) return false;
                const n = switch (v.source.range) {
                    .int => |n| n,
                    .array_len => |name| (self.schema.p.findArray(name) orelse return false).ty.len,
                };
                var iter = self;
                if (!iter.bind(.{ .name = v.item_name orelse return false, .role = .scalar, .limit = n }) or !iter.walk(v.body)) return false;
            },
            .inline_asm => {}, // restricted by boundedLeafIndexBytes
            .builtin => |v| if (v != .screen_clear and v != .puts_at) return false,
            else => return false,
        };
        return true;
    }
};

/// Requires semantically valid static-frame source. Consumers still check
/// actual object addresses, control flow, page costs and the moved bytes.
pub fn prove(a: std.mem.Allocator, p: ast.Program) !?Proof {
    if (p.zeropage_module != null or p.module_bindings.len != 0 or p.zeropage_options.declared) return null;
    const main = p.findFunction("main") orelse return null;
    if (main.params.len != 0 or main.body.len == 0 or main.body[0] != .struct_var) return null;
    const s = try Schema.init(a, p, main.body[0].struct_var) orelse return null;
    _ = try @import("placement_domains.zig").boundedLeafIndexBytes(a, p, .{ .start = 0x801, .end = 0x8000 }) orelse return null;
    var retained = try roots.collectProgram(a, p);
    defer retained.deinit();
    for (p.functions) |f| {
        if (!retained.contains(f.name)) continue;
        var bindings: [64]Binding = undefined;
        var scope = Scope{ .schema = &s, .bindings = &bindings, .main = same(f.name, "main") };
        if (!scope.main and roots.rootReason(p, f) != null) return null;
        if (f.return_type != .void and s.role(f.return_type) != Role.scalar) return null;
        if (scope.main) {
            scope.record = s.root;
            if (!scope.walk(f.body[1..])) return null;
            continue;
        }
        for (f.params, 0..) |param, i| {
            const role = s.role(param.ty) orelse return null;
            switch (role) {
                .record => if (i != 0) return null else {
                    scope.record = param.name;
                },
                .prefix, .copy => if (i != 0) return null else {
                    scope.prefix = param.name;
                },
                else => {},
            }
            if (!scope.bind(.{ .name = param.name, .role = role })) return null;
        }
        if (scope.reset(f.body)) {
            if (!scope.walk(f.body[3..])) return null;
        } else if (f.params.len == 2 and f.params[1].ty == .u8 and scope.insert(f.body)) {
            continue;
        } else if (!scope.walk(f.body)) return null;
    }
    return .{ .root = s.root, .bytes = @intCast(s.record.fields.len + 6 * s.n), .capacity = s.n };
}
