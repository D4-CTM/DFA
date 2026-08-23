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
        std.log.debug("Data capacity: {d}", .{ this.data.len });
    }

    pub fn addCol(this: *TransitionTable) !void {
        const newCols = this.cols + 1;
        this.data = try this.alloc.realloc(this.data, (this.rows * newCols));

        const cols = this.cols;
        for (0..this.rows) |row| {
            const targetRow = (this.rows-1) - row;

            const oldPos = targetRow * cols;
            const newPos = targetRow * newCols;

            std.mem.copyBackwards(usize, this.data[newPos..(newPos + cols)], this.data[oldPos..(oldPos + cols)]);
        }

        this.cols += 1;
        std.log.debug("Data capacity: {d}", .{ this.data.len });
    }

    pub fn tableCapcity(this: *TransitionTable) usize {
        return this.cols * this.rows;
    }

    pub fn addTransition(this: *TransitionTable, row: usize, col: usize, data: usize) !void {
        std.log.debug("Transition: {d} -> {d} : {d}", .{row, col, data});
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
        std.log.debug("Created succesfully", .{});
    }

    pub fn getTransition(this: *TransitionTable, row: usize, col: usize) !usize {
        if (row > this.rows) {
            std.log.err("Invalid row [{d}]. Current row len: {d}", .{row, this.rows});
            return error.InvalidRow;
        }

        if (col > this.cols) {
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
        try this.transitions.addCol();

        return this.alphabet.len - 1;
    }

    pub fn getOrPutNode(this: *FormalDFA, name: []u8) !usize {
        if (this.nodeNames.indexOf(name)) |idx| {
            return idx;
        }

        try this.nodeNames.put(name);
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
            std.log.info("Transitions:", .{});
            for (0..this.transitions.rows) |rowIdx| {
                logIntArr("Data", try this.transitions.getRow(rowIdx));
            }
        } else std.log.warn("Invalid transition table. Missing transitions", .{});
    }

    /// File format
    /// 1. NodeNames : usize -> [usize -> []u8]
    /// 2. Alphabet : usize -> [u8]
    /// 3. InitialNode : usize
    /// 4. FinalNode : bool (-> usize -> [usize])
    /// 5. transitions : [usize]
    ///
    /// The `[usize -> []u8]` is used for storing strings.
    /// Transitions are saved directly cause the nodeNames.len and 
    /// alphabet.len are the rows and columns, respectively.
    pub fn writeTo(this: *FormalDFA, w: *std.Io.Writer) !void {
        if (!this.transitions.isValid()) {
            std.log.err("Not every node has a transition", .{});
            return error.InvalidTransitions;
        }

        if (this.sliceNodes()) |nodes| {
            try w.writeInt(usize, nodes.len, .little);
            for (nodes) |node| {
                try w.writeInt(usize, node.len, .little);
                try w.writeSliceEndian(u8, node, .little);
            }
        } else {
            std.log.err("Expected at least 1 node defined.", .{});
            return error.InvalidNodeList;
        }

        if (this.sliceAlph()) |alphs| {
            try w.writeInt(usize, alphs.len, .little);
            try w.writeSliceEndian(u8, alphs, .little);
        } else {
            std.log.err("Expected at least 1 alphabet item.", .{});
            return error.InvalidAlphabet;
        }

        if (this.initialNode) |in| {
            try w.writeInt(usize, in, .little);
        } else {
            std.log.err("Automaton has no initial node", .{});
            return error.InvalidInitialNode;
        }

        if (this.sliceFinalNodes()) |fNodes| {
            try w.writeInt(u8, @intFromBool(true), .little);
            try w.writeInt(usize, fNodes.len, .little);
            try w.writeSliceEndian(usize, fNodes, .little);
        } else {
            std.log.warn("Automaton has not a single final node", .{});
            try w.writeInt(u8, @intFromBool(false), .little);
        }

        try w.writeSliceEndian(usize, this.transitions.data, .little);

        try w.flush();
    }

    pub fn deinit(this: *FormalDFA) void {
        this.nodeNames.deinit();
        this.finalNodes.deinit();
        this.alphabet.deinit();
        this.transitions.deinit();
    }
};
