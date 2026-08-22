//! Table of symbols implementation
const std = @import("std");
const ArrayList = @import("../structures/ArrayList.zig");

const Allocator = std.mem.Allocator;

const Alphabet = ArrayList.ArrayList(u8);
const NodeNames = ArrayList.ArrayList([]u8);
const FinalNodes = ArrayList.ArrayList(usize);

pub const SymbolTable = struct {
    alloc: Allocator,
    alphabet: Alphabet,
    nodeNames: NodeNames,
    finalNodes: FinalNodes,

    pub fn init(alloc: Allocator) !SymbolTable {
        var alph = try Alphabet.init(alloc, 10);
        errdefer alph.deinit();

        var nodes = try NodeNames.init(alloc, 10);
        errdefer nodes.deinit();

        var finalNodes = try FinalNodes.init(alloc, 10);
        errdefer finalNodes.deinit();

        return .{
            .alloc = alloc,
            .alphabet = alph,
            .nodeNames = nodes,
            .finalNodes = finalNodes,
        };
    }

    pub fn getOrPutAlph(this: *SymbolTable, alph: u8) !u8 {
        return try this.alphabet.getOrPut(alph);
    }

    pub fn getOrPutNode(this: *SymbolTable, name: []u8) !usize {
        const node = try this.nodeNames.getOrPut(name);
        return this.nodeNames.indexOf(node).?;
    }

    pub fn getOrPutFinalNode(this: *SymbolTable, name: []u8) ![]u8 {
        const node = try this.nodeNames.getOrPut(name);
        _ = try this.finalNodes.getOrPut(this.nodeNames.indexOf(node).?);
        return node;
    }

    pub fn sliceNodes(this: *SymbolTable) ?[][]u8 {
        if (this.nodeNames.len == 0) return null;
        return this.nodeNames.data[0..this.nodeNames.len];
    }

    pub fn sliceFinalNodes(this: *SymbolTable) ?[]usize {
        if (this.finalNodes.len == 0) return null;
        return this.finalNodes.data[0..this.finalNodes.len];
    }

    pub fn sliceAlph(this: *SymbolTable) ?[]u8 {
        if (this.alphabet.len == 0) return null;
        return this.alphabet.data[0..this.alphabet.len];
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
        this.finalNodes.deinit();
        this.alphabet.deinit();
    }
};
