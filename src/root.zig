pub const cli = @import("cli.zig");
pub const diag = @import("diag.zig");
pub const source = @import("source.zig");
pub const lexer = @import("lexer.zig");
pub const ast = @import("ast.zig");
pub const parser = @import("parser.zig");
pub const petscii = @import("petscii.zig");
pub const inline_asm = @import("inline_asm.zig");
pub const tooling = @import("tooling.zig");
pub const prg = @import("prg.zig");
pub const tass64 = @import("codegen/tass64.zig");
pub const memory = @import("cpu6502/memory.zig");
pub const vice_plan = @import("vice/plan.zig");

test {
    _ = cli;
    _ = diag;
    _ = source;
    _ = lexer;
    _ = ast;
    _ = parser;
    _ = petscii;
    _ = inline_asm;
    _ = tooling;
    _ = prg;
    _ = tass64;
    _ = memory;
    _ = vice_plan;
}
