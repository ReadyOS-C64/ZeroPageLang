const std = @import("std");
const ast = @import("../../ast.zig");
const frame_layout = @import("frame_layout.zig");

const SectionMarker = struct {
    owner: []const u8,
    kind: []const u8,
    lifetime: ?[]const u8 = null,
    address_space: ?[]const u8 = null,
};

const Label = struct {
    name: []const u8,
    address: u16,
};

const Section = struct {
    owner: []const u8,
    kind: []const u8,
    lifetime: []const u8,
    address_space: []const u8,
    end_address: ?u16 = null,
    labels: std.ArrayList(Label),

    fn deinit(self: *Section, allocator: std.mem.Allocator) void {
        allocator.free(self.owner);
        allocator.free(self.kind);
        allocator.free(self.lifetime);
        allocator.free(self.address_space);
        for (self.labels.items) |label| allocator.free(label.name);
        self.labels.deinit(allocator);
    }
};

const LabelMap = struct {
    bytes: []u8,
    map: std.StringHashMap(u16),

    fn load(allocator: std.mem.Allocator, labels_text: []const u8) !LabelMap {
        const bytes = try allocator.dupe(u8, labels_text);
        errdefer allocator.free(bytes);

        var label_map = std.StringHashMap(u16).init(allocator);
        errdefer label_map.deinit();

        var lines = std.mem.splitScalar(u8, bytes, '\n');
        while (lines.next()) |line| {
            var parts = std.mem.tokenizeAny(u8, line, " \t\r");
            const kind = parts.next() orelse continue;
            if (!std.mem.eql(u8, kind, "al")) continue;
            const addr_text = parts.next() orelse continue;
            const raw_label = parts.next() orelse continue;
            const label = if (std.mem.startsWith(u8, raw_label, ".")) raw_label[1..] else raw_label;
            const addr = try std.fmt.parseInt(u16, addr_text, 16);
            try label_map.put(label, addr);
        }

        return .{ .bytes = bytes, .map = label_map };
    }

    fn deinit(self: *LabelMap, allocator: std.mem.Allocator) void {
        self.map.deinit();
        allocator.free(self.bytes);
    }
};

pub fn emitJson(
    allocator: std.mem.Allocator,
    asm_text: []const u8,
    labels_text: []const u8,
    prg_path: []const u8,
    load_address: u16,
    prg_bytes: usize,
) ![]u8 {
    var label_map = try LabelMap.load(allocator, labels_text);
    defer label_map.deinit(allocator);

    var sections = try parseSections(allocator, asm_text, &label_map);
    defer {
        for (sections.items) |*section| section.deinit(allocator);
        sections.deinit(allocator);
    }

    var out: std.Io.Writer.Allocating = .init(allocator);
    errdefer out.deinit();
    const w = &out.writer;

    try w.writeAll("{\n  \"format\": \"zag64-map\",\n  \"version\": 1,\n  \"prg\": { \"path\": ");
    try writeJsonString(w, prg_path);
    try w.print(", \"load\": {d}, \"bytes\": {d} }},\n  \"sections\": [\n", .{ load_address, prg_bytes });

    for (sections.items, 0..) |section, index| {
        if (index != 0) try w.writeAll(",\n");
        const start = sectionStart(section);
        const end = sectionEnd(section, prgEnd(load_address, prg_bytes));
        try w.writeAll("    {\n      \"owner\": ");
        try writeJsonString(w, section.owner);
        try w.writeAll(",\n      \"kind\": ");
        try writeJsonString(w, section.kind);
        try w.writeAll(",\n      \"lifetime\": ");
        try writeJsonString(w, section.lifetime);
        try w.writeAll(",\n      \"address_space\": ");
        try writeJsonString(w, section.address_space);
        try w.writeAll(",\n      \"start\": ");
        try writeJsonNullableU16(w, start);
        try w.writeAll(",\n      \"end\": ");
        try writeJsonNullableU16(w, end);
        try w.writeAll(",\n      \"size\": ");
        if (start != null and end != null and end.? >= start.?) {
            try w.print("{d}", .{end.? - start.?});
        } else {
            try w.writeAll("0");
        }
        try w.writeAll(",\n      \"labels\": [");
        for (section.labels.items, 0..) |label, label_index| {
            if (label_index != 0) try w.writeAll(", ");
            try writeJsonString(w, label.name);
        }
        try w.writeAll("]\n    }");
    }

    try w.writeAll("\n  ]\n}\n");
    return try out.toOwnedSlice();
}

