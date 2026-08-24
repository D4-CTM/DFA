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

    std.log.info("execute <path to .bdfa> [<string> | -f <input file>]", .{});
    std.log.info("Executes a .bdfa and outputs if it's valid or not.\n", .{});

    std.log.info("join <path to .bdfa 1> <path to .bdfa 2> <?output>", .{});
    std.log.info("Executes a UNION operation in 2 different dfa and outputs the result in a new union.bdfa\n", .{});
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
                std.log.err("Parse command must have a path to a .dfa file", .{});
                return error.IncompleteCommand;
            };

            const bytes = try DFA.readFile(io, alloc, path);
            defer alloc.free(bytes);

            const name = args.next() orelse "out.bdfa";

            try DFA.parse(io, alloc, bytes, name);
        },
        .Print => {
            const path = args.next() orelse {
                std.log.info("print <path to .dfa file>", .{});
                std.log.err("print command must have a path to a .dfa file", .{});
                return error.IncompleteCommand;
            };

            try DFA.print(io, alloc, path);
        },
        .Execute => {
            const path = args.next() orelse {
                std.log.info("execute <path to .bdfa> [<string> | -f <input file>]", .{});
                std.log.err("Execute command must have a path to a .dfa file", .{});
                return error.IncompleteCommand;
            };

            const str = args.next() orelse {
                std.log.info("execute <path to .bdfa> [<string> | -f <input file>]", .{});
                std.log.err("Execute command expects a raw string or a file input", .{});
                return error.IncompleteCommand;
            };

            if (eql(u8, str, "-f")) {
                const contentPath = args.next() orelse {
                    std.log.info("execute <path to .bdfa> -f <input file>", .{});
                    std.log.err("Expected file path", .{});
                    return error.IncompleteCommand;
                };

                const fileData = try DFA.readFile(io, alloc, contentPath);
                defer alloc.free(fileData);

                try DFA.execute(io, alloc, path, fileData);
                return;
            }

            try DFA.execute(io, alloc, path, str);
        },
        .Join => {
            const path1 = args.next() orelse {
                std.log.err("join <path to .bdfa 1> <path to .bdfa 2> <?output>", .{});
                std.log.err("Missing path to first bdfa", .{});
                return error.IncompleteCommand;
            };

            const path2 = args.next() orelse {
                std.log.err("join <path to .bdfa 1> <path to .bdfa 2> <?output>", .{});
                std.log.err("Missing path to second bdfa", .{});
                return error.IncompleteCommand;
            };

            const name = args.next() orelse "union.bdfa";

            try DFA.join(io, alloc, path1, path2, name);
        },
        .Unknown => {
            help();
        },
    } else {
        help();
    }
}
