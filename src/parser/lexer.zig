const std = @import("std");
const tokenizer = @import("tokenizer.zig");
const table = @import("table.zig");

const Tokenizer = tokenizer.Tokenizer;
const TokenType = tokenizer.TokenType;
const Token = tokenizer.Token;

const SymbolTable = table.SymbolTable;

const States = enum {
    FINAL_NODES,
    INITIAL_NODE,
    TRANSITION,
    IDLE,
};

fn expectToken(token: ?Token, tType: TokenType) !Token {
    if (token == null) {
        std.log.err("Invalid end of file, expected a [{s}] token", .{ @tagName(tType) });
        return error.UnexpectedToken;
    }

    if (token.?.tType != tType) {
        std.log.err("Expecting [{s}] token instead of: [{s}]", .{@tagName(tType), @tagName(token.?.tType)});
        return error.UnexpectedToken;
    }

    return token.?;
}

pub fn parseFinalNodes(tokens: *Tokenizer, st: *SymbolTable) !void {
    const token = try expectToken(try tokens.consume(), .NAME);
    if (token.data == null) {
        std.log.err("Token.NAME must contain data of set name", .{});
        return error.InvalidNullPointer;
    }

    _ = try st.nodeNames.getOrPut(token.data.?);
    
    while (try tokens.peek()) |peeked| {
        if (peeked.tType != .COMA) break;
        try tokens.skipToken();

        const name = try expectToken(try tokens.consume(), .NAME);
        if (name.data) |nodeName| {
            _ = try st.nodeNames.getOrPut(nodeName);
        } else {
            std.log.err("Token.NAME must contain data of set name", .{});
            return error.InvalidNullPointer;
        }
    }
}

// st = SymbolTable
pub fn parse(tokens: *Tokenizer, st: *SymbolTable) !void {
    var initialNodeDefined = false;
    var finalNodesDefined = false;
    _ = &initialNodeDefined;
    _ = &finalNodesDefined;

    while (try tokens.consume()) |token| switch (token.tType) {
        .DASH => {
            continue;
        },
        .LITERAL_FINAL_NODES => {
            _ = try expectToken(try tokens.consume(), .COLON);
            _ = try expectToken(try tokens.consume(), .L_PARENTHESIS);

            try parseFinalNodes(tokens, st);

            _ =try expectToken(try tokens.consume(), .R_PARENTHESIS);

            st.debugPrint();
            continue;
        },
        .NAME => {
            continue;
        },
        else => std.log.warn("Not implemented", .{}),
    };
}