pub fn emitModuleMetadataJson(
    allocator: std.mem.Allocator,
    program: ast.Program,
    asm_text: []const u8,
    labels_text: []const u8,
    prg_path: []const u8,
    load_address: u16,
    prg_bytes: usize,
) ![]u8 {
    const module = program.zag64_module orelse return error.UnsupportedZag64Module;
    var label_map = try LabelMap.load(allocator, labels_text);
    defer label_map.deinit(allocator);

    var sections = try parseSections(allocator, asm_text, &label_map);
    defer {
        for (sections.items) |*section| section.deinit(allocator);
        sections.deinit(allocator);
    }

    var out: std.Io.Writer.Allocating = .init(allocator);
    errdefer out.deinit();
    const w = &out.writer;

    try w.writeAll("{\n  \"format\": \"zag64-module-metadata\",\n  \"version\": 1,\n  \"module_id\": ");
    try writeJsonString(w, module.id);
    try w.print(",\n  \"abi_version\": {d},\n  \"prg\": {{ \"path\": ", .{module.abi});
    try writeJsonString(w, prg_path);
    try w.print(", \"load\": {d}, \"bytes\": {d} }},\n  \"flags\": [],\n  \"exports\": [\n", .{ load_address, prg_bytes });

    for (module.exports, 0..) |export_decl, index| {
        if (index != 0) try w.writeAll(",\n");
        const function = program.findFunction(export_decl.function_name) orelse return error.UnknownZag64ModuleExport;
        try w.writeAll("    { \"name\": ");
        try writeJsonString(w, export_decl.name);
        try w.writeAll(", \"label\": ");
        try writeJsonString(w, function.name);
        try w.writeAll(", \"frame\": ");
        try writeJsonString(w, @tagName(frame_layout.effectivePolicy(program, function.name)));
        try w.writeAll(", \"params\": [");
        for (function.params, 0..) |param, param_index| {
            if (param_index != 0) try w.writeAll(", ");
            try w.writeAll("{ \"name\": ");
            try writeJsonString(w, param.name);
            try w.writeAll(", \"type\": ");
            try writeJsonType(w, program, param.ty);
            try w.writeAll(" }");
        }
        try w.writeAll("], \"return\": ");
        try writeJsonType(w, program, function.return_type);
        try w.writeAll(" }");
    }

    try w.writeAll("\n  ],\n  \"deps\": [");
    for (module.deps, 0..) |dep, index| {
        if (index != 0) try w.writeAll(", ");
        try w.writeAll("{ \"id\": ");
        try writeJsonString(w, dep);
        try w.writeAll(" }");
    }
    try w.writeAll("],\n  \"sections\": [\n");

    for (sections.items, 0..) |section, index| {
        if (index != 0) try w.writeAll(",\n");
        const start = sectionStart(section);
        const end = sectionEnd(section, prgEnd(load_address, prg_bytes));
        try w.writeAll("    { \"owner\": ");
        try writeJsonString(w, section.owner);
        try w.writeAll(", \"kind\": ");
        try writeJsonString(w, section.kind);
        try w.writeAll(", \"start\": ");
        try writeJsonNullableU16(w, start);
        try w.writeAll(", \"end\": ");
        try writeJsonNullableU16(w, end);
        try w.writeAll(", \"size\": ");
        if (start != null and end != null and end.? >= start.?) {
            try w.print("{d}", .{end.? - start.?});
        } else {
            try w.writeAll("0");
        }
        try w.writeAll(" }");
    }

    try w.writeAll("\n  ],\n  \"relocations\": []\n}\n");
    return try out.toOwnedSlice();
}

