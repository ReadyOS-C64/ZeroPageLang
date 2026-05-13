const std = @import("std");

pub fn mnemonicWritesMemory(mnemonic: []const u8, operand: []const u8) bool {
    if (mnemonicIn(mnemonic, &.{ "sta", "stx", "sty", "inc", "dec" })) return true;
    if (mnemonicIn(mnemonic, &.{ "asl", "lsr", "rol", "ror" })) {
        const trimmed = std.mem.trim(u8, operand, " \t\r");
        return trimmed.len != 0 and !std.ascii.eqlIgnoreCase(trimmed, "a");
    }
    return false;
}

fn mnemonicIn(mnemonic: []const u8, list: []const []const u8) bool {
    for (list) |candidate| {
        if (std.ascii.eqlIgnoreCase(mnemonic, candidate)) return true;
    }
    return false;
}
