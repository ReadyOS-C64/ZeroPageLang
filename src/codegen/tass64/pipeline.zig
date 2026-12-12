const std = @import("std");
const ast = @import("../../ast.zig");
const emitter = @import("emitter.zig");
const module_sidecars = @import("module_sidecars.zig");
const static_facts = @import("static_local_facts.zig");
const optimizer = @import("optimizer.zig");
const reachability = @import("reachability.zig");
const zero_page_allocation = @import("zero_page_allocation.zig");
const call_argument_rewrite = @import("call_argument_rewrite.zig");
const boolean_materialization = @import("boolean_materialization.zig");
const cfg_dead_values = @import("cfg_dead_values.zig");
const dead_call_storage = @import("dead_call_storage.zig");
const dead_call_writes = @import("dead_call_writes.zig");
const x_value_forwarding = @import("x_value_forwarding.zig");
const branch_a_forwarding = @import("branch_a_forwarding.zig");
const word_zero_compare = @import("word_zero_compare_rewrite.zig");
const pointer_add = @import("pointer_add_forwarding.zig");
const zero_values = @import("zero_test_values.zig");
const short_branches = @import("short_branches.zig");
const frame_layout = @import("frame_layout.zig");
const placement_domains = @import("placement_domains.zig");
const unreachable_code = @import("unreachable_code.zig");
const literal_increment = @import("literal_increment.zig");
const static_copy_span = @import("static_copy_span.zig");
const stream_copy = @import("stream_copy.zig");
const wide_index = @import("wide_index.zig");
const page_range = @import("page_range.zig");
const literal_pointer_io = @import("literal_pointer_io.zig");
const affine_reduction = @import("affine_reduction.zig");
const leaf_coalescing = @import("leaf_coalescing.zig");
const masked_multiply = @import("masked_multiply.zig");
const local_folds = @import("local_folds.zig");
const counted_copy = @import("counted_copy.zig");
const compare_zero = @import("compare_zero.zig");
const counted_latch = @import("counted_latch.zig");
const boolean_call_not = @import("boolean_call_not.zig");
const boolean_not_branch = @import("boolean_not_branch.zig");
const word_high_load = @import("word_high_load.zig");
const word_rotate = @import("word_rotate.zig");
const single_call_leaf = @import("single_call_leaf.zig");
const word_y_bridge = @import("word_y_bridge.zig");
const byte_bound_induction = @import("byte_bound_induction.zig");
const register_values = @import("register_values.zig");
const stack_guard_elision = @import("stack_guard_elision.zig");
const stack_fixed_access = @import("stack_fixed_access.zig");
const stack_pointer_constants = @import("stack_pointer_constants.zig");
const word_add_packets = @import("word_add_packets.zig");
const private_local_stores = @import("private_local_stores.zig");
const private_entry_loads = @import("private_entry_loads.zig");
const stack_available_loads = @import("stack_available_loads.zig");
const arena_local_stores = @import("arena_local_stores.zig");
const saved_frame_links = @import("saved_frame_links.zig");
const word_shift_high_zero = @import("word_shift_high_zero.zig");
const scratch_reloads = @import("scratch_reloads.zig");
const short_saves = @import("short_saves.zig");
const word_store = @import("word_store.zig");
const fixed_word_load = @import("fixed_word_load.zig");
const fixed_word_store = @import("fixed_word_store.zig");
const shifted_product_reuse = @import("shifted_product_reuse.zig");
const multiply_helper = @import("multiply_helper.zig");
const tail_call = @import("tail_call.zig");
const array_fill = @import("array_fill.zig");
const index_loads = @import("index_loads.zig");

pub const EmitOptions = module_sidecars.EmitOptions;

pub fn emitProgram(allocator: std.mem.Allocator, program: ast.Program) ![]u8 {
    return emitProgramWithOptions(allocator, program, .{});
}

pub const Emission = emitter.Emission;

/// Finalized assembly plus original pre-relocation source inventory from the
/// retained emission. Both are owned independently of Program and EmitOptions.
/// Facts describe storage events, not allocation or post-optimizer eligibility.
pub fn emitProgramWithFacts(allocator: std.mem.Allocator, program: ast.Program, options: EmitOptions) !Emission {
    var inventory: static_facts.Inventory = .{};
    errdefer inventory.deinit(allocator);
    const assembly = try emitProgramInternal(allocator, program, options, &inventory, .final);
    return .{ .assembly = assembly, .inventory = inventory };
}

pub fn emitProgramWithOptions(allocator: std.mem.Allocator, program: ast.Program, options: EmitOptions) ![]u8 {
    return emitProgramInternal(allocator, program, options, null, .final);
}

// Internal proof/measurement stage: same selected retained emission, real options,
// and allocator. No copied optimizer pipeline or source/CLI configuration.
pub fn emitBeforeUnreachableWithOptions(allocator: std.mem.Allocator, program: ast.Program, options: EmitOptions) ![]u8 {
    return emitProgramInternal(allocator, program, options, null, .before_unreachable);
}

// Internal checkpoint for tests that assert earlier calling-convention and
// machine rewrite behavior while the actual call is still present.
pub fn emitBeforeSingleCallLeaf(allocator: std.mem.Allocator, program: ast.Program) ![]u8 {
    return emitProgramInternal(allocator, program, .{}, null, .before_single_call_leaf);
}

// The final-only bypass is an internal test view of earlier value passes.
// Ordinary CLI emission always uses .final and includes structural recurrence.
const Stop = enum { before_unreachable, before_single_call_leaf, without_closed_recurrence, without_closed_affine, before_stack_affine, before_regional_pointer, before_selector_word_add, before_loop_stack, before_regional_control, without_regional_boolean, before_regional_ram, before_transient_stack, before_stack_prefix, before_loop_formals, before_loop_bytes, before_membership, before_capture_high, before_private_high, before_static_prefix, before_dead_scratch, before_return_tails, before_regional_inline, before_native_spills, before_loop_mask, before_store_scheduling, before_scratch_sinking, before_literal_formals, before_word_recurrence, before_word_funnel, before_literal_guard, before_static_bridge, before_stack_packets, before_recurrence_inline, before_call_inputs, before_repeated_stack_setup, before_loop_calls, before_loop_carry, before_expression_stack, before_private_writes, before_private_y, before_constant_placement, before_argument_copy, before_entry_add, final };

pub fn emitBeforeLoopCarryForTest(allocator: std.mem.Allocator, program: ast.Program) ![]u8 {
    return emitProgramInternal(allocator, program, .{}, null, .before_loop_carry);
}

pub fn emitBeforeExpressionStackForTest(allocator: std.mem.Allocator, program: ast.Program) ![]u8 {
    return emitProgramInternal(allocator, program, .{}, null, .before_expression_stack);
}

pub fn emitBeforePrivateWritesForTest(allocator: std.mem.Allocator, program: ast.Program) ![]u8 {
    return emitProgramInternal(allocator, program, .{}, null, .before_private_writes);
}
pub fn emitBeforePrivateYForTest(allocator: std.mem.Allocator, program: ast.Program) ![]u8 {
    return emitProgramInternal(allocator, program, .{}, null, .before_private_y);
}

pub fn emitBeforeArgumentCopyForTest(allocator: std.mem.Allocator, program: ast.Program) ![]u8 {
    return emitProgramInternal(allocator, program, .{}, null, .before_argument_copy);
}

pub fn emitBeforeEntryAddForTest(allocator: std.mem.Allocator, program: ast.Program) ![]u8 {
    return emitProgramInternal(allocator, program, .{}, null, .before_entry_add);
}

pub fn emitBeforeConstantPlacementForTest(allocator: std.mem.Allocator, program: ast.Program) ![]u8 {
    return emitProgramInternal(allocator, program, .{}, null, .before_constant_placement);
}

