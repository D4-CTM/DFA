const std = @import("std");
const fileHelper = @import("../fileHelper.zig");

const fmtAlloc = std.fmt.allocPrint;
const Allocator = std.mem.Allocator;
const eql = std.mem.eql;
const Io = std.Io;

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

fn indexOf(comptime T: type, list: []T, item: T) ?usize {
    for (list, 0..) |c, idx| if (item == c) return idx;

    return null;
}

pub fn JoinDFA(alloc: Allocator, a: *BinaryDFA, b: *BinaryDFA) !BinaryDFA {
    if (!eql(u8, a.alphabet, b.alphabet)) {
        std.log.err("Both DFA must share the same alphabet", .{});
        return error.AlphabetMissmatch;
    }

    const alph = try alloc.dupe(u8, a.alphabet);

    var nodeNames = try alloc.alloc([]u8, a.nodeNames.len * b.nodeNames.len);
    errdefer alloc.free(nodeNames);
    var initialNode: ?usize = null;

    const aFNLen = if (a.finalNodes) |afn| afn.len else 0;
    const bFNLen = if (b.finalNodes) |bfn| bfn.len else 0;

    const fNodesLen = (aFNLen * b.nodeNames.len) + (bFNLen * a.nodeNames.len) - (aFNLen * bFNLen);
    var fNodes = try alloc.alloc(usize, fNodesLen);
    errdefer alloc.free(fNodes);

    var idx: usize = 0;
    var fIdx: usize = 0;

    const transactionLen = nodeNames.len * alph.len;
    const transactions = try alloc.alloc(usize, transactionLen);
    errdefer alloc.free(transactions);
    var tIdx: usize = 0;

    for (a.nodeNames, 0..) |aNodes, aIdx| {
        const isAFNode = if (a.finalNodes) |aFNodes| indexOf(usize, aFNodes, aIdx) != null else false;
        for (b.nodeNames, 0..) |bNodes, bIdx| {
            if (aIdx == a.initialNode and bIdx == b.initialNode) initialNode = idx;
            const isBFNode = if (b.finalNodes) |bFNodes| indexOf(usize, bFNodes, bIdx) != null else false;

            nodeNames[idx] = fmtAlloc(alloc, "({s},{s})", .{ aNodes, bNodes }) catch |err| {
                for (0..idx) |i| {
                    alloc.free(nodeNames[i]);
                }
                return err;
            };

            for (alph) |alphE| {
                std.log.debug("Creating transactions for: {c} from current node [{s}]", .{alphE, nodeNames[idx]});
                const aTrans = try a.getTransation(aIdx, alphE);
                const bTrans = try b.getTransation(bIdx, alphE);


                const nodeIdx = (aTrans * b.nodeNames.len) + bTrans;
                transactions[tIdx] = nodeIdx;
                tIdx += 1;
            }

            if (isAFNode or isBFNode) {
                fNodes[fIdx] = idx;
                fIdx += 1;
            }
            idx += 1;
        }
    }
    errdefer for (0..nodeNames.len) |i| alloc.free(nodeNames[i]);
    if (initialNode == null) unreachable;
    if (fIdx < fNodes.len) {
        std.log.warn("fNodes is not filled", .{});
        unreachable;
    }

    const bdfa: BinaryDFA = .{
        .alloc = alloc,
        .alphabet = alph,
        .nodeNames = nodeNames,
        .initialNode = initialNode.?,
        .finalNodes = fNodes,
        .transitions = transactions,
    };
    return bdfa;
}

