//! Table of symbols implementation
const std = @import("std");
const ArrayList = @import("../structures/ArrayList.zig");

const Allocator = std.mem.Allocator;

const Alphabet = ArrayList.ArrayList(u8);
const NodeNames = ArrayList.ArrayList([]u8);

pub const SymbolTable = struct {
    alloc: Allocator,
    alphabet: Alphabet,
    nodeNames: NodeNames,

    pub fn init(alloc: Allocator) !SymbolTable {
        var alph = try Alphabet.init(alloc, 10);
        errdefer alph.deinit();

        var nodes = try NodeNames.init(alloc, 10);
        errdefer nodes.deinit();

        return .{
            .alloc = alloc,
            .alphabet = alph,
            .nodeNames = nodes,
        };
    }

    pub fn debugPrint(this: *SymbolTable) void {
        std.log.debug("Printing current data at table of symbols", .{});

        for (0..this.alphabet.len) |idx| {
            std.log.debug("Current alphabet: {c}", .{ this.alphabet.data[idx] });
        }

        for (0..this.nodeNames.len) |idx| {
            std.log.debug("Current nodes: {s}", .{ this.nodeNames.data[idx] });
        }
    }

    pub fn deinit(this: *SymbolTable) void {
        this.nodeNames.deinit();
        this.alphabet.deinit();
    }
};