const module_binary_magic = "Z64M";
const module_binary_version: u8 = 1;
const module_binary_header_size: u16 = 40;
const module_binary_checksum_offset: usize = 14;
const module_binary_total_size_offset: usize = 10;
const module_binary_jump_table_offset_offset: usize = 26;
const module_binary_payload_offset_offset: usize = 30;
const module_binary_payload_len_offset: usize = 34;

pub fn emitModuleBinary(
    allocator: std.mem.Allocator,
    program: ast.Program,
    asm_text: []const u8,
    labels_text: []const u8,
    load_address: u16,
    prg_bytes: []const u8,
) ![]u8 {
    const module = program.zag64_module orelse return error.UnsupportedZag64Module;
    var label_map = try LabelMap.load(allocator, labels_text);
    defer label_map.deinit(allocator);

    var sections = try parseSections(allocator, asm_text, &label_map);
    defer {
        for (sections.items) |*section| section.deinit(allocator);
        sections.deinit(allocator);
    }

    const payload_range = selectModulePayloadRange(program, module, sections.items, load_address, prg_bytes.len);
    const prg_payload = if (prg_bytes.len >= 2) prg_bytes[2..] else prg_bytes[0..0];
    const selected_payload = if (payload_range) |range| blk: {
        const start_index = @as(usize, range.start - load_address);
        const len = @as(usize, range.end - range.start);
        if (start_index > prg_payload.len or start_index + len > prg_payload.len) return error.InvalidZag64ModulePayloadRange;
        break :blk prg_payload[start_index .. start_index + len];
    } else prg_payload[0..0];

    var out: std.ArrayList(u8) = .empty;
    errdefer out.deinit(allocator);

    try out.appendSlice(allocator, module_binary_magic);
    try out.append(allocator, module_binary_version);
    try out.append(allocator, @intCast(module.abi));
    try appendLe16(allocator, &out, 0);
    try appendLe16(allocator, &out, module_binary_header_size);
    try appendLe32(allocator, &out, 0);
    try appendLe16(allocator, &out, 0);
    try appendLe16(allocator, &out, @intCast(module.exports.len));
    try appendLe16(allocator, &out, @intCast(module.deps.len));
    try appendLe16(allocator, &out, @intCast(sections.items.len));
    try appendLe16(allocator, &out, 0);
    try appendLe16(allocator, &out, @intCast(module.exports.len));
    try appendLe32(allocator, &out, 0);
    try appendLe32(allocator, &out, 0);
    try appendLe32(allocator, &out, 0);
    try appendString(allocator, &out, module.id);

    for (module.exports) |export_decl| {
        const function = program.findFunction(export_decl.function_name) orelse return error.UnknownZag64ModuleExport;
        try appendString(allocator, &out, export_decl.name);
        try appendString(allocator, &out, function.name);
        try out.append(allocator, framePolicyByte(frame_layout.effectivePolicy(program, function.name)));
        if (function.params.len > 255) return error.UnsupportedZag64ModuleExport;
        try out.append(allocator, @intCast(function.params.len));
        for (function.params) |param| {
            try appendString(allocator, &out, param.name);
            try out.append(allocator, try typeByte(program, param.ty));
        }
        try out.append(allocator, try typeByte(program, function.return_type));
    }

    for (module.deps) |dep| {
        try appendString(allocator, &out, dep);
    }

    const final_end = prgEnd(load_address, prg_bytes.len);
    for (sections.items) |section| {
        const start = sectionStart(section);
        const end = sectionEnd(section, final_end);
        const size: u16 = if (start != null and end != null and end.? >= start.?) end.? - start.? else 0;
        try appendString(allocator, &out, section.owner);
        try appendString(allocator, &out, section.kind);
        try appendNullableU16(allocator, &out, start);
        try appendNullableU16(allocator, &out, end);
        try appendLe16(allocator, &out, size);
    }

    const payload_offset: u32 = @intCast(out.items.len);
    for (module.exports) |export_decl| {
        const function = program.findFunction(export_decl.function_name) orelse return error.UnknownZag64ModuleExport;
        const addr = label_map.map.get(function.name) orelse return error.UnknownZag64ModuleExport;
        try out.append(allocator, 0x4c);
        try appendLe16(allocator, &out, addr);
    }
    try out.appendSlice(allocator, selected_payload);

    const payload_len: u32 = @intCast(out.items.len - payload_offset);
    patchLe32(out.items, module_binary_total_size_offset, @intCast(out.items.len));
    patchLe32(out.items, module_binary_jump_table_offset_offset, payload_offset);
    patchLe32(out.items, module_binary_payload_offset_offset, payload_offset);
    patchLe32(out.items, module_binary_payload_len_offset, payload_len);
    patchLe16(out.items, module_binary_checksum_offset, moduleBinaryChecksum(out.items));

    return try out.toOwnedSlice(allocator);
}

