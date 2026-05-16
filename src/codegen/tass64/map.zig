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

test "escapes json strings" {
    var out: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer out.deinit();
    try writeJsonString(&out.writer, "a\"b\\c");
    try std.testing.expectEqualStrings("\"a\\\"b\\\\c\"", out.written());
}
