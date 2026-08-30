const std = @import("std");
const tokenizer = @import("tokenizer.zig");
const FDFA = @import("FormalDFA.zig");

const Tokenizer = tokenizer.Tokenizer;
const TokenType = tokenizer.TokenType;
const Token = tokenizer.Token;

const FormalDFA = FDFA.FormalDFA;

fn expectToken(tokens: *Tokenizer, tType: TokenType) !Token {
    const oldPos = tokens.pos;
    const token = try tokens.consume();
    if (token == null) {
        std.log.err("Fin de archivo inesperado, se esperaba un token [{s}] ({d}:{d})", .{ @tagName(tType), oldPos.line, oldPos.col });
        return error.UnexpectedToken;
    }

    var tkn = token.?;
    if (tkn.tType != tType) {
        if (tkn.isReserved()) {
            std.log.err("Uso invalido de simbolo reservado [{s}] en: ({d}:{d}).", .{ tkn.getToken(), oldPos.line, oldPos.col });
        } else {
            std.log.err("Se esperaba el token [{s}] en lugar de: [{s}] ({d}:{d})", .{ @tagName(tType), @tagName(tkn.tType), oldPos.line, oldPos.col });
        }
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
    const token = try expectToken(tokens, .NAME);
    _ = try expectTokenData(token);

    _ = try st.getOrPutFinalNode(token.data.?);

    while (try tokens.peek()) |peeked| {
        if (peeked.tType != .COMA) break;
        try tokens.skipToken();

        const name = try expectToken(tokens, .NAME);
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
            _ = try expectToken(tokens, .GREATER_THAN);

            const name = try expectToken(tokens, .NAME);
            st.initialNode = try st.getOrPutNode(try expectTokenData(name));
        },
        .LITERAL_FINAL_NODES => {
            if (st.finalNodes.len > 0) {
                std.log.err("Los estados finales ya fueron definidos.", .{});
                return error.MultipleFinalNodeDefinitions;
            }
            _ = try expectToken(tokens, .COLON);
            _ = try expectToken(tokens, .L_PARENTHESIS);

            try parseFinalNodes(tokens, st);

            _ = try expectToken(tokens, .R_PARENTHESIS);
        },
        .NAME => {
            const nodeA = try st.getOrPutNode(try expectTokenData(token));

            _ = try expectToken(tokens, .DASH);

            const alph = try expectToken(tokens, .NAME);
            const data = try expectTokenData(alph);
            if (data.len > 1) {
                std.log.err("Símbolo de alfabeto inválido [{s}], se esperaba un solo carácter.", .{data});
                return error.InvalidAlphabet;
            }

            const alphPos = try st.getOrPutAlph(data[0]);

            _ = try expectToken(tokens, .DASH);
            _ = try expectToken(tokens, .GREATER_THAN);

            const node = try expectToken(tokens, .NAME);
            const nodeB = try st.getOrPutNode(try expectTokenData(node));

            try st.addTransition(nodeA, nodeB, alphPos);
        },
        else => {
            std.log.err("Token inválido. Se esperaba:", .{});
            std.log.err("\t* \"FinalNodes: ([NodeLabel])\"", .{});
            std.log.err("\t* \"-> [InitialNode]\"", .{});
            std.log.err("\t* \"[NodeLabel] - [AlphabetItem] -> [NodeLabel]\"", .{});
            return error.InvalidToken;
        },
    };
}
