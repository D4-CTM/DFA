const std = @import("std");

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
    nodes: ?[][]u8 = null,
    alphabet: ?[]u8 = null,
    initialNode: ?usize = null,
    finalNodes: ?[]usize = null,
    transitions: ?[][]usize = null,

    pub fn Print(this: *FormalDFA) void {
        if (this.nodes) |nodes| {
            logStrArr("Nodes", nodes);
        } else std.log.warn("No nodes found", .{});

        if (this.alphabet) |alph| {
            logCharArr("Alphabet", alph);
        } else std.log.warn("No alphabet found", .{});

        if (this.initialNode) |in| {
            std.log.info("InitialNode: {d}", .{in});
        } else std.log.warn("No initial node found", .{});

        if (this.finalNodes) |fnds| {
            logIntArr("Final Nodes", fnds);
        } else std.log.warn("No final nodes found", .{});
    }
};
