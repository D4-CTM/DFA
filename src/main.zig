const std = @import("std");
const Io = std.Io;

const DFA = @import("DFA");
const eql = std.mem.eql;
const ArgsIter = std.process.Args.Iterator;

const Commands = enum {
    Parse,
    Execute,
    List,
    Join,
    Print,
    Unknown,

    fn parse(str: []const u8) Commands {
        if (eql(u8, str, "parse")) {
            return .Parse;
        }

        if (eql(u8, str, "execute")) {
            return .Execute;
        }

        if (eql(u8, str, "list")) {
            return .List;
        }

        if (eql(u8, str, "Join")) {
            return .Join;
        }

        return .Unknown;
    }
};

fn help() void {
    std.log.info("Commands:", .{});
    std.log.info("parse <path to .dfa file> <?output>", .{});
    std.log.info("Validates the dfa structure and outputs a .bdfa file.\n", .{});

    std.log.info("Execute <path to .bdfa> [<string> | -f <input file>]", .{});
    std.log.info("Executes a .bdfa and outputs if it's valid or not.\n", .{});

    std.log.info("Join <path to .bdfa 1> <path to .bdfa 2>", .{});
    std.log.info("Executions a UNION operation in 2 different dfa\n", .{});
}

pub fn main(init: std.process.Init) !void {
    const alloc = init.gpa;

    var args = try init.minimal.args.iterateAllocator(alloc);
    defer args.deinit();

    if (!args.skip()) {
        help();
        return;
    }

    var io = init.io;
    _ = &io;

    if (args.next()) |arg| switch (Commands.parse(arg)) {
        .Parse => {
            const path = args.next() orelse {
                std.log.info("parse <path to .dfa file>", .{});
                std.log.err("Parse command must contain a path to a .dfa file", .{});
                return;
            };

            try DFA.parse(io, alloc, path);
        },
        .Unknown => {
            help();
        },
        else => {
            std.log.warn("Not Implemented", .{});
            return;
        },
    } else {
        help();
    }
}