const PayloadRange = struct {
    start: u16,
    end: u16,
};

fn selectModulePayloadRange(program: ast.Program, module: ast.Zag64Module, sections: []const Section, load_address: u16, prg_bytes: usize) ?PayloadRange {
    var selected: ?PayloadRange = null;
    const final_end = prgEnd(load_address, prg_bytes);
    for (sections) |section| {
        if (!sectionContributesToModulePayload(program, module, section)) continue;
        const start = sectionStart(section) orelse continue;
        const end = sectionEnd(section, final_end) orelse continue;
        if (end < start) continue;
        if (selected) |*range| {
            range.start = @min(range.start, start);
            range.end = @max(range.end, end);
        } else {
            selected = .{ .start = start, .end = end };
        }
    }
    return selected;
}

fn sectionContributesToModulePayload(program: ast.Program, module: ast.Zag64Module, section: Section) bool {
    if (std.mem.eql(u8, section.kind, "rodata")) return true;
    if (!std.mem.eql(u8, section.kind, "code")) return false;
    if (!std.mem.startsWith(u8, section.owner, "function:")) return false;
    const owner_function = section.owner["function:".len..];
    for (module.exports) |export_decl| {
        const function = program.findFunction(export_decl.function_name) orelse continue;
        if (std.mem.eql(u8, owner_function, function.name)) return true;
    }
    return false;
}

fn appendString(allocator: std.mem.Allocator, out: *std.ArrayList(u8), text: []const u8) !void {
    try appendLe16(allocator, out, @intCast(text.len));
    try out.appendSlice(allocator, text);
}

fn appendNullableU16(allocator: std.mem.Allocator, out: *std.ArrayList(u8), value: ?u16) !void {
    try appendLe16(allocator, out, value orelse 0xffff);
}

fn appendLe16(allocator: std.mem.Allocator, out: *std.ArrayList(u8), value: u16) !void {
    try out.append(allocator, @intCast(value & 0x00ff));
    try out.append(allocator, @intCast(value >> 8));
}

fn appendLe32(allocator: std.mem.Allocator, out: *std.ArrayList(u8), value: u32) !void {
    try out.append(allocator, @intCast(value & 0x000000ff));
    try out.append(allocator, @intCast((value >> 8) & 0x000000ff));
    try out.append(allocator, @intCast((value >> 16) & 0x000000ff));
    try out.append(allocator, @intCast((value >> 24) & 0x000000ff));
}

fn patchLe16(bytes: []u8, offset: usize, value: u16) void {
    bytes[offset] = @intCast(value & 0x00ff);
    bytes[offset + 1] = @intCast(value >> 8);
}

fn patchLe32(bytes: []u8, offset: usize, value: u32) void {
    bytes[offset] = @intCast(value & 0x000000ff);
    bytes[offset + 1] = @intCast((value >> 8) & 0x000000ff);
    bytes[offset + 2] = @intCast((value >> 16) & 0x000000ff);
    bytes[offset + 3] = @intCast((value >> 24) & 0x000000ff);
}

fn moduleBinaryChecksum(bytes: []const u8) u16 {
    var sum: u32 = 0;
    for (bytes, 0..) |byte, index| {
        if (index == module_binary_checksum_offset or index == module_binary_checksum_offset + 1) continue;
        sum = (sum + byte) & 0xffff;
    }
    return @intCast(sum);
}

