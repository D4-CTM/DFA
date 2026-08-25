//! Collection of helper methods + data structures used 
//! through out the project
const tokenizer = @import("parser/tokenizer.zig");
const lexer = @import("parser/lexer.zig");

const MemoryHelper = @import("helper/memory.zig");
const FileHelper = @import("helper/files.zig");
const FDFA = @import("parser/FormalDFA.zig");
const BDFA = @import("runner/BinaryDFA.zig");

const std = @import("std");

const Io = std.Io;
const JoinDFA = BDFA.JoinDFA;
const BinaryDFA = BDFA.BinaryDFA;
const Allocator = std.mem.Allocator;

pub const eql = MemoryHelper.cmp;
pub const readFile = FileHelper.readFileContent;

pub fn parse(io: Io, alloc: Allocator, source: []u8, name: []const u8) !void {
    var tokens = tokenizer.Tokenizer.init(source);

    var st = try FDFA.FormalDFA.init(alloc);
    defer st.deinit();

    try lexer.parse(&tokens, &st);

    try st.validate();

    var out = try FileHelper.createFile(io, name);
    defer out.close(io);

    var wb: [1024 * 1024]u8 = undefined;
    _ = &wb;
    var writer = out.writerStreaming(io, &wb);

    try st.writeTo(&writer.interface);
}

pub fn join(io: Io, alloc: Allocator, path1: []const u8, path2: []const u8, name: []const u8, exec: ?[]const u8) !void {
    var bdfa1 = try BinaryDFA.readFrom(alloc, io, path1);
    defer bdfa1.deinit();

    var bdfa2 = try BinaryDFA.readFrom(alloc, io, path2);
    defer bdfa2.deinit();

    var joined = try JoinDFA(alloc, &bdfa1, &bdfa2);
    defer joined.deinit();

    var out = try FileHelper.createFile(io, name);
    defer out.close(io);

    var wb: [1024 * 1024]u8 = undefined;
    _ = &wb;
    var writer = out.writerStreaming(io, &wb);

    std.log.info("== Automata union creado ==", .{});
    try joined.print();
    try joined.writeTo(&writer.interface);

    if (exec) |str| {
        std.log.info("=== Ejecutando Automata #1 [{s}] ===", .{path1});
        std.log.info("La cadena ha sido {s} por el automata #1\n", .{if (try bdfa1.execute(str)) "aceptada" else "rechazada"});

        std.log.info("=== Ejecutando Automata #2 [{s}] ===", .{path2});
        std.log.info("La cadena ha sido {s} por el automata #2\n", .{if (try bdfa2.execute(str)) "aceptada" else "rechazada"});

        std.log.info("=== Ejecutando Automata Union [{s}] ===", .{name});
        std.log.info("La cadena ha sido {s} por el automata union\n", .{if (try joined.execute(str)) "aceptada" else "rechazada"});
    }
}

pub fn execute(io: Io, alloc: Allocator, path: []const u8, str: []const u8) !void {
    var bdfa = try BDFA.BinaryDFA.readFrom(alloc, io, path);
    defer bdfa.deinit();

    if (try bdfa.execute(str)) {
        std.log.info("Cadena aceptada por el autómata.", .{});
    } else {
        std.log.warn("Cadena rechazada por el autómata.", .{});
    }
}

pub fn translate(io: Io, alloc: Allocator, path: []const u8, out: []const u8) !void {
    var bdfa = try BDFA.BinaryDFA.readFrom(alloc, io, path);
    defer bdfa.deinit();

    var file = try FileHelper.createFile(io, out);
    defer file.close(io);
    var wb: [1024 * 1024]u8 = undefined;
    _ = &wb;
    var writer = file.writerStreaming(io, &wb);

    try bdfa.mermaid(&writer.interface);
}

pub fn print(io: Io, alloc: Allocator, path: []const u8) !void {
    var bdfa = try BDFA.BinaryDFA.readFrom(alloc, io, path);
    defer bdfa.deinit();

    try bdfa.print();
}
