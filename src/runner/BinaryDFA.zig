const std = @import("std");
const fileHelper = @import("../fileHelper.zig");

const Allocator = std.mem.Allocator;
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

pub const BinaryDFA = struct {
    alloc: Allocator,

    nodeNames: [][]u8,
    alphabet: []u8,
    initialNode: usize,
    finalNodes: ?[]usize,
    transitions: []usize,

    pub fn readFrom(alloc: Allocator, io: Io, path: []const u8) !BinaryDFA {
        var file = try fileHelper.openFile(io, path);
        defer file.close(io);

        var buffer: [2 * 1024 * 1024]u8 = undefined;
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