pub const BinaryDFA = struct {
    alloc: Allocator,

    nodeNames: [][]u8,
    alphabet: []u8,
    initialNode: usize,
    finalNodes: ?[]usize,
    transitions: []usize,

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
    pub fn writeTo(this: *BinaryDFA, w: *std.Io.Writer) !void {
        try w.writeInt(usize, this.nodeNames.len, .little);
        for (this.nodeNames) |node| {
            try w.writeInt(usize, node.len, .little);
            try w.writeSliceEndian(u8, node, .little);
        }

        try w.writeInt(usize, this.alphabet.len, .little);
        try w.writeSliceEndian(u8, this.alphabet, .little);

        try w.writeInt(usize, this.initialNode, .little);

        if (this.finalNodes) |fNodes| {
            try w.writeInt(u8, @intFromBool(true), .little);
            try w.writeInt(usize, fNodes.len, .little);
            try w.writeSliceEndian(usize, fNodes, .little);
        } else {
            std.log.warn("Automaton has not a single final node", .{});
            try w.writeInt(u8, @intFromBool(false), .little);
        }

        try w.writeSliceEndian(usize, this.transitions, .little);

        try w.flush();
    }

    pub fn readFrom(alloc: Allocator, io: Io, path: []const u8) !BinaryDFA {
        var file = try fileHelper.openFile(io, path);
        defer file.close(io);

        var buffer: [1024]u8 = undefined;
        var reader = file.readerStreaming(io, &buffer);
        var r = &reader.interface;

        const nodesLen = try r.takeInt(usize, .little);
        var nodeNames = try alloc.alloc([]u8, nodesLen);
        for (0..nodesLen) |idx| {
            const nameLen = try r.takeInt(usize, .little);
            nodeNames[idx] = try r.readSliceEndianAlloc(alloc, u8, nameLen, .little);
        }

        const alphabetLen = try r.takeInt(usize, .little);
        const alphs = try r.readSliceEndianAlloc(alloc, u8, alphabetLen, .little);

        const initialNode = try r.takeInt(usize, .little);

        const existsFinalNodes = try r.takeInt(u8, .little);
        var finalNodes: ?[]usize = null;
        if (existsFinalNodes == @intFromBool(true)) {
            const fNodesLen = try r.takeInt(usize, .little);
            finalNodes = try r.readSliceEndianAlloc(alloc, usize, fNodesLen, .little);
        }

        const transitionsLen = nodesLen * alphabetLen;
        const transitions = try r.readSliceEndianAlloc(alloc, usize, transitionsLen, .little);

        return .{
            .alloc = alloc,
            .nodeNames = nodeNames,
            .alphabet = alphs,
            .initialNode = initialNode,
            .finalNodes = finalNodes,
            .transitions = transitions,
        };
    }

    pub fn getTransation(this: *BinaryDFA, row: usize, data: u8) !usize {
        const alph = this.alphabet;

        const col = indexOf(u8, alph, data) orelse return error.InvalidAlphabetItem;

        return this.transitions[(row * alph.len) + col];
    }

    pub fn execute(this: *BinaryDFA, input: []const u8) !bool {
        const alph = this.alphabet;
        const fNodes = this.finalNodes orelse {
            std.log.warn("Automaton doesn't has defined a final node.", .{});
            return false;
        };

        var curNode = this.initialNode;
        for (input, 0..) |char, idx| {
            const alphIdx = indexOf(u8, alph, char) orelse {
                std.log.err("The input has an invalid character [{c}] at index: {d}", .{ char, idx });
                return error.InvalidInput;
            };

            curNode = this.transitions[(curNode * alph.len) + alphIdx];
        }

        return indexOf(usize, fNodes, curNode) != null;
    }

    pub fn print(this: *BinaryDFA) !void {
        logStrArr("Nodes", this.nodeNames);
        logCharArr("Alphabet", this.alphabet);

        std.log.info("InitialNode: {d}", .{this.initialNode});

        if (this.finalNodes) |fnds| {
            logIntArr("Final Nodes", fnds);
        } else std.log.warn("No final nodes found", .{});

        logIntArr("Transitions", this.transitions);
    }

    pub fn deinit(this: *BinaryDFA) void {
        for (this.nodeNames) |str| {
            this.alloc.free(str);
        }
        this.alloc.free(this.nodeNames);
        this.alloc.free(this.alphabet);

        if (this.finalNodes) |fNodes| {
            this.alloc.free(fNodes);
        }
        this.finalNodes = null;

        this.alloc.free(this.transitions);
    }
};
