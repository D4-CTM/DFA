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

const TransitionTable = struct {
    alloc: Allocator,

    data: []usize,
    itemCount: usize = 0,

    rows: usize = 0,
    cols: usize = 0,

    pub fn init(alloc: Allocator, capacity: usize) !TransitionTable {
        const data = try alloc.alloc(usize, capacity);
        errdefer alloc.free(data);

        return .{ .alloc = alloc, .data = data };
    }

    pub fn addRow(this: *TransitionTable) !void {
        this.data = try this.alloc.realloc(this.data, ((this.rows + 1) * this.cols));

        this.rows += 1;
    }

    pub fn addCol(this: *TransitionTable) !void {
        const newCols = this.cols + 1;
        this.data = try this.alloc.realloc(this.data, (this.rows * newCols));

        const cols = this.cols;
        for (0..this.rows) |row| {
            const targetRow = (this.rows-1) - row;

            const oldPos = targetRow * cols;
            const newPos = targetRow * newCols;

            std.log.debug("Moving: {d} -> {d}", .{oldPos, oldPos + cols});
            std.log.debug("To: {d} -> {d}", .{newPos, newPos + cols});
            std.mem.copyBackwards(usize, this.data[oldPos..(oldPos + cols)], this.data[newPos..(newPos + cols)]);
        }

        this.cols += 1;
    }

    pub fn tableCapcity(this: *TransitionTable) usize {
        return this.cols * this.rows;
    }

    pub fn addTransition(this: *TransitionTable, row: usize, col: usize, data: usize) !void {
        if (row >= this.rows) {
            std.log.err("Invalid row [{d}]. Current row len: {d}", .{row, this.rows});
            return error.InvalidRow;
        }

        if (col >= this.cols) {
            std.log.err("Invalid col [{d}]. Current col len: {d}", .{col, this.cols});
            return error.InvalidColumn;
        }

        this.data[(row * this.cols) + col] = data;
        this.itemCount += 1;
    }

    pub fn getTransition(this: *TransitionTable, row: usize, col: usize) !usize {
        if (row >= this.rows) {
            std.log.err("Invalid row [{d}]. Current row len: {d}", .{row, this.rows});
            return error.InvalidRow;
        }

        if (col >= this.cols) {
            std.log.err("Invalid col [{d}]. Current col len: {d}", .{col, this.cols});
            return error.InvalidColumn;
        }

        return this.data[(row * this.cols) + col];
    }

    pub fn getRow(this: *TransitionTable, row: usize) ![]usize {
        if (row >= this.rows) {
            std.log.err("Invalid row [{d}]. Current row len: {d}", .{row, this.rows});
            return error.InvalidRow;
        }

        const initialPos = row * this.cols;
        const finalPos = (row * this.cols) + this.cols;
        return this.data[initialPos..finalPos];
    }

    pub fn isValid(this: *TransitionTable) bool {
        return this.itemCount == (this.rows * this.cols);
    }

    pub fn deinit(this: *TransitionTable) void {
        this.alloc.free(this.data);
        this.itemCount = 0;
        this.rows = 0;
        this.cols = 0;
    }
};

pub const FormalDFA = struct {
    alloc: Allocator,

    alphabet: CharArray,
    nodeNames: StringArray,
    finalNodes: NumericArray,
    transitions: TransitionTable,
    initialNode: ?usize = null,

    pub fn init(alloc: Allocator) !FormalDFA {
        var alph = try CharArray.init(alloc, 10);
        errdefer alph.deinit();

        var nodes = try StringArray.init(alloc, 10);
        errdefer nodes.deinit();

        var finalNodes = try NumericArray.init(alloc, 10);
        errdefer finalNodes.deinit();

        var transitions = try TransitionTable.init(alloc, 1);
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
        if (this.alphabet.indexOf(alph)) |idx| {
            return idx;
        }

        try this.alphabet.put(alph);
        std.log.debug("Adding alph element: {c}", .{alph});
        try this.transitions.addCol();

        return this.alphabet.len - 1;
    }

    pub fn getOrPutNode(this: *FormalDFA, name: []u8) !usize {
        if (this.nodeNames.indexOf(name)) |idx| {
            return idx;
        }

        try this.nodeNames.put(name);
        std.log.debug("Adding node: {s}", .{name});
        try this.transitions.addRow();

        return this.nodeNames.len - 1;
    }

    pub fn getOrPutFinalNode(this: *FormalDFA, name: []u8) !usize {
        const node = try this.getOrPutNode(name);
        return try this.finalNodes.getOrPut(node);
    }

    pub fn addTransition(this: *FormalDFA, nodeA: usize, nodeB: usize, alph: usize) !void {
        try this.transitions.addTransition(nodeA, alph, nodeB);
    }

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

    pub fn print(this: *FormalDFA) !void {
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

        if (this.transitions.isValid()) {
            std.log.debug("TransitionTable:", .{});
            for (0..this.transitions.rows) |rowIdx| {
                std.log.debug("Printing Transition table row #{d} data", .{rowIdx});
                logIntArr("Data", try this.transitions.getRow(rowIdx));
            }
        } else std.log.warn("Invalid transition table. Missing transitions", .{});
    }

    pub fn deinit(this: *FormalDFA) void {
        this.nodeNames.deinit();
        this.finalNodes.deinit();
        this.alphabet.deinit();
        this.transitions.deinit();
    }
};
