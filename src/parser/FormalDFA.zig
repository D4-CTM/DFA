//! Table of symbols implementation
const std = @import("std");
const ArrayList = @import("../structures/ArrayList.zig");

const Allocator = std.mem.Allocator;

const CharArray = ArrayList.ArrayList(u8);
const StringArray = ArrayList.ArrayList([]u8);
const NumericArray = ArrayList.ArrayList(usize);

fn logIntArr(title: []const u8, arr: []usize) void {
    std.log.info("{s}: [", .{title});
    for (arr) |data| {
        std.log.info("\t{d},", .{data});
    }
    std.log.info("]", .{});
}

fn logStrArr(title: []const u8, arr: [][]u8) void {
    std.log.info("{s}: [", .{title});
    for (arr) |data| {
        std.log.info("\t{s},", .{data});
    }
    std.log.info("]", .{});
}

fn logCharArr(title: []const u8, arr: []u8) void {
    std.log.info("{s}: [", .{title});
    for (arr) |data| {
        std.log.info("\t{c},", .{data});
    }
    std.log.info("]", .{});
}

pub const FormalDFA = struct {
    alloc: Allocator,

    alphabet: CharArray,
    nodeNames: StringArray,
    finalNodes: NumericArray,
    transitions: NumericArray,
    initialNode: ?usize = null,

    pub fn init(alloc: Allocator) !FormalDFA {
        var alph = try CharArray.init(alloc, 10);
        errdefer alph.deinit();

        var nodes = try StringArray.init(alloc, 10);
        errdefer nodes.deinit();

        var finalNodes = try NumericArray.init(alloc, 10);
        errdefer finalNodes.deinit();

        var transitions = try NumericArray.init(alloc, 10);
        errdefer transitions.deinit();

        return .{
            .alloc = alloc,
            .alphabet = alph,
            .nodeNames = nodes,
            .finalNodes = finalNodes,
            .transitions = transitions,
        };
    }

    pub fn getOrPutAlph(this: *FormalDFA, alph: u8) !usize {
        return try this.alphabet.getOrPut(alph);
    }

    pub fn getOrPutNode(this: *FormalDFA, name: []u8) !usize {
        return try this.nodeNames.getOrPut(name);
    }

    pub fn getOrPutFinalNode(this: *FormalDFA, name: []u8) !usize {
        const node = try this.nodeNames.getOrPut(name);
        return try this.finalNodes.getOrPut(node);
    }

    // pub fn addTransition(this: *FormalDFA, nodeA: usize, nodeB: usize, alph: usize) !void {
    // }

    pub fn sliceNodes(this: *FormalDFA) ?[][]u8 {
        if (this.nodeNames.len == 0) return null;
        return this.nodeNames.data[0..this.nodeNames.len];
    }

    pub fn sliceFinalNodes(this: *FormalDFA) ?[]usize {
        if (this.finalNodes.len == 0) return null;
        return this.finalNodes.data[0..this.finalNodes.len];
    }

    pub fn sliceAlph(this: *FormalDFA) ?[]u8 {
        if (this.alphabet.len == 0) return null;
        return this.alphabet.data[0..this.alphabet.len];
    }

    pub fn print(this: *FormalDFA) void {
        if (this.sliceNodes()) |nodes| {
            logStrArr("Nodes", nodes);
        } else std.log.warn("No nodes found", .{});

        if (this.sliceAlph()) |alph| {
            logCharArr("Alphabet", alph);
        } else std.log.warn("No alphabet found", .{});

        if (this.initialNode) |in| {
            std.log.info("InitialNode: {d}", .{in});
        } else std.log.warn("No initial node found", .{});

        if (this.sliceFinalNodes()) |fnds| {
            logIntArr("Final Nodes", fnds);
        } else std.log.warn("No final nodes found", .{});
    }

    pub fn deinit(this: *FormalDFA) void {
        this.nodeNames.deinit();
        this.finalNodes.deinit();
        this.alphabet.deinit();
        this.transitions.deinit();
    }
};
