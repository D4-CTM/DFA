const std = @import("std");
const tokenizer = @import("tokenizer.zig");
const table = @import("table.zig");
const dfa = @import("../DFA.zig");

const Tokenizer = tokenizer.Tokenizer;
const TokenType = tokenizer.TokenType;
const Token = tokenizer.Token;
const FDfa = dfa.FormalDFA;

const SymbolTable = table.SymbolTable;

fn expectToken(token: ?Token, tType: TokenType) !Token {
    if (token == null) {
        std.log.err("Invalid end of file, expected a [{s}] token", .{@tagName(tType)});
        return error.UnexpectedToken;
    }

    if (token.?.tType != tType) {
        std.log.err("Expecting [{s}] token instead of: [{s}]", .{ @tagName(tType), @tagName(token.?.tType) });
        return error.UnexpectedToken;
    }

    return token.?;
}

pub fn expectTokenData(token: Token) ![]u8 {
    if (token.tType != .NAME)
        return error.OnlyNameTokensCanHaveData;

    if (token.data) |data| {
        return data;
    } else {
        std.log.err("Token.NAME must contain data of set name", .{});
        return error.InvalidNullPointer;
    }
}

pub fn parseFinalNodes(tokens: *Tokenizer, st: *SymbolTable) !void {
    const token = try expectToken(try tokens.consume(), .NAME);
    _ = try expectTokenData(token);

    _ = try st.getOrPutFinalNode(token.data.?);

    while (try tokens.peek()) |peeked| {
        if (peeked.tType != .COMA) break;
        try tokens.skipToken();

        const name = try expectToken(try tokens.consume(), .NAME);
        _ = try st.getOrPutFinalNode(try expectTokenData(name));
    }
}

pub fn parse(tokens: *Tokenizer, st: *SymbolTable) !FDfa {
    var fdfa: FDfa = .{};

    while (try tokens.consume()) |token| switch (token.tType) {
        .DASH => {
            if (fdfa.initialNode) |_| {
                std.log.err("An initial node is already defined, there cannot be multple nodes.", .{});
                return error.MultipleInitialNodes;
            }
            _ = try expectToken(try tokens.consume(), .GREATER_THAN);

            const name = try expectToken(try tokens.consume(), .NAME);
            fdfa.initialNode = try st.getOrPutNode(try expectTokenData(name));
        },
        .LITERAL_FINAL_NODES => {
            if (fdfa.finalNodes) |_| {
                std.log.err("Final nodes where already defined.", .{});
                return error.MultipleInitialNodes;
            }
            _ = try expectToken(try tokens.consume(), .COLON);
            _ = try expectToken(try tokens.consume(), .L_PARENTHESIS);

            try parseFinalNodes(tokens, st);

            _ = try expectToken(try tokens.consume(), .R_PARENTHESIS);
        },
        .NAME => {
            _ = try st.getOrPutNode(try expectTokenData(token));

            _ = try expectToken(try tokens.consume(), .DASH);

            const alph = try expectToken(try tokens.consume(), .NAME);
            const data = try expectTokenData(alph);
            if (data.len > 1) {
                std.log.err("Invalid alphabet item [{s}], expected a single char item.", .{data});
                return error.InvalidAlphabet;
            }

            _ = try st.getOrPutAlph(data[0]);

            _ = try expectToken(try tokens.consume(), .DASH);
            _ = try expectToken(try tokens.consume(), .GREATER_THAN);

            const node = try expectToken(try tokens.consume(), .NAME);
            _ = try st.getOrPutNode(try expectTokenData(node));
        },
        else => {
            std.log.err("Invalid token. Expected:", .{});
            std.log.err("\t\"FinalNodes: ([NodeLabel])\"", .{});
            std.log.err("\t\"-> [InitialNode]\"", .{});
            std.log.err("\t\"[NodeLabel] - [AlphabetItem] -> [NodeLabel]\"", .{});
            return error.InvalidToken;
        },
    };

    fdfa.nodes = st.sliceNodes();
    fdfa.alphabet = st.sliceAlph();
    fdfa.finalNodes = st.sliceFinalNodes();

    return fdfa;
}
