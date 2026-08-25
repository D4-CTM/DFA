const std = @import("std");
const DFA = @import("DFA");

const Io = std.Io;
const eql = DFA.eql;
const ArgsIter = std.process.Args.Iterator;

const Commands = enum {
    Parse,
    Print,
    Execute,
    Join,
    Translate,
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

        if (eql(u8, str, "translate")) {
            return .Translate;
        }

        return .Unknown;
    }
};

fn help() void {
    std.log.info("Comandos:", .{});
    std.log.info("parse <archivo .dfa> [<salida>]", .{});
    std.log.info("Valida la estructura del autómata y genera un archivo .bdfa.\n", .{});

    std.log.info("print <archivo .bdfa>", .{});
    std.log.info("Lee un archivo .bdfa e imprime sus datos.\n", .{});

    std.log.info("translate <archivo .bdfa> [<salida>]", .{});
    std.log.info("Lee un archivo .bdfa y lo convierte en un 'Mermaid StateDiagram'.\n", .{});

    std.log.info("execute <archivo .bdfa> <cadena>", .{});
    std.log.info("Evalúa una cadena sobre el autómata mostrando el recorrido paso a paso.\n", .{});

    std.log.info("join <archivo .bdfa 1> <archivo .bdfa 2> [<salida>] [--execute <cadena>]", .{});
    std.log.info("Realiza la operación UNIÓN entre dos autómatas y guarda el resultado en un nuevo archivo .bdfa\n", .{});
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
                std.log.info("parse <archivo .dfa> [<salida>]", .{});
                std.log.err("El comando parse necesita la ruta a un archivo .dfa", .{});
                return error.IncompleteCommand;
            };

            const bytes = try DFA.readFile(io, alloc, path);
            defer alloc.free(bytes);

            const name = args.next() orelse "out.bdfa";

            try DFA.parse(io, alloc, bytes, name);
        },
        .Print => {
            const path = args.next() orelse {
                std.log.info("print <archivo .bdfa>", .{});
                std.log.err("El comando print necesita la ruta a un archivo .bdfa", .{});
                return error.IncompleteCommand;
            };

            try DFA.print(io, alloc, path);
        },
        .Execute => {
            const path = args.next() orelse {
                std.log.info("execute <archivo .bdfa> <cadena>", .{});
                std.log.err("El comando execute necesita la ruta a un archivo .bdfa", .{});
                return error.IncompleteCommand;
            };

            const str = args.next() orelse {
                std.log.info("execute <archivo .bdfa> <cadena>", .{});
                std.log.err("El comando execute espera una cadena", .{});
                return error.IncompleteCommand;
            };

            try DFA.execute(io, alloc, path, str);
        },
        .Join => {
            const path1 = args.next() orelse {
                std.log.err("join <archivo .bdfa 1> <archivo .bdfa 2> [<salida>] [--execute <cadena>]", .{});
                std.log.err("Falta la ruta al primer archivo .bdfa", .{});
                return error.IncompleteCommand;
            };

            const path2 = args.next() orelse {
                std.log.err("join <archivo .bdfa 1> <archivo .bdfa 2> [<salida>] [--execute <cadena>]", .{});
                std.log.err("Falta la ruta al segundo archivo .bdfa", .{});
                return error.IncompleteCommand;
            };

            var outName: []const u8 = "union.bdfa";
            var execute: ?[]const u8 = null;
            const nxtArg = args.next();

            if (nxtArg) |exists| out: {
                if (eql(u8, exists, "--execute")) {
                    execute = args.next() orelse "";
                    break :out;
                }

                outName = exists;
                const next = args.next() orelse break :out;
                if (eql(u8, next, "--execute"))
                    execute = args.next() orelse "";
            }

            try DFA.join(io, alloc, path1, path2, outName, execute);
        },
        .Translate => {
            const path = args.next() orelse {
                std.log.info("translate <archivo .bdfa> [<salida>]", .{});
                std.log.err("El comando necesita la ruta a un archivo .bdfa", .{});
                return error.IncompleteCommand;
            };

            const name = args.next() orelse "diagram.mmd";

            try DFA.translate(io, alloc, path, name);
        },
        .Unknown => {
            help();
        },
    } else {
        help();
    }
}
