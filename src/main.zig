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
    std.log.info("parse <path to .dnf file> <dnf name>", .{});
    std.log.info("Validates the dnf structure and stores it\n", .{});

    std.log.info("Execute <name> [-v] [<string> | -f <input file>]", .{});
    std.log.info("Executes a stored DNF and outputs if it's valid or not. Accepts a file as input if using.\n", .{});

    std.log.info("list", .{});
    std.log.info("Lists all the parsed DNFs\n", .{});

    std.log.info("Join <dnf name> <dnf name>", .{});
    std.log.info("Executions a UNION dnf\n", .{});

    std.log.info("dot <dnf name>", .{});
    std.log.info("Will output a .dot file that can be process", .{});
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
                std.log.info("parse <path to .dnf file> <name>", .{});
                std.log.err("Parse command must contain a path to a .dnf file", .{});
                return;
            };

            const name = args.next() orelse {
                std.log.info("parse <path to .dnf file> <name>", .{});
                std.log.err("Parse command must contain the name of the DNF", .{});
                return;
            };

            try DFA.VerifyDFA(io, alloc, path, name);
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
