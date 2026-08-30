const std = @import("std");
const MemoryHelper = @import("../helper/memory.zig");

const cmp = MemoryHelper.cmp;
const isAlphaNum = std.ascii.isAlphanumeric;
const isWhitespace = std.ascii.isWhitespace;

pub const TokenType = enum(u8) {
    NAME = 0,
    LITERAL_FINAL_NODES = 2,

    COMMENT = '#',
    L_PARENTHESIS = '(',
    R_PARENTHESIS = ')',
    COLON = ':',
    DASH = '-',
    GREATER_THAN = '>',
    COMA = ',',

    pub fn identify(char: u8) TokenType {
        switch (char) {
            '(', ')', ':', '-', '>', ',', '#' => |token| return @enumFromInt(token),
            // Explicit illegal characters: 'ε', 'λ'
            else => return TokenType.NAME
        }
    }

    pub fn isKeyword(char: u8) bool {
        return switch (char) {
            '(', ')', ':', '-', '>', ',', '#' => true,
            else => false,
        };
    }
};

pub const Token = struct {
    tType: TokenType,
    data: ?[]u8 = null,

    pub fn isReserved(this: *Token) bool {
        return switch (this.tType) {
            .COMMENT, .L_PARENTHESIS, .R_PARENTHESIS, .COLON, .DASH, .GREATER_THAN, .COMA => true,
            else => false,
        };
    }

    pub fn getToken(this: *Token) []const u8 {
        return switch (this.tType) {
            .COMMENT => "#",
            .L_PARENTHESIS => "(",
            .R_PARENTHESIS => ")",
            .COLON => ":",
            .DASH => "-",
            .GREATER_THAN => ">",
            .COMA => ",",
            else => this.data.?,
        };
    }

    pub fn print(this: Token) void {
        std.log.debug("Token: {s}", .{@tagName(this.tType)});

        if (this.data) |data| {
            std.log.debug("Datos: {s}\n", .{data});
        }
    }
};

const Position = struct {
    col: usize = 1,
    line: usize = 1,
    pos: usize = 0,

    fn movePos(this: *Position) void {
        this.col += 1;
        this.pos += 1;
    }

    fn moveLine(this: *Position) void {
        this.line += 1;
        this.col = 1;
    }
};

pub const Tokenizer = struct {
    source: []u8,

    pos: Position = .{
        .col = 1,
        .line = 1,
        .pos = 0,
    },

    pub fn init(src: []u8) Tokenizer {
        return .{ .source = src };
    }

    pub fn consume(this: *Tokenizer) !?Token {
        const token = try this.getNextToken(true);
        if (token) |t| {
            if (t.tType == .COMMENT) {
                this.skipLine();
                return this.consume();
            }
        }
        return token;
    }

    pub fn peek(this: *Tokenizer) !?Token {
        const token = try this.getNextToken(false);
        if (token) |t| {
            if (t.tType == .COMMENT) {
                this.skipLine();
                return this.peek();
            }
        }
        return token;
    }

    pub fn skipToken(this: *Tokenizer) !void {
        _ = try this.consume();
    }

    fn getNextToken(this: *Tokenizer, isConsume: bool) !?Token {
        this.skipWhitespaces();
        if (this.pos.pos == this.source.len) return null;

        const iPos = this.pos;
        var cPos = this.pos;

        defer {
            if (isConsume) {
                this.pos = cPos;
            }
        }

        while (cPos.pos < this.source.len) {
            const char = this.source[cPos.pos];
            if (isWhitespace(char))
                break;

            if (TokenType.isKeyword(char))
                break;

            if (!isAlphaNum(char)) {
                std.log.err("Símbolo inesperado [{c}] en la línea {d}, columna {d}", .{ this.source[cPos.pos], cPos.line, cPos.col });
                return error.IllegalCharacter;
            }

            cPos.movePos();
        }

        if (cPos.pos == iPos.pos) {
            cPos.movePos();

            const tType = TokenType.identify(this.source[iPos.pos]);
            return Token{ .tType = tType };
        }

        const data = this.source[iPos.pos..cPos.pos];
        if (cmp(u8, data, "FinalNodes")) {
            return Token{
                .tType = .LITERAL_FINAL_NODES,
            };
        }

        return Token{ .tType = .NAME, .data = this.source[iPos.pos..cPos.pos] };
    }

    fn skipLine(this: *Tokenizer) void {
        while (this.pos.pos < this.source.len) {
            const char = this.source[this.pos.pos];
            this.pos.movePos();

            if (char == '\n') {
                this.pos.moveLine();
                return;
            }
        }
    }

    fn skipWhitespaces(this: *Tokenizer) void {
        while (this.pos.pos < this.source.len) {
            const char = this.source[this.pos.pos];

            if (isWhitespace(char)) {
                this.pos.movePos();

                if (char == '\n') {
                    this.pos.moveLine();
                }
                continue;
            }

            return;
        }
    }
};