pub fn emitBeforeLoopCallsForTest(allocator: std.mem.Allocator, program: ast.Program) ![]u8 {
    return emitProgramInternal(allocator, program, .{}, null, .before_loop_calls);
}

pub fn emitBeforeRepeatedStackSetupForTest(allocator: std.mem.Allocator, program: ast.Program) ![]u8 {
    return emitProgramInternal(allocator, program, .{}, null, .before_repeated_stack_setup);
}

pub fn emitBeforeCallInputsForTest(allocator: std.mem.Allocator, program: ast.Program) ![]u8 {
    return emitProgramInternal(allocator, program, .{}, null, .before_call_inputs);
}

pub fn emitBeforeRecurrenceInlineForTest(allocator: std.mem.Allocator, program: ast.Program) ![]u8 {
    return emitProgramInternal(allocator, program, .{}, null, .before_recurrence_inline);
}

pub fn emitBeforeStackRegisterPacketsForTest(allocator: std.mem.Allocator, program: ast.Program) ![]u8 {
    return emitProgramInternal(allocator, program, .{}, null, .before_stack_packets);
}

pub fn emitBeforeStaticBridgeLinksForTest(allocator: std.mem.Allocator, program: ast.Program) ![]u8 {
    return emitProgramInternal(allocator, program, .{}, null, .before_static_bridge);
}

pub fn emitBeforeScratchSinkingForTest(allocator: std.mem.Allocator, program: ast.Program) ![]u8 {
    return emitProgramInternal(allocator, program, .{}, null, .before_scratch_sinking);
}

pub fn emitBeforeStoreSchedulingForTest(allocator: std.mem.Allocator, program: ast.Program) ![]u8 {
    return emitProgramInternal(allocator, program, .{}, null, .before_store_scheduling);
}

pub fn emitBeforeLiteralFormalReadsForTest(allocator: std.mem.Allocator, program: ast.Program) ![]u8 {
    return emitProgramInternal(allocator, program, .{}, null, .before_literal_formals);
}

pub fn emitBeforeLiteralStackGuardsForTest(allocator: std.mem.Allocator, program: ast.Program) ![]u8 {
    return emitProgramInternal(allocator, program, .{}, null, .before_literal_guard);
}

pub fn emitBeforeWordFunnelForTest(allocator: std.mem.Allocator, program: ast.Program) ![]u8 {
    return emitProgramInternal(allocator, program, .{}, null, .before_word_funnel);
}

pub fn emitBeforeWordRecurrenceForTest(allocator: std.mem.Allocator, program: ast.Program) ![]u8 {
    return emitProgramInternal(allocator, program, .{}, null, .before_word_recurrence);
}

pub fn emitBeforeLoopMaskForTest(allocator: std.mem.Allocator, program: ast.Program) ![]u8 {
    return emitProgramInternal(allocator, program, .{}, null, .before_loop_mask);
}

pub fn emitBeforeNativeSpillsForTest(allocator: std.mem.Allocator, program: ast.Program) ![]u8 {
    return emitProgramInternal(allocator, program, .{}, null, .before_native_spills);
}

pub fn emitBeforeRegionalInlineForTest(allocator: std.mem.Allocator, program: ast.Program) ![]u8 {
    return emitProgramInternal(allocator, program, .{}, null, .before_regional_inline);
}

pub fn emitBeforeReturnTailsForTest(allocator: std.mem.Allocator, program: ast.Program) ![]u8 {
    return emitProgramInternal(allocator, program, .{}, null, .before_return_tails);
}

pub fn emitBeforeDeadScratchForTest(allocator: std.mem.Allocator, program: ast.Program) ![]u8 {
    return emitProgramInternal(allocator, program, .{}, null, .before_dead_scratch);
}

pub fn emitBeforeStaticPrefixForTest(allocator: std.mem.Allocator, program: ast.Program) ![]u8 {
    return emitProgramInternal(allocator, program, .{}, null, .before_static_prefix);
}

pub fn emitBeforePrivateHighForTest(allocator: std.mem.Allocator, program: ast.Program) ![]u8 {
    return emitProgramInternal(allocator, program, .{}, null, .before_private_high);
}

pub fn emitBeforeCaptureHighForTest(allocator: std.mem.Allocator, program: ast.Program) ![]u8 {
    return emitProgramInternal(allocator, program, .{}, null, .before_capture_high);
}

pub fn emitBeforeMembershipForTest(allocator: std.mem.Allocator, program: ast.Program) ![]u8 {
    return emitProgramInternal(allocator, program, .{}, null, .before_membership);
}

pub fn emitBeforeLoopBytesForTest(allocator: std.mem.Allocator, program: ast.Program) ![]u8 {
    return emitProgramInternal(allocator, program, .{}, null, .before_loop_bytes);
}

pub fn emitBeforeLoopFormalsForTest(allocator: std.mem.Allocator, program: ast.Program) ![]u8 {
    return emitProgramInternal(allocator, program, .{}, null, .before_loop_formals);
}

pub fn emitWithoutRegionalBooleanForTest(allocator: std.mem.Allocator, program: ast.Program) ![]u8 {
    return emitProgramInternal(allocator, program, .{}, null, .without_regional_boolean);
}

pub fn emitBeforeStackPrefixForTest(allocator: std.mem.Allocator, program: ast.Program) ![]u8 {
    return emitProgramInternal(allocator, program, .{}, null, .before_stack_prefix);
}

pub fn emitBeforeTransientStackForTest(allocator: std.mem.Allocator, program: ast.Program) ![]u8 {
    return emitProgramInternal(allocator, program, .{}, null, .before_transient_stack);
}

pub fn emitBeforeRegionalRamForTest(allocator: std.mem.Allocator, program: ast.Program) ![]u8 {
    return emitProgramInternal(allocator, program, .{}, null, .before_regional_ram);
}

pub fn emitBeforeRegionalControlForTest(allocator: std.mem.Allocator, program: ast.Program) ![]u8 {
    std.debug.assert(@import("builtin").is_test);
    return emitProgramInternal(allocator, program, .{}, null, .before_regional_control);
}

pub fn emitBeforeLoopStackForTest(allocator: std.mem.Allocator, program: ast.Program) ![]u8 {
    std.debug.assert(@import("builtin").is_test);
    return emitProgramInternal(allocator, program, .{}, null, .before_loop_stack);
}

pub fn emitBeforeRegionalPointerForTest(allocator: std.mem.Allocator, program: ast.Program) ![]u8 {
    std.debug.assert(@import("builtin").is_test);
    return emitProgramInternal(allocator, program, .{}, null, .before_regional_pointer);
}

pub fn emitBeforeSelectorWordAddForTest(allocator: std.mem.Allocator, program: ast.Program) ![]u8 {
    std.debug.assert(@import("builtin").is_test);
    return emitProgramInternal(allocator, program, .{}, null, .before_selector_word_add);
}

pub fn emitBeforeStackAffineForTest(allocator: std.mem.Allocator, program: ast.Program) ![]u8 {
    return emitProgramInternal(allocator, program, .{}, null, .before_stack_affine);
}

pub fn emitRunningAffineForTest(allocator: std.mem.Allocator, program: ast.Program) ![]u8 {
    std.debug.assert(@import("builtin").is_test);
    return emitProgramInternal(allocator, program, .{}, null, .without_closed_affine);
}