fn readLe16(bytes: []const u8, offset: usize) u16 {
    return @as(u16, bytes[offset]) | (@as(u16, bytes[offset + 1]) << 8);
}

fn readLe32(bytes: []const u8, offset: usize) u32 {
    return @as(u32, bytes[offset]) |
        (@as(u32, bytes[offset + 1]) << 8) |
        (@as(u32, bytes[offset + 2]) << 16) |
        (@as(u32, bytes[offset + 3]) << 24);
}

fn framePolicyByte(policy: ast.FramePolicy) u8 {
    return switch (policy) {
        .static => 0,
        .stack => 1,
        .auto => 2,
    };
}

fn typeByte(program: ast.Program, ty: ast.Type) !u8 {
    return switch (ty) {
        .void => 0,
        .bool => 1,
        .u8 => 2,
        .i8 => 3,
        .u16 => 4,
        .i16 => 5,
        .usize => 6,
        .pointer => 7,
        .custom => |name| if (program.findEnum(name) != null) 8 else error.UnsupportedZag64ModuleExport,
        else => error.UnsupportedZag64ModuleExport,
    };
}

fn parseSections(allocator: std.mem.Allocator, asm_text: []const u8, label_map: *const LabelMap) !std.ArrayList(Section) {
    var sections: std.ArrayList(Section) = .empty;
    var pending_end: std.ArrayList(usize) = .empty;
    defer pending_end.deinit(allocator);
    errdefer {
        for (sections.items) |*section| section.deinit(allocator);
        sections.deinit(allocator);
    }

    var active: ?usize = null;
    var lines = std.mem.splitScalar(u8, asm_text, '\n');
    while (lines.next()) |raw_line| {
        const line = std.mem.trim(u8, raw_line, "\r");
        if (try parseBegin(line)) |marker| {
            var section = Section{
                .owner = try allocator.dupe(u8, marker.owner),
                .kind = try allocator.dupe(u8, marker.kind),
                .lifetime = try allocator.dupe(u8, marker.lifetime orelse "static"),
                .address_space = try allocator.dupe(u8, marker.address_space orelse "near"),
                .end_address = null,
                .labels = .empty,
            };
            errdefer section.deinit(allocator);
            try sections.append(allocator, section);
            active = sections.items.len - 1;
            continue;
        }
        if (parseEnd(line) != null) {
            if (active) |section_index| {
                if (sectionStart(sections.items[section_index]) != null) {
                    try pending_end.append(allocator, section_index);
                }
            }
            active = null;
            continue;
        }
        if (parseAsmLabel(line)) |name| {
            if (label_map.map.get(name)) |addr| {
                for (pending_end.items) |section_index| {
                    if (sections.items[section_index].end_address == null) {
                        sections.items[section_index].end_address = addr;
                    }
                }
                pending_end.clearRetainingCapacity();
                if (active) |section_index| {
                    try sections.items[section_index].labels.append(allocator, .{
                        .name = try allocator.dupe(u8, name),
                        .address = addr,
                    });
                }
            }
        }
    }

    for (sections.items) |*section| {
        std.mem.sort(Label, section.labels.items, {}, compareLabels);
    }
    return sections;
}

fn compareLabels(_: void, a: Label, b: Label) bool {
    if (a.address != b.address) return a.address < b.address;
    return std.mem.lessThan(u8, a.name, b.name);
}

fn parseBegin(line: []const u8) !?SectionMarker {
    const prefix = "; zag64_section_begin ";
    if (!std.mem.startsWith(u8, line, prefix)) return null;
    return try parseMarkerFields(line[prefix.len..], true);
}

fn parseEnd(line: []const u8) ?SectionMarker {
    const prefix = "; zag64_section_end ";
    if (!std.mem.startsWith(u8, line, prefix)) return null;
    return parseMarkerFields(line[prefix.len..], false) catch null;
}

