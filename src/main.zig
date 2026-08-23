const std = @import("std");
const Io = std.Io;

const DFA = @import("DFA");
const eql = std.mem.eql;
const ArgsIter = std.process.Args.Iterator;

const Commands = enum {
    Parse,
    Print,
    Execute,
    Join,
    Unknown,

    fn parse(str: []const u8) Commands {
        if (eql(u8, str, "parse")) {
            return .Parse;
        }

        if (eql(u8, str, "execute")) {
            return .Execute;
        }

        if (eql(u8, str, "join")) {
            return .Join;
        }

        if (eql(u8, str, "print")) {
            return .Print;
        }

        return .Unknown;
    }
};

fn help() void {
    std.log.info("Commands:", .{});
    std.log.info("parse <path to .dfa file> <?output>", .{});
    std.log.info("Validates the dfa structure and outputs a .bdfa file.\n", .{});

    std.log.info("print <path to .bdfa>", .{});
    std.log.info("Reads a .bdfa file and prints it's data.\n", .{});

    std.log.info("jxecute <path to .bdfa> [<string> | -f <input file>]", .{});
    std.log.info("Executes a .bdfa and outputs if it's valid or not.\n", .{});

    std.log.info("join <path to .bdfa 1> <path to .bdfa 2>", .{});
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
                std.log.info("parse <path to .dfa file> [<output>]", .{});
                std.log.err("Parse command must contain a path to a .dfa file", .{});
                return error.IncompleteCommand;
            };

            const name = args.next() orelse  "out.bdfa";

            try DFA.parse(io, alloc, path, name);
        },
        .Print => {
            const path = args.next() orelse {
                std.log.info("print <path to .dfa file>", .{});
                std.log.err("print command must have a path to a .dfa file", .{});
                return error.IncompleteCommand;
            };

            try DFA.print(io, alloc, path);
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