fn emitProgramInternal(allocator: std.mem.Allocator, program: ast.Program, options: EmitOptions, inventory: ?*static_facts.Inventory, stop: Stop) ![]u8 {
    // Validate every declaration before removing any. Until semantic checking is
    // separate from code generation, a full dry emission preserves diagnostics
    // for invalid-but-unused code. This costs host work, not C64 bytes or cycles.
    var assembly = try emitUnoptimizedWithInventory(allocator, program, options, inventory);
    var assembly_owned = true;
    errdefer if (assembly_owned) allocator.free(assembly);
    var reachable = try reachability.collectProgram(allocator, program);
    defer reachable.deinit();
    if (reachable.count() != program.functions.len) {
        var retained: std.ArrayList(ast.Function) = .empty;
        defer retained.deinit(allocator);
        for (program.functions) |function| {
            if (reachable.contains(function.name)) try retained.append(allocator, function);
        }
        var reduced = program;
        reduced.functions = retained.items;
        // Full emission above remains authoritative semantic validation, but
        // its dead-function storage events must never authorize retained cells.
        // Discard that owning inventory before constructing the selected one.
        if (inventory) |facts| facts.deinit(allocator);
        const selected = try emitUnoptimizedWithInventory(allocator, reduced, options, inventory);
        defer allocator.free(selected);
        var report: std.Io.Writer.Allocating = .init(allocator);
        errdefer report.deinit();
        try report.writer.writeAll(selected);
        for (program.functions) |function| {
            try report.writer.print("; zeropage_liveness function={s} status={s} reason={s}\n", .{
                function.name,
                if (reachable.contains(function.name)) "retained" else "removed",
                reachability.rootReason(program, function) orelse
                    (if (reachable.contains(function.name)) "call_or_assembly_reference" else "unreachable"),
            });
        }
        const optimized = try report.toOwnedSlice();
        allocator.free(assembly);
        assembly = optimized;
    }
    const arguments_rewritten = try call_argument_rewrite.rewrite(allocator, program, assembly);
    allocator.free(assembly);
    assembly = arguments_rewritten;
    var optimized = try optimizer.finalizeAssemblyWithOptions(allocator, assembly, .{
        // DLL absolute operands and relocation anchors remain on their existing
        // path until their removal is modeled together.
        .reuse_pointer_bases = program.zeropage_module == null,
        .cleanup_values = program.zeropage_module == null,
        .hoist_loop_pointers = program.zeropage_module == null,
        .reduce_loop_ranges = program.zeropage_module == null,
    });
    assembly_owned = false; // finalizeAssembly consumed the old buffer.
    // Reuse normalized values and simplify their consumers after existing
    // optimizers. Relocated module and placement anchors keep their old path.
    if (program.zeropage_module == null and program.zeropage_options.memory.placements.len == 0) {
        const addresses = pointer_add.rewriteWithDirectBases(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        allocator.free(optimized);
        optimized = addresses.assembly;
        const forwarded = x_value_forwarding.rewrite(allocator, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        allocator.free(optimized);
        optimized = forwarded.assembly;
        const edge_reused = branch_a_forwarding.rewrite(allocator, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        allocator.free(optimized);
        optimized = edge_reused.assembly;
        const folded = boolean_materialization.rewrite(allocator, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        allocator.free(optimized);
        optimized = folded.assembly;
        if (program.zeropage_options.modules == null) {
            const materialized = zero_values.rewrite(allocator, optimized) catch |err| {
                allocator.free(optimized);
                return err;
            };
            allocator.free(optimized);
            optimized = materialized.assembly;
        }
        const dead = cfg_dead_values.rewrite(allocator, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        allocator.free(optimized);
        optimized = dead.assembly;
        if (program.zeropage_options.modules == null) {
            const ordinary_edges = branch_a_forwarding.rewriteOrdinary(allocator, optimized) catch |err| {
                allocator.free(optimized);
                return err;
            };
            allocator.free(optimized);
            optimized = ordinary_edges.assembly;
            if (ordinary_edges.stats.reloads_replaced != 0) {
                const edge_cleaned = cfg_dead_values.rewrite(allocator, optimized) catch |err| {
                    allocator.free(optimized);
                    return err;
                };
                allocator.free(optimized);
                optimized = edge_cleaned.assembly;
            }
        }
        const reduced_words = word_zero_compare.rewrite(allocator, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        allocator.free(optimized);
        optimized = reduced_words.assembly;
        const unwritten = dead_call_writes.rewrite(allocator, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        allocator.free(optimized);
        optimized = unwritten.assembly;
        const pruned = dead_call_storage.rewrite(allocator, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        allocator.free(optimized);
        optimized = pruned.assembly;
        const incremented = literal_increment.rewrite(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (incremented) |rewritten| {
            allocator.free(optimized);
            optimized = rewritten;
        }
    }
    if (program.zeropage_options.zero_page.declared) {
        const allocated = zero_page_allocation.apply(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        allocator.free(optimized);
        optimized = allocated;
    }
    if (stop == .before_unreachable) return optimized;
    if (program.zeropage_module == null and program.zeropage_options.modules == null and program.zeropage_options.memory.placements.len == 0) {
        const dead_code = unreachable_code.rewriteProgram(allocator, optimized, program) catch |err| {
            allocator.free(optimized);
            return err;
        };
        allocator.free(optimized);
        optimized = dead_code.assembly;
        const shortened = short_branches.rewrite(allocator, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        allocator.free(optimized);
        optimized = shortened.assembly;
        const fixed_copy = static_copy_span.rewrite(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (fixed_copy) |rewritten| {
            allocator.free(optimized);
            optimized = rewritten;
        } else {
            const indexed = wide_index.rewrite(allocator, program, optimized) catch |err| {
                allocator.free(optimized);
                return err;
            };
            if (indexed) |rewritten| {
                allocator.free(optimized);
                optimized = rewritten;
            }
        }
        const selected_pages = page_range.rewrite(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (selected_pages) |rewritten| {
            allocator.free(optimized);
            optimized = rewritten;
            const cloned_pages = wide_index.cloneSelectedPages(allocator, program, optimized) catch |err| {
                allocator.free(optimized);
                return err;
            };
            if (cloned_pages) |cloned| {
                allocator.free(optimized);
                optimized = cloned;
            }
            const shared_pages = page_range.shareStored(allocator, program, optimized) catch |err| {
                allocator.free(optimized);
                return err;
            };
            if (shared_pages) |shared| {
                allocator.free(optimized);
                optimized = shared;
            }
        }
        const literal_io = literal_pointer_io.rewrite(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (literal_io) |rewritten| {
            allocator.free(optimized);
            optimized = rewritten;
        }
        const reduced = (if (@import("builtin").is_test and stop == .without_closed_affine)
            affine_reduction.rewriteRunningTermsForTest(allocator, program, optimized)
        else
            affine_reduction.rewrite(allocator, program, optimized)) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (reduced) |rewritten| {
            allocator.free(optimized);
            optimized = rewritten;
        }
        const coalesced = leaf_coalescing.rewrite(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (coalesced) |rewritten| {
            allocator.free(optimized);
            optimized = rewritten;
        }
        const pruned_stores = literal_pointer_io.rewriteDeadStoreScratch(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (pruned_stores) |rewritten| {
            allocator.free(optimized);
            optimized = rewritten;
        }
        const narrowed = masked_multiply.rewrite(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (narrowed) |rewritten| {
            allocator.free(optimized);
            optimized = rewritten;
        }
        const folded_locals = local_folds.rewrite(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (folded_locals) |rewritten| {
            allocator.free(optimized);
            optimized = rewritten;
        }
        const copied = counted_copy.rewrite(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (copied) |rewritten| {
            allocator.free(optimized);
            optimized = rewritten;
        }
        const compared = compare_zero.rewrite(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (compared) |rewritten| {
            allocator.free(optimized);
            optimized = rewritten;
        }
        const latched = counted_latch.rewrite(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (latched) |rewritten| {
            allocator.free(optimized);
            optimized = rewritten;
        }
        const inverted = boolean_call_not.rewrite(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (inverted) |rewritten| {
            allocator.free(optimized);
            optimized = rewritten;
        }
        const masked_reads = masked_multiply.rewriteDeadHighReads(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (masked_reads) |rewritten| {
            allocator.free(optimized);
            optimized = rewritten;
        }
        const branched_not = boolean_not_branch.rewrite(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (branched_not) |rewritten| {
            allocator.free(optimized);
            optimized = rewritten;
        }
        const high_loads = word_high_load.rewrite(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (high_loads) |rewritten| {
            allocator.free(optimized);
            optimized = rewritten;
        }
        const regional_high_loads = word_high_load.rewriteLeafRegions(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (regional_high_loads) |rewritten| {
            allocator.free(optimized);
            optimized = rewritten;
        }
        const rotated = word_rotate.rewrite(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (rotated) |rewritten| {
            allocator.free(optimized);
            optimized = rewritten;
        }
        if (stop == .before_single_call_leaf) return optimized;
        const inlined = single_call_leaf.rewrite(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (inlined) |rewritten| {
            allocator.free(optimized);
            optimized = rewritten;
        }
        const byte_counters = byte_bound_induction.rewrite(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (byte_counters) |rewritten| {
            allocator.free(optimized);
            optimized = rewritten;
        }
        const y_bridges = word_y_bridge.rewrite(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (y_bridges) |rewritten| {
            allocator.free(optimized);
            optimized = rewritten;
        }
        const saves = short_saves.rewrite(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (saves) |rewritten| {
            allocator.free(optimized);
            optimized = rewritten;
        }
        const stores = word_store.rewrite(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (stores) |rewritten| {
            allocator.free(optimized);
            optimized = rewritten;
        }
        const tails = tail_call.rewrite(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (tails) |rewritten| {
            allocator.free(optimized);
            optimized = rewritten;
        }
        const late_values = cfg_dead_values.rewriteLate(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (late_values) |rewritten| {
            allocator.free(optimized);
            optimized = rewritten;
        }
        const fixed_word_loads = fixed_word_load.rewrite(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (fixed_word_loads) |rewritten| {
            allocator.free(optimized);
            optimized = rewritten;
        }
        const dead_scratch = literal_pointer_io.rewriteDeadScratch(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (dead_scratch) |rewritten| {
            allocator.free(optimized);
            optimized = rewritten;
            const initializers = cfg_dead_values.rewriteLate(allocator, program, optimized) catch |err| {
                allocator.free(optimized);
                return err;
            };
            if (initializers) |cleaned| {
                allocator.free(optimized);
                optimized = cleaned;
            }
        }
        const fixed_word_stores = fixed_word_store.rewrite(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (fixed_word_stores) |rewritten| {
            allocator.free(optimized);
            optimized = rewritten;
        }
        const shared_products = shifted_product_reuse.rewrite(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (shared_products) |rewritten| {
            allocator.free(optimized);
            optimized = rewritten;
        }
        const high_products = shifted_product_reuse.rewriteHigh(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (high_products) |rewritten| {
            allocator.free(optimized);
            optimized = rewritten;
        }
        const known_high = literal_pointer_io.rewriteKnownHighStack(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (known_high) |rewritten| {
            allocator.free(optimized);
            optimized = rewritten;
        }
        const zero_high = masked_multiply.rewriteZeroHighRotate(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (zero_high) |rewritten| {
            allocator.free(optimized);
            optimized = rewritten;
        }
        const products = multiply_helper.rewrite(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (products) |rewritten| {
            allocator.free(optimized);
            optimized = rewritten;
        }
        const fills = array_fill.rewrite(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (fills) |rewritten| {
            allocator.free(optimized);
            optimized = rewritten;
        }
        const register_latches = counted_latch.rewriteRegister(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (register_latches) |rewritten| {
            allocator.free(optimized);
            optimized = rewritten;
        }
        const indexes = index_loads.rewrite(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (indexes) |rewritten| {
            allocator.free(optimized);
            optimized = rewritten;
        }
        const shift_stores = fixed_word_store.rewriteShiftStores(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (shift_stores) |rewritten| {
            allocator.free(optimized);
            optimized = rewritten;
        }
        const known_index_stores = fixed_word_store.rewriteKnownIndex(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (known_index_stores) |rewritten| {
            allocator.free(optimized);
            optimized = rewritten;
            // Absolute stores no longer consume the index register.
            const dead_initializers = cfg_dead_values.rewriteLate(allocator, program, optimized) catch |err| {
                allocator.free(optimized);
                return err;
            };
            if (dead_initializers) |cleaned| {
                allocator.free(optimized);
                optimized = cleaned;
            }
        }
        const fallback_index = stream_copy.reuseFallbackIndex(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (fallback_index) |rewritten| {
            allocator.free(optimized);
            optimized = rewritten;
        }
        const available_values = register_values.rewrite(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (available_values) |rewritten| {
            allocator.free(optimized);
            optimized = rewritten;
        }
        const safe_guards = stack_guard_elision.rewrite(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (safe_guards) |rewritten| {
            allocator.free(optimized);
            optimized = rewritten;
        }
        const fixed_stack = stack_fixed_access.rewrite(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (fixed_stack) |rewritten| {
            allocator.free(optimized);
            optimized = rewritten;
        }
        const fixed_pointers = stack_pointer_constants.rewrite(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (fixed_pointers) |rewritten| {
            allocator.free(optimized);
            optimized = rewritten;
        }
        const word_packets = word_add_packets.rewrite(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (word_packets) |rewritten| {
            allocator.free(optimized);
            optimized = rewritten;
        }
        const private_stores = private_local_stores.rewriteWithStorage(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (private_stores) |rewritten| {
            allocator.free(optimized);
            optimized = rewritten;
        }
        const arena_stores = arena_local_stores.rewrite(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (arena_stores) |rewritten| {
            allocator.free(optimized);
            optimized = rewritten;
        }
        const unread_links = saved_frame_links.rewrite(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (unread_links) |rewritten| {
            allocator.free(optimized);
            optimized = rewritten;
        }
        const narrow_shifts = word_shift_high_zero.rewrite(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (narrow_shifts) |rewritten| {
            allocator.free(optimized);
            optimized = rewritten;
        }
        const redundant_scratch = scratch_reloads.rewrite(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (redundant_scratch) |rewritten| {
            allocator.free(optimized);
            optimized = rewritten;
        }
        const high_masks = word_shift_high_zero.rewriteZeroHighMasks(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (high_masks) |rewritten| {
            allocator.free(optimized);
            optimized = rewritten;
        }
        const backedges = short_branches.threadBackedges(allocator, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (backedges) |rewritten| {
            allocator.free(optimized);
            optimized = rewritten;
        }
        const stack_shortened = shortenStackBranches(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (stack_shortened) |rewritten| {
            allocator.free(optimized);
            optimized = rewritten;
        }
        const entry_loads = private_entry_loads.rewrite(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (entry_loads) |rewritten| {
            allocator.free(optimized);
            optimized = rewritten;
        }
        const path_loads = private_entry_loads.rewriteWithPaths(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (path_loads) |rewritten| {
            allocator.free(optimized);
            optimized = rewritten;
        }
        const transfers = private_entry_loads.rewriteTransfers(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (transfers) |rewritten| {
            allocator.free(optimized);
            optimized = rewritten;
        }
        const stack_reads = stack_available_loads.rewriteWithStores(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (stack_reads) |rewritten| {
            allocator.free(optimized);
            optimized = rewritten;
        }
        const redundant_transfers = register_values.rewriteDeadTransfers(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (redundant_transfers) |rewritten| {
            allocator.free(optimized);
            optimized = rewritten;
        }
        const readonly_parameters = @import("readonly_parameter_alias.zig").rewrite(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (readonly_parameters) |rewritten| {
            allocator.free(optimized);
            optimized = rewritten;
        }
        const unread_real_parameters = private_local_stores.rewriteRealParametersWithStorage(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (unread_real_parameters) |rewritten| {
            allocator.free(optimized);
            optimized = rewritten;
        }
        const byte_masks = @import("byte_constant_masks.zig").rewrite(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (byte_masks) |rewritten| {
            allocator.free(optimized);
            optimized = rewritten;
        }
    }
    const dead_hardware = @import("dead_hardware_temporaries.zig").rewrite(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (dead_hardware) |rewritten| {
        allocator.free(optimized);
        optimized = rewritten;
    }
    const register_temporaries = @import("register_temporaries.zig").rewrite(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (register_temporaries) |rewritten| {
        allocator.free(optimized);
        optimized = rewritten;
    }
    const known_bytes = @import("known_byte_values.zig").rewrite(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (known_bytes) |rewritten| {
        allocator.free(optimized);
        optimized = rewritten;
    }
    const owned_reloads = @import("register_values.zig").rewriteReloads(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (owned_reloads) |rewritten| {
        allocator.free(optimized);
        optimized = rewritten;
    }
    const dead_results = @import("dead_cpu_results.zig").rewrite(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (dead_results) |rewritten| {
        allocator.free(optimized);
        optimized = rewritten;
    }
    const late_inlined = single_call_leaf.rewriteLateClosed(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (late_inlined) |rewritten| {
        allocator.free(optimized);
        optimized = rewritten;
        const cleaned = @import("post_inline_cleanup.zig").rewrite(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (cleaned) |text| {
            allocator.free(optimized);
            optimized = text;
        }
    }
    const closed_parameters = @import("readonly_parameter_alias.zig").rewriteLateClosed(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (closed_parameters) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    const unread_parameters = private_local_stores.rewriteLateParametersWithStorage(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (unread_parameters) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    const commuted_operands = @import("commutative_operands.zig").rewrite(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (commuted_operands) |text| {
        allocator.free(optimized);
        optimized = text;
        const unread_after_commute = private_local_stores.rewriteLateParametersWithStorage(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (unread_after_commute) |cleaned| {
            allocator.free(optimized);
            optimized = cleaned;
        }
    }
    const fixed_pointer_locals = private_local_stores.rewriteFixedPointerLocalsWithStorage(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (fixed_pointer_locals) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    const inline_word_transfers = @import("inline_word_transfers.zig").rewrite(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (inline_word_transfers) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    // RAM-backed source publications close register-only liveness proofs.
    // Keep this last until subsequent passes explicitly model those reads.
    const late_constants = private_local_stores.rewriteLateScalarLocalsWithStorage(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (late_constants) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    const readonly_arguments = @import("readonly_argument_loads.zig").rewrite(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (readonly_arguments) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    const carry_words = @import("widening_carry.zig").rewrite(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (carry_words) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    if (stop != .without_closed_recurrence) {
        const recurrence = @import("closed_word_recurrence.zig").rewrite(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (recurrence) |text| {
            allocator.free(optimized);
            optimized = text;
        }
    }
    if (stop == .before_stack_packets) return optimized;
    const stack_packets = @import("stack_register_packets.zig").rewrite(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (stack_packets) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    const biased_stack = @import("stack_byte_bias.zig").rewrite(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (biased_stack) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    const biased_static = @import("stack_byte_bias.zig").rewriteStatic(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (biased_static) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    const cycle_values = cfg_dead_values.rewriteUnreadCycles(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (cycle_values) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    const selected_bytes = @import("selected_byte_register.zig").rewrite(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (selected_bytes) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    const available_reloads = @import("ram_reload_availability.zig").rewrite(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (available_reloads) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    if (@import("builtin").is_test and stop == .before_stack_affine) return optimized;
    if (!@import("builtin").is_test or stop != .without_closed_affine) {
        const stack_sums = affine_reduction.rewriteStack(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (stack_sums) |text| {
            allocator.free(optimized);
            optimized = text;
        }
    }
    if (@import("builtin").is_test and stop == .before_regional_pointer) return optimized;
    const regional_pointers = pointer_add.rewriteApplicationRegions(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (regional_pointers) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    if (@import("builtin").is_test and stop == .before_selector_word_add) return optimized;
    const selector_adds = @import("selector_word_add.zig").rewrite(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (selector_adds) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    if (@import("builtin").is_test and stop == .before_loop_stack) return optimized;
    const loop_stack = @import("loop_stack_reservation.zig").rewrite(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (loop_stack) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    if (@import("builtin").is_test and stop == .before_regional_control) return optimized;
    const regional_result = if (@import("builtin").is_test and stop == .without_regional_boolean)
        @import("regional_control.zig").rewriteWithoutBooleanForTest(allocator, program, optimized)
    else
        @import("regional_control.zig").rewrite(allocator, program, optimized);
    const regional_control = regional_result catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (regional_control) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    if (@import("builtin").is_test and stop == .before_regional_ram) return optimized;
    const regional_ram = @import("regional_ram_availability.zig").rewrite(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (regional_ram) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    if (@import("builtin").is_test and stop == .before_transient_stack) return optimized;
    const transient_stack = @import("transient_stack_stores.zig").rewrite(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (transient_stack) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    if (@import("builtin").is_test and stop == .before_stack_prefix) return optimized;
    const stack_prefix = @import("stack_recurrence_prefix.zig").rewrite(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (stack_prefix) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    if (@import("builtin").is_test and stop == .before_loop_formals) return optimized;
    const loop_formals = @import("loop_formal_invariants.zig").rewrite(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (loop_formals) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    if (@import("builtin").is_test and stop == .before_loop_bytes) return optimized;
    const loop_bytes = @import("loop_formal_bytes.zig").rewrite(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (loop_bytes) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    if (@import("builtin").is_test and stop == .before_membership) return optimized;
    const membership = @import("parity_membership.zig").rewrite(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (membership) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    if (@import("builtin").is_test and stop == .before_capture_high) return optimized;
    const capture_high = @import("loop_capture_high.zig").rewrite(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (capture_high) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    if (@import("builtin").is_test and stop == .before_private_high) return optimized;
    const private_high = @import("private_high_stores.zig").rewrite(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (private_high) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    if (@import("builtin").is_test and stop == .before_static_prefix) return optimized;
    const static_prefix = @import("static_recurrence_prefix.zig").rewrite(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (static_prefix) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    if (@import("builtin").is_test and stop == .before_dead_scratch) return optimized;
    const dead_scratch = @import("regional_dead_scratch.zig").rewrite(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (dead_scratch) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    if (@import("builtin").is_test and stop == .before_return_tails) return optimized;
    const return_tails = @import("regional_return_tails.zig").rewrite(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (return_tails) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    if (@import("builtin").is_test and stop == .before_regional_inline) return optimized;
    const regional_inline = @import("regional_leaf_inline.zig").rewrite(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (regional_inline) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    if (@import("builtin").is_test and stop == .before_native_spills) return optimized;
    const native_spills = @import("native_spill_forwarding.zig").rewrite(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (native_spills) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    // Fixed-address/frame-register selection exposes further actual arena
    // values. Reuse the same private pointer/CFG proof after that selection.
    const selected_stack_values = stack_available_loads.rewrite(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (selected_stack_values) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    if (@import("builtin").is_test and stop == .before_loop_mask) return optimized;
    const loop_mask = @import("loop_predicate_masks.zig").rewrite(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (loop_mask) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    if (@import("builtin").is_test and stop == .before_store_scheduling) return optimized;
    const scheduled_values = @import("store_value_scheduling.zig").rewrite(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (scheduled_values) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    if (@import("builtin").is_test and stop == .before_scratch_sinking) return optimized;
    const sunk_scratch = @import("loop_scratch_sinking.zig").rewrite(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (sunk_scratch) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    if (@import("builtin").is_test and stop == .before_literal_formals) return optimized;
    const hoisted_arguments = @import("loop_argument_hoisting.zig").rewrite(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (hoisted_arguments) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    const literal_formals = @import("literal_formal_reads.zig").rewrite(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (literal_formals) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    if (@import("builtin").is_test and stop == .before_word_recurrence) return optimized;
    var loop_call_arena = std.heap.ArenaAllocator.init(allocator);
    defer loop_call_arena.deinit();
    const loop_call = @import("loop_call_scheduling.zig").plan(loop_call_arena.allocator(), program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    const word_recurrence = @import("loop_word_recurrence.zig").rewrite(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (word_recurrence) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    if (@import("builtin").is_test and stop == .before_static_bridge) return optimized;
    const static_bridge_links = saved_frame_links.rewriteStaticBridges(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (static_bridge_links) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    if (@import("builtin").is_test and stop == .before_call_inputs) return optimized;
    const call_inputs = @import("call_input_dead_values.zig").rewrite(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (call_inputs) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    if (@import("builtin").is_test and stop == .before_literal_guard) return optimized;
    const literal_guards = @import("literal_stack_guards.zig").rewrite(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (literal_guards) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    if (@import("builtin").is_test and stop == .before_word_funnel) return optimized;
    const funnel = @import("word_funnel.zig").rewrite(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (funnel) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    // Only these two selectors emit the fixed-extent jumps. Retain the
    // actual checked output until the final branch layout is known.
    const compact = @import("compact_fallthrough.zig");
    const certified = if (literal_guards != null or funnel != null)
        loop_call_arena.allocator().dupe(u8, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        }
    else
        null;
    if (@import("builtin").is_test and stop == .before_recurrence_inline) return optimized;
    const recurrence_inline = @import("word_recurrence_inline.zig").rewrite(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    const rotation = @import("rotated_loop.zig");
    var rotated: ?rotation.Plan = null;
    if (recurrence_inline) |text| {
        rotated = rotation.plan(loop_call_arena.allocator(), optimized, text) catch |err| {
            allocator.free(text);
            allocator.free(optimized);
            return err;
        };
        allocator.free(optimized);
        optimized = text;
    }
    if (@import("builtin").is_test and stop == .before_repeated_stack_setup) return optimized;
    const repeated = @import("repeated_stack_setup.zig").rewrite(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (repeated) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    const entries = @import("repeated_stack_setup.zig").forwardEntries(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (entries) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    const returns = @import("repeated_stack_setup.zig").forwardReturns(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (returns) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    if (@import("builtin").is_test and stop == .before_loop_calls) return optimized;
    const indexed_frames = @import("repeated_stack_setup.zig").indexFrames(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (indexed_frames) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    if (loop_call) |plan| {
        const applied = plan.apply(allocator, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (applied) |text| {
            allocator.free(optimized);
            optimized = text;
        }
    }
    if (@import("builtin").is_test and stop == .before_loop_carry) return optimized;
    const carried = @import("loop_register_carry.zig").rewrite(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (carried) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    const word_loop = @import("word_loop_layout.zig").rewrite(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (word_loop) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    if (@import("builtin").is_test and stop == .before_expression_stack) return optimized;
    const expression_stack = @import("expression_stack.zig").rewrite(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (expression_stack) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    if (@import("builtin").is_test and stop == .before_private_writes) return optimized;
    const writes = @import("private_word_writes.zig").rewrite(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (writes) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    if (@import("builtin").is_test and stop == .before_private_y) return optimized;
    const private_y = @import("private_y.zig").rewrite(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (private_y) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    if (@import("builtin").is_test and stop == .before_constant_placement) return optimized;
    const shared_links = saved_frame_links.shared(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (shared_links) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    const placed = @import("constant_placement.zig").rewriteWithRotation(allocator, program, optimized, rotated) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (placed) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    const display = @import("display_placement.zig").rewrite(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (display) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    if (certified) |selected| {
        const shortened = compact.rewrite(allocator, program, selected, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (shortened) |text| {
            allocator.free(optimized);
            optimized = text;
        }
    }
    const shifts = @import("private_word_shifts.zig").rewrite(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (shifts) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    if (shifts != null) {
        const restoring = @import("restoring_step.zig").rewrite(allocator, program, optimized) catch |err| {
            allocator.free(optimized);
            return err;
        };
        if (restoring) |text| {
            allocator.free(optimized);
            optimized = text;
        }
    }
    if (@import("builtin").is_test and stop == .before_argument_copy) return optimized;
    const copied = @import("argument_copy.zig").rewrite(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (copied) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    if (@import("builtin").is_test and stop == .before_entry_add) return optimized;
    const added = @import("argument_copy.zig").addition(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (added) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    // Cost only surviving scalar loads. Earlier selection can replace a
    // faster straight-line clear once register cleanup removes reloads.
    const clear = @import("record_clear.zig").rewrite(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (clear) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    const pointers = @import("record_pointer.zig").rewrite(allocator, program, optimized) catch |err| {
        allocator.free(optimized);
        return err;
    };
    if (pointers) |text| {
        allocator.free(optimized);
        optimized = text;
    }
    return optimized;
}

test "R215 complete pipeline keeps explicit native helper calls and full parameter types" {
    const a = std.testing.allocator;
    for ([_][]const u8{ "static", "stack" }) |convention| {
        const path = try std.fmt.allocPrint(a, "examples/benchmarks/calls/real_calls/nested_{s}.zp64", .{convention});
        defer a.free(path);
        const source = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, path, a, .limited(65536));
        defer a.free(source);
        const parsed = try @import("../../parser.zig").parseSource(a, source);
        defer parsed.deinit(a);
        const assembly = try emitProgram(a, parsed.program);
        defer a.free(assembly);
        for ([_][]const u8{ "workload_mix", "workload_update" }) |name| {
            const function = parsed.program.findFunction(name).?;
            try std.testing.expect(function.return_type == .u16);
            try std.testing.expectEqual(@as(usize, 2), function.params.len);
            for (function.params) |param| try std.testing.expect(param.ty == .u16);
            const call = try std.fmt.allocPrint(a, "    jsr {s}\n", .{name});
            defer a.free(call);
            try std.testing.expect(std.mem.indexOf(u8, assembly, call) != null);
        }
        if (std.mem.eql(u8, convention, "static")) {
            try std.testing.expect(std.mem.indexOf(u8, assembly, "zeropage_stack_bias_carry_") != null);
            try std.testing.expect(std.mem.indexOf(u8, assembly, "    rol\n    tax\n    pla\n") != null);
            try std.testing.expect(std.mem.indexOf(u8, assembly, "adc workload_update_delta") == null);
        }
    }
}

fn shortenStackBranches(allocator: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    if (std.mem.indexOf(u8, assembly, "\nzeropage_stack_overflow_trap:\n") == null) return null;
    const image = program.zeropage_options.image;
    if (image.load_addr < 0x0200 or !try frame_layout.hasPrivateStackLayout(allocator, program)) return null;
    if (try placement_domains.observesPrivateStack(allocator, program, .{ .start = image.load_addr, .end = image.address_limit }) or
        try placement_domains.observesMovableImage(allocator, program, .{ .start = 0x0100, .end = 0x0200 })) return null;
    const result = try short_branches.rewriteWithStackOverflowTrap(allocator, assembly);
    if (result.stats.folds != 0) return result.assembly;
    allocator.free(result.assembly);
    return null;
}

fn emitUnoptimizedWithInventory(allocator: std.mem.Allocator, program: ast.Program, options: EmitOptions, inventory: ?*static_facts.Inventory) ![]u8 {
    if (inventory) |facts| {
        std.debug.assert(facts.roots.items.len == 0 and facts.cells.items.len == 0);
        const emission = try emitter.emitProgramWithFacts(allocator, program, options);
        facts.* = emission.inventory; // move both owned results to their owners
        return emission.assembly;
    }
    // Ordinary compilation never constructs facts or calls inventory append.
    return emitUnoptimizedAssemblyWithOptions(allocator, program, options);
}

pub fn emitUnoptimizedAssembly(allocator: std.mem.Allocator, program: ast.Program) ![]u8 {
    return emitter.emitProgram(allocator, program);
}

pub fn emitUnoptimizedAssemblyWithOptions(allocator: std.mem.Allocator, program: ast.Program, options: EmitOptions) ![]u8 {
    return emitter.emitProgramWithOptions(allocator, program, options);
}

pub fn finalizeAssembly(allocator: std.mem.Allocator, assembly: []u8) ![]u8 {
    return optimizer.finalizeAssembly(allocator, assembly);
}

test "operand selection reclaims unread parameter storage and retains public parameters" {
    const a = std.testing.allocator;
    const source =
        \\memory {
        \\    region inputs: c64 at 0xc100 size 4;
        \\    region outputs: c64 at 0xc110 size 2;
        \\    image prg { address_limit = 0xc000; }
        \\}
        \\fn step(state: u16, input: u16) u16 { return (state + input) + 0x8103; }
        \\fn run(seed: u16, count: u8) u16 {
        \\    var state: u16 = seed;
        \\    var i: u16 = 0;
        \\    while (i < count) { state = step(state, i); i += 1; }
        \\    return state;
        \\}
        \\fn benchmark() callconv(.static) void {
        \\    const seed: *volatile u16 = @ptrFromInt(0xc100);
        \\    const count: *volatile u8 = @ptrFromInt(0xc102);
        \\    const output: *volatile u16 = @ptrFromInt(0xc110);
        \\    output.* = run(seed.*, count.*);
        \\}
        \\export fn main() void { benchmark(); }
    ;
    for ([_]bool{ false, true }) |public| {
        const text = if (public) try std.mem.replaceOwned(u8, a, source, "fn step", "export fn step") else try a.dupe(u8, source);
        defer a.free(text);
        const parsed = try @import("../../parser.zig").parseSource(a, text);
        defer parsed.deinit(a);
        const assembly = try emitProgramInternal(a, parsed.program, .{}, null, .without_closed_recurrence);
        defer a.free(assembly);
        if (public) {
            try std.testing.expect(std.mem.indexOf(u8, assembly, "\nstep_input:\n    .word 0\n") != null);
            try std.testing.expect(std.mem.indexOf(u8, assembly, "zeropage_elided_static_parameter owner=step binding=input") == null);
        } else {
            try std.testing.expect(std.mem.indexOf(u8, assembly, "\nstep_input:\n") == null);
            try std.testing.expect(std.mem.indexOf(u8, assembly, "zeropage_elided_static_parameter owner=step binding=input label=step_input width=2") != null);
            try std.testing.expect(std.mem.indexOf(u8, assembly, "zeropage_private_parameter_store caller=run owner=step binding=input label=step_input byte=0 register=a") != null);
            try std.testing.expect(std.mem.indexOf(u8, assembly, "zeropage_private_parameter_store caller=run owner=step binding=input label=step_input byte=1 register=x") != null);
        }
    }
}

test "fixed pointer storage pruning preserves volatile pointer types in the source program" {
    const a = std.testing.allocator;
    const source =
        \\memory {
        \\    region inputs: c64 at 0xc100 size 2;
        \\    region outputs: c64 at 0xc110 size 2;
        \\    image prg { address_limit = 0xc000; }
        \\}
        \\fn benchmark() callconv(.static) void {
        \\    const src: *volatile u16 = @ptrFromInt(0xc100);
        \\    const dst: *volatile u16 = @ptrFromInt(0xc110);
        \\    dst.* = src.* + 1;
        \\}
        \\export fn main() void { benchmark(); }
    ;
    const parsed = try @import("../../parser.zig").parseSource(a, source);
    defer parsed.deinit(a);
    const assembly = try emitProgram(a, parsed.program);
    defer a.free(assembly);
    for ([_][]const u8{ "src", "dst" }, 0..) |binding, index| {
        const function = parsed.program.findFunction("benchmark").?;
        const ty = function.body[index].var_decl.ty.?;
        try std.testing.expect(ty == .pointer);
        try std.testing.expect(ty.pointer.is_volatile and !ty.pointer.is_many);
        try std.testing.expect(ty.pointer.child == .scalar and ty.pointer.child.scalar == .u16);
        const label = try std.fmt.allocPrint(a, "\nbenchmark_{s}:\n", .{binding});
        defer a.free(label);
        try std.testing.expect(std.mem.indexOf(u8, assembly, label) == null);
        const event = try std.fmt.allocPrint(a, "zeropage_elided_static_local owner=benchmark binding={s} label=benchmark_{s} width=2", .{ binding, binding });
        defer a.free(event);
        try std.testing.expect(std.mem.indexOf(u8, assembly, event) != null);
    }
}

test "inline word transfer selection preserves complete source parameters and real stack calls" {
    const a = std.testing.allocator;
    for ([_][]const u8{ "static", "stack" }) |convention| {
        const path = try std.fmt.allocPrint(a, "examples/benchmarks/calls/leaf_{s}.zp64", .{convention});
        defer a.free(path);
        const source = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, path, a, .limited(1024 * 1024));
        defer a.free(source);
        const parsed = try @import("../../parser.zig").parseSource(a, source);
        defer parsed.deinit(a);
        const output = try emitProgramInternal(a, parsed.program, .{}, null, .without_closed_recurrence);
        defer a.free(output);
        const is_static = std.mem.eql(u8, convention, "static");
        try std.testing.expectEqual(is_static, std.mem.indexOf(u8, output, "zeropage_private_parameter_store caller=workload_run owner=workload_step binding=input label=workload_step_input byte=0 register=y") != null);
        if (is_static) {
            try std.testing.expect(std.mem.indexOf(u8, output, "label=workload_step_input byte=1 register=c") != null);
            try std.testing.expect(parsed.program.findFunction("workload_step").?.params[1].ty == .u16);
        } else {
            try std.testing.expect(std.mem.indexOf(u8, output, "inline_word_transfer") == null);
            try std.testing.expect(std.mem.indexOf(u8, output, "jsr workload_step") != null);
        }
    }
}

test "readonly argument load selection preserves complete RAM words and real stack ABI" {
    const a = std.testing.allocator;
    for ([_][]const u8{ "static", "stack" }) |convention| {
        const path = try std.fmt.allocPrint(a, "examples/benchmarks/calls/leaf_{s}.zp64", .{convention});
        defer a.free(path);
        const source = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, path, a, .limited(1024 * 1024));
        defer a.free(source);
        const parsed = try @import("../../parser.zig").parseSource(a, source);
        defer parsed.deinit(a);
        const output = try emitProgramInternal(a, parsed.program, .{}, null, .without_closed_recurrence);
        defer a.free(output);
        const is_static = std.mem.eql(u8, convention, "static");
        try std.testing.expectEqual(is_static, std.mem.indexOf(u8, output, "zeropage_private_parameter_store caller=workload_run owner=workload_step binding=state label=workload_step_state byte=0 memory=workload_run_state") != null);
        if (is_static) {
            try std.testing.expect(std.mem.indexOf(u8, output, "label=workload_step_state byte=1 memory=workload_run_state") != null);
            try std.testing.expect(std.mem.indexOf(u8, output, "\nworkload_run_state:\n    .word 0\n") != null);
            try std.testing.expect(parsed.program.findFunction("workload_step").?.params[0].ty == .u16);
        } else {
            try std.testing.expect(std.mem.indexOf(u8, output, "readonly_argument_load") == null);
            try std.testing.expect(std.mem.indexOf(u8, output, "jsr workload_step") != null);
        }
    }
}

test "inline extra low-save coalescing retains original words RAM arguments and exported ABI" {
    const a = std.testing.allocator;
    const source = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, "tests/fixtures/optimization/readonly_parameters_add_runtime.zp64", a, .limited(1024 * 1024));
    defer a.free(source);
    for ([_]bool{ false, true }) |public| {
        const text = if (public) try std.mem.replaceOwned(u8, a, source, "fn workload_step", "export fn workload_step") else try a.dupe(u8, source);
        defer a.free(text);
        const parsed = try @import("../../parser.zig").parseSource(a, text);
        defer parsed.deinit(a);
        const assembly = try emitProgramInternal(a, parsed.program, .{}, null, .without_closed_recurrence);
        defer a.free(assembly);
        if (public) {
            try std.testing.expect(std.mem.indexOf(u8, assembly, "\nworkload_step_input:\n    .word 0\n") != null);
            try std.testing.expect(std.mem.indexOf(u8, assembly, "jsr workload_step") != null);
        } else {
            try std.testing.expect(std.mem.indexOf(u8, assembly, "label=workload_step_input byte=0 register=y") != null);
            try std.testing.expect(std.mem.indexOf(u8, assembly, "label=workload_step_input byte=1 register=c") != null);
            try std.testing.expect(std.mem.indexOf(u8, assembly, "label=workload_step_state byte=0 memory=workload_run_state") != null);
            try std.testing.expect(std.mem.indexOf(u8, assembly, "label=workload_step_state byte=1 memory=workload_run_state") != null);
            try std.testing.expect(parsed.program.findFunction("workload_step").?.params[1].ty == .u16);
            try std.testing.expect(std.mem.indexOf(u8, assembly, "\nworkload_root_seed:\n    .word 0\n") != null);
        }
    }
}

test "late scalar storage retains mutable assignments and real private entry while stack ABI stays allocated" {
    const a = std.testing.allocator;
    for ([_][]const u8{ "static", "stack" }) |convention| {
        const path = try std.fmt.allocPrint(a, "examples/benchmarks/calls/nested_{s}.zp64", .{convention});
        defer a.free(path);
        const raw = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, path, a, .limited(1024 * 1024));
        defer a.free(raw);
        const entry = try std.mem.replaceOwned(u8, a, raw, "fn benchmark() callconv(.static)", "fn benchmark()");
        defer a.free(entry);
        // A distinct final expression isolates late mutable-store DSE from loop summarization.
        const source = if (std.mem.eql(u8, convention, "static"))
            try std.mem.replaceOwned(u8, a, entry, "return state;", "return state + 1;")
        else
            try a.dupe(u8, entry);
        defer a.free(source);
        const parsed = try @import("../../parser.zig").parseSource(a, source);
        defer parsed.deinit(a);
        const assembly = try emitProgram(a, parsed.program);
        defer a.free(assembly);
        if (std.mem.eql(u8, convention, "static")) {
            try std.testing.expect(std.mem.indexOf(u8, assembly, "\nworkload_update:\n") != null);
            try std.testing.expect(std.mem.indexOf(u8, assembly, "jsr workload_update") != null);
            try std.testing.expect(std.mem.indexOf(u8, assembly, "\nworkload_update_delta:\n") == null);
            try std.testing.expectEqual(@as(usize, 3), std.mem.count(u8, assembly, "owner=workload_update binding=delta label=workload_update_delta byte=0 register=a"));
            try std.testing.expectEqual(@as(usize, 3), std.mem.count(u8, assembly, "owner=workload_update binding=delta label=workload_update_delta byte=1 register=x"));
            const declaration = parsed.program.findFunction("workload_update").?.body[0].var_decl;
            try std.testing.expect(declaration.mutable and declaration.ty.? == .u16);
        } else {
            try std.testing.expect(std.mem.indexOf(u8, assembly, "zeropage_elided_static_local owner=workload_update binding=delta") == null);
            try std.testing.expect(std.mem.indexOf(u8, assembly, "jsr workload_update") != null);
        }
    }
}

test "record clear selects complete private initialization and preserves scalar fallbacks" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const source =
        \\const Score = struct { low:u16, high:u16 };
        \\const State = struct { score:Score, bytes:[32]u8 };
        \\export fn main() void {
        \\    var state = State{ .score=Score{.low=0,.high=0}, .bytes=[_]u8{
        \\        0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,
        \\        0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,
        \\    }};
        \\    state.score.low = 5;
        \\}
    ;
    const pass = @import("record_clear.zig");
    const parser = @import("../../parser.zig");
    const p = (try parser.parseSource(a, source)).program;
    const raw = try optimizer.finalizeAssemblyWithOptions(a, try emitUnoptimizedAssembly(a, p), .{ .cleanup_values = true });
    const compacted = try pass.rewrite(a, p, raw) orelse return error.NoRecordClear;
    try std.testing.expect(try pass.rewrite(a, p, compacted) == null);
    const final = try emitProgram(a, p);
    try std.testing.expect(std.mem.indexOf(u8, final, "zeropage_record_clear_loop:") == null);
    try std.testing.expect(std.mem.indexOf(u8, final, "    sta main_state_bytes+1\n    sta main_state_bytes+2\n") != null);
    for ([_][2][]const u8{
        .{ "    sta main_state_bytes+3\n", "    sta main_state_bytes+4\n" },
        .{ "    sta main_state_bytes+3\n", "    sta $d020\n" },
        .{ "    sta main_state_bytes+3\n", "entry:\n    sta main_state_bytes+3\n" },
        .{ "    ldx #0\n", "    ldx #1\n" },
        .{ "main:\n", "zeropage_record_clear_loop:\nmain:\n" },
        .{ "main:\n", "; inline asm\nmain:\n" },
    }) |change| {
        const different = try std.mem.replaceOwned(u8, a, raw, change[0], change[1]);
        try std.testing.expect(!std.mem.eql(u8, different, raw));
        try std.testing.expect(try pass.rewrite(a, p, different) == null);
    }
    const video = try std.mem.replaceOwned(u8, a, source, "state.score.low = 5;", "state.score.low = 5; const screen: [*]volatile u8 = @ptrFromInt(1024); screen[state.score.low] = 7;");
    const video_program = (try parser.parseSource(a, video)).program;
    const video_final = try emitProgram(a, video_program);
    try std.testing.expect(std.mem.indexOf(u8, video_final, "zeropage_record_clear_loop:") != null);
    const table = try std.mem.replaceOwned(u8, a, source, "state.score.low = 5;", "const values = [_]u16{1,2}; const pos: u8 = 1; state.score.low = values[pos];");
    const table_program = (try parser.parseSource(a, table)).program;
    try std.testing.expect(!try placement_domains.observesRecordLayout(a, table_program));
    var alternate = p;
    alternate.zeropage_options.zero_page.interrupts = .application;
    try std.testing.expect(try pass.rewrite(a, alternate, raw) == null);
    for ([_][2][]const u8{
        .{ ".low=0", ".low=1" },
        .{ "var state", "const ptr: [*]volatile u8 = @ptrFromInt(8192); var state" },
        .{ "export fn main", "export fn external() void {} export fn main" },
        .{ "state.score.low = 5;", "const ptr: [*]volatile u8 = @ptrFromInt(1024); const pos: u16 = 1025; state.score.low = ptr[pos];" },
        .{ "state.score.low = 5;", "const ptr: [*]volatile u8 = @ptrFromInt(1024); const pos: u16 = 1025; ptr[pos] |= 1;" },
    }) |change| {
        const changed = try std.mem.replaceOwned(u8, a, source, change[0], change[1]);
        const parsed = try parser.parseSource(a, changed);
        const other = try optimizer.finalizeAssemblyWithOptions(a, try emitUnoptimizedAssembly(a, parsed.program), .{ .cleanup_values = true });
        try std.testing.expect(try pass.rewrite(a, parsed.program, other) == null);
    }
}
