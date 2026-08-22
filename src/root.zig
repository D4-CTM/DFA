//! Collection of helper methods + data structures used 
//! through out the project
const fileReader = @import("fileReader.zig");
const tokenizer = @import("parser/tokenizer.zig");
const lexer = @import("parser/lexer.zig");
const table = @import("parser/table.zig");

const std = @import("std");

const Io = std.Io;
const Allocator = std.mem.Allocator;


pub fn parse(io: Io, alloc: Allocator, path: []const u8) !void {
    const bytes = try fileReader.readFileContent(io, alloc, path);
    defer alloc.free(bytes);

    var tokens = tokenizer.Tokenizer.init(bytes);

    var st = try table.SymbolTable.init(alloc);
    defer st.deinit();

    var dfa = try lexer.parse(&tokens, &st);
    dfa.Print();
}

