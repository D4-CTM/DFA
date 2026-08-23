//! Collection of helper methods + data structures used 
//! through out the project
const fileHelper = @import("fileHelper.zig");
const tokenizer = @import("parser/tokenizer.zig");
const lexer = @import("parser/lexer.zig");
const FDFA = @import("parser/FormalDFA.zig");
const BDFA = @import("runner/BinaryDFA.zig");

const std = @import("std");

const Io = std.Io;
const Allocator = std.mem.Allocator;

pub fn parse(io: Io, alloc: Allocator, path: []const u8, name: []const u8) !void {
    const bytes = try fileHelper.readFileContent(io, alloc, path);
    defer alloc.free(bytes);

    var tokens = tokenizer.Tokenizer.init(bytes);

    var st = try FDFA.FormalDFA.init(alloc);
    defer st.deinit();

    try lexer.parse(&tokens, &st);

    var out = try fileHelper.createFile(io, name);
    defer out.close(io);

    var wb: [2 * 1024 * 1024]u8 = undefined;
    _ = &wb;
    var writer = out.writerStreaming(io, &wb);

    try st.print();
    try st.writeTo(&writer.interface);
}

pub fn print(io: Io, alloc: Allocator, path: []const u8) !void {
    var bdfa = try BDFA.BinaryDFA.readFrom(alloc, io, path);
    defer bdfa.deinit();

    try bdfa.print();
}
