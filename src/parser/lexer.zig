const std = @import("std");
const tokenizer = @import("tokenizer.zig");
const FDFA = @import("FormalDFA.zig");

const Tokenizer = tokenizer.Tokenizer;
const TokenType = tokenizer.TokenType;
const Token = tokenizer.Token;

const FormalDFA = FDFA.FormalDFA;

fn expectToken(token: ?Token, tType: TokenType) !Token {
    if (token == null) {
        std.log.err("Fin de archivo inesperado, se esperaba un token [{s}]", .{@tagName(tType)});
        return error.UnexpectedToken;
    }

    if (token.?.tType != tType) {
        std.log.err("Se esperaba el token [{s}] en lugar de: [{s}]", .{ @tagName(tType), @tagName(token.?.tType) });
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
        std.log.err("El token NAME debe contener el nombre de un estado", .{});
        return error.InvalidNullPointer;
    }
}

pub fn parseFinalNodes(tokens: *Tokenizer, st: *FormalDFA) !void {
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

pub fn parse(tokens: *Tokenizer, st: *FormalDFA) !void {
    while (try tokens.consume()) |token| switch (token.tType) {
        .DASH => {
            if (st.initialNode != null) {
                std.log.err("Ya existe un estado inicial definido, no puede haber otro.", .{});
                return error.MultipleInitialNodes;
            }
            _ = try expectToken(try tokens.consume(), .GREATER_THAN);

            const name = try expectToken(try tokens.consume(), .NAME);
            st.initialNode = try st.getOrPutNode(try expectTokenData(name));
        },
        .LITERAL_FINAL_NODES => {
            if (st.finalNodes.len > 0) {
                std.log.err("Los estados finales ya fueron definidos.", .{});
                return error.MultipleFinalNodeDefinitions;
            }
            _ = try expectToken(try tokens.consume(), .COLON);
            _ = try expectToken(try tokens.consume(), .L_PARENTHESIS);

            try parseFinalNodes(tokens, st);

            _ = try expectToken(try tokens.consume(), .R_PARENTHESIS);
        },
        .NAME => {
            const nodeA = try st.getOrPutNode(try expectTokenData(token));

            _ = try expectToken(try tokens.consume(), .DASH);

            const alph = try expectToken(try tokens.consume(), .NAME);
            const data = try expectTokenData(alph);
            if (data.len > 1) {
                std.log.err("Símbolo de alfabeto inválido [{s}], se esperaba un solo carácter.", .{data});
                return error.InvalidAlphabet;
            }

            const alphPos = try st.getOrPutAlph(data[0]);

            _ = try expectToken(try tokens.consume(), .DASH);
            _ = try expectToken(try tokens.consume(), .GREATER_THAN);

            const node = try expectToken(try tokens.consume(), .NAME);
            const nodeB = try st.getOrPutNode(try expectTokenData(node));

            try st.addTransition(nodeA, nodeB, alphPos);
        },
        else => {
            std.log.err("Token inválido. Se esperaba:", .{});
            std.log.err("\t\"FinalNodes: ([NodeLabel])\"", .{});
            std.log.err("\t\"-> [InitialNode]\"", .{});
            std.log.err("\t\"[NodeLabel] - [AlphabetItem] -> [NodeLabel]\"", .{});
            return error.InvalidToken;
        },
    };
}