fn parseMarkerFields(text: []const u8, require_lifetime: bool) !SectionMarker {
    var marker = SectionMarker{ .owner = "", .kind = "" };
    var parts = std.mem.tokenizeScalar(u8, text, ' ');
    while (parts.next()) |part| {
        const eq = std.mem.indexOfScalar(u8, part, '=') orelse continue;
        const key = part[0..eq];
        const value = part[eq + 1 ..];
        if (std.mem.eql(u8, key, "owner")) {
            marker.owner = value;
        } else if (std.mem.eql(u8, key, "kind")) {
            marker.kind = value;
        } else if (std.mem.eql(u8, key, "lifetime")) {
            marker.lifetime = value;
        } else if (std.mem.eql(u8, key, "address")) {
            marker.address_space = value;
        }
    }
    if (marker.owner.len == 0 or marker.kind.len == 0) return error.InvalidSectionMarker;
    if (require_lifetime and (marker.lifetime == null or marker.address_space == null)) return error.InvalidSectionMarker;
    return marker;
}

fn parseAsmLabel(line: []const u8) ?[]const u8 {
    if (line.len == 0 or std.ascii.isWhitespace(line[0])) return null;
    const colon = std.mem.indexOfScalar(u8, line, ':') orelse return null;
    if (colon == 0) return null;
    const name = line[0..colon];
    for (name) |ch| {
        if (!(std.ascii.isAlphanumeric(ch) or ch == '_' or ch == '.')) return null;
    }
    return if (std.mem.startsWith(u8, name, ".")) name[1..] else name;
}

fn sectionStart(section: Section) ?u16 {
    if (section.labels.items.len == 0) return null;
    return section.labels.items[0].address;
}

fn sectionEnd(section: Section, final_end: u16) ?u16 {
    if (sectionStart(section) == null) return null;
    return section.end_address orelse final_end;
}

fn prgEnd(load_address: u16, prg_bytes: usize) u16 {
    const payload_bytes = if (prg_bytes >= 2) prg_bytes - 2 else 0;
    const end = @as(u32, load_address) + @as(u32, @intCast(payload_bytes));
    return @as(u16, @intCast(@min(end, 0xffff)));
}

fn writeJsonNullableU16(writer: anytype, value: ?u16) !void {
    if (value) |addr| {
        try writer.print("{d}", .{addr});
    } else {
        try writer.writeAll("null");
    }
}

fn writeJsonString(writer: anytype, text: []const u8) !void {
    try writer.writeByte('"');
    for (text) |ch| {
        switch (ch) {
            '"' => try writer.writeAll("\\\""),
            '\\' => try writer.writeAll("\\\\"),
            '\n' => try writer.writeAll("\\n"),
            '\r' => try writer.writeAll("\\r"),
            '\t' => try writer.writeAll("\\t"),
            else => if (ch < 0x20)
                try writer.print("\\u{x:0>4}", .{ch})
            else
                try writer.writeByte(ch),
        }
    }
    try writer.writeByte('"');
}

fn writeJsonType(writer: anytype, program: ast.Program, ty: ast.Type) !void {
    switch (ty) {
        .void => try writeJsonString(writer, "void"),
        .bool => try writeJsonString(writer, "bool"),
        .u8 => try writeJsonString(writer, "u8"),
        .i8 => try writeJsonString(writer, "i8"),
        .u16 => try writeJsonString(writer, "u16"),
        .i16 => try writeJsonString(writer, "i16"),
        .usize => try writeJsonString(writer, "usize"),
        .pointer => |ptr| {
            try writer.writeByte('"');
            if (ptr.is_many) try writer.writeAll("[*]") else try writer.writeByte('*');
            if (ptr.is_volatile) try writer.writeAll("volatile ");
            switch (ptr.child) {
                .scalar => |scalar| try writer.writeAll(@tagName(scalar)),
                .custom => |name| try writer.writeAll(name),
            }
            try writer.writeByte('"');
        },
        .custom => |name| {
            _ = program;
            try writeJsonString(writer, name);
        },
        .far_bytes => try writeJsonString(writer, "FarBytes"),
        .far_view => try writeJsonString(writer, "FarView"),
        .near_view => try writeJsonString(writer, "NearView"),
        .array => try writeJsonString(writer, "array"),
        .optional => try writeJsonString(writer, "optional"),
    }
}

test "emits section map json from assembly and labels" {
    const asm_text =
        \\; generated
        \\; zag64_section_begin owner=function:main kind=code lifetime=static address=near
        \\main:
        \\    jsr helper
        \\if_0_done:
        \\    rts
        \\; zag64_section_end owner=function:main kind=code
        \\; zag64_section_begin owner=function:main kind=static_frame lifetime=static address=near
        \\main_value:
        \\    .byte 0
        \\; zag64_section_end owner=function:main kind=static_frame
        \\helper:
        \\    rts
        \\; zag64_section_begin owner=function:empty kind=static_frame lifetime=static address=near
        \\; zag64_section_end owner=function:empty kind=static_frame
        \\
    ;
    const labels_text =
        \\al 080d .main
        \\al 0810 .if_0_done
        \\al 0813 .main_value
        \\al 0814 .helper
        \\
    ;

    const json = try emitJson(std.testing.allocator, asm_text, labels_text, "build/foo.prg", 0x0801, 32);
    defer std.testing.allocator.free(json);

    try std.testing.expect(std.mem.indexOf(u8, json, "\"format\": \"zag64-map\"") != null);
    try std.testing.expect(std.mem.indexOf(u8, json, "\"owner\": \"function:main\"") != null);
    try std.testing.expect(std.mem.indexOf(u8, json, "\"kind\": \"code\"") != null);
    try std.testing.expect(std.mem.indexOf(u8, json, "\"start\": 2061") != null);
    try std.testing.expect(std.mem.indexOf(u8, json, "\"end\": 2067") != null);
    try std.testing.expect(std.mem.indexOf(u8, json, "\"labels\": [\"main\", \"if_0_done\"]") != null);
    try std.testing.expect(std.mem.indexOf(u8, json, "\"labels\": [\"main_value\"]") != null);
    try std.testing.expect(std.mem.indexOf(u8, json, "\"size\": 1") != null);
    try std.testing.expect(std.mem.indexOf(u8, json, "\"start\": null") != null);
}

test "emits module metadata json from assembly sections and export declarations" {
    const parser = @import("../../parser.zig");
    var parsed = try parser.parseSource(std.testing.allocator,
        \\pub const zag64_options = .{
        \\    .stack = .{ .base = 0xc800, .size = 0x0400 },
        \\    .abi = .{ .functions = .{ .tick = .{ .frame = .stack } } },
        \\};
        \\pub const zag64_module = .{
        \\    .id = "enemy_ai",
        \\    .abi = 1,
        \\    .exports = .{ .tick = tick },
        \\    .deps = .{ "math" },
        \\};
        \\fn tick(value: u8) u8 { return value + 1; }
        \\export fn main() void {}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text =
        \\; generated
        \\; zag64_section_begin owner=function:tick kind=code lifetime=static address=near
        \\tick:
        \\    rts
        \\; zag64_section_end owner=function:tick kind=code
        \\; zag64_section_begin owner=function:main kind=code lifetime=static address=near
        \\main:
        \\    rts
        \\; zag64_section_end owner=function:main kind=code
        \\
    ;
    const labels_text =
        \\al 080d .tick
        \\al 0810 .main
        \\
    ;
    const json = try emitModuleMetadataJson(std.testing.allocator, parsed.program, asm_text, labels_text, "out.prg", 0x0801, 32);
    defer std.testing.allocator.free(json);

    try std.testing.expect(std.mem.indexOf(u8, json, "\"format\": \"zag64-module-metadata\"") != null);
    try std.testing.expect(std.mem.indexOf(u8, json, "\"module_id\": \"enemy_ai\"") != null);
    try std.testing.expect(std.mem.indexOf(u8, json, "\"name\": \"tick\"") != null);
    try std.testing.expect(std.mem.indexOf(u8, json, "\"label\": \"tick\"") != null);
    try std.testing.expect(std.mem.indexOf(u8, json, "\"frame\": \"stack\"") != null);
    try std.testing.expect(std.mem.indexOf(u8, json, "\"params\": [{ \"name\": \"value\", \"type\": \"u8\" }]") != null);
    try std.testing.expect(std.mem.indexOf(u8, json, "\"return\": \"u8\"") != null);
    try std.testing.expect(std.mem.indexOf(u8, json, "\"id\": \"math\"") != null);
    try std.testing.expect(std.mem.indexOf(u8, json, "\"owner\": \"function:tick\"") != null);
    try std.testing.expect(std.mem.indexOf(u8, json, "\"relocations\": []") != null);
}

test "emits binary z64mod sidecar with jump-table-first payload" {
    const parser = @import("../../parser.zig");
    var parsed = try parser.parseSource(std.testing.allocator,
        \\pub const zag64_options = .{
        \\    .stack = .{ .base = 0xc800, .size = 0x0400 },
        \\    .abi = .{ .functions = .{ .tick = .{ .frame = .stack } } },
        \\};
        \\pub const zag64_module = .{
        \\    .id = "enemy_ai",
        \\    .abi = 1,
        \\    .exports = .{ .tick = tick },
        \\    .deps = .{ "math" },
        \\};
        \\fn tick(value: u8) u8 { return value + 1; }
        \\export fn main() void {}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text =
        \\; generated
        \\; zag64_section_begin owner=function:tick kind=code lifetime=static address=near
        \\tick:
        \\    rts
        \\; zag64_section_end owner=function:tick kind=code
        \\; zag64_section_begin owner=module:main kind=rodata lifetime=static address=near
        \\zag64_str_title:
        \\    .byte 1
        \\; zag64_section_end owner=module:main kind=rodata
        \\main:
        \\    rts
        \\
    ;
    const labels_text =
        \\al 080d .tick
        \\al 080e .zag64_str_title
        \\al 080f .main
        \\
    ;
    var prg_bytes = [_]u8{0} ** 32;
    prg_bytes[0] = 0x01;
    prg_bytes[1] = 0x08;
    prg_bytes[12] = 0x60;
    prg_bytes[13] = 0x42;
    prg_bytes[14] = 0xea;
    const binary = try emitModuleBinary(std.testing.allocator, parsed.program, asm_text, labels_text, 0x0801, &prg_bytes);
    defer std.testing.allocator.free(binary);

    try std.testing.expectEqualStrings("Z64M", binary[0..4]);
    try std.testing.expectEqual(module_binary_version, binary[4]);
    try std.testing.expectEqual(@as(u8, 1), binary[5]);
    try std.testing.expectEqual(@as(u16, module_binary_header_size), readLe16(binary, 8));
    try std.testing.expectEqual(@as(u32, @intCast(binary.len)), readLe32(binary, module_binary_total_size_offset));
    try std.testing.expectEqual(moduleBinaryChecksum(binary), readLe16(binary, module_binary_checksum_offset));
    try std.testing.expectEqual(@as(u16, 1), readLe16(binary, 16));
    try std.testing.expectEqual(@as(u16, 1), readLe16(binary, 18));
    try std.testing.expectEqual(@as(u16, 2), readLe16(binary, 20));
    try std.testing.expectEqual(@as(u16, 0), readLe16(binary, 22));
    try std.testing.expectEqual(@as(u16, 1), readLe16(binary, 24));
    try std.testing.expectEqualStrings("enemy_ai", binary[40..48]);

    const payload_offset: usize = @intCast(readLe32(binary, module_binary_payload_offset_offset));
    try std.testing.expectEqual(readLe32(binary, module_binary_jump_table_offset_offset), readLe32(binary, module_binary_payload_offset_offset));
    try std.testing.expect(readLe32(binary, module_binary_payload_len_offset) > 3);
    try std.testing.expectEqual(@as(u8, 0x4c), binary[payload_offset]);
    try std.testing.expectEqual(@as(u16, 0x080d), readLe16(binary, payload_offset + 1));
}

test "escapes json strings" {
    var out: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer out.deinit();
    try writeJsonString(&out.writer, "a\"b\\c");
    try std.testing.expectEqualStrings("\"a\\\"b\\\\c\"", out.written());
}
