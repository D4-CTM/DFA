const std = @import("std");
const fileReader = @import("fileReader.zig");

const Io = std.Io;
const Allocator = std.mem.Allocator;

const eql = std.mem.eql;
const isAlphaNum = std.ascii.isAlphanumeric;
const toLower = std.ascii.toLower;
const isWhitespace = std.ascii.isWhitespace;

/// Gramar expected:
/// **Final Nodes**:
/// `LITERAL_FINAL_NODES COLON L_PARENTHESIS (NODE_NAME COMA)* NODE_NAME R_PARENTHESIS`
///
/// **Initial Node**:
/// `DASH GREATER_THAN NODE_NAME`
///
/// **Transition**:
/// `NODE_NAME DASH ALPHABET DASH GREATER_THAN NODE_NAME`
///
/// **NODE_NAME**:
/// `String`
///
/// **String**:
/// `(CHARACTER)+`
///
/// **ALPHABET**:
/// `CHARACTER`
///
/// **Character**:
/// `[a-zA-Z0-9]`
const TokenType = enum(u8) {
    STRING = 0,
    CHARACTER = 1,
    LITERAL_FINAL_NODES = 2,

    COMMENT = '#',
    L_PARENTHESIS = '(',
    R_PARENTHESIS = ')',
    COLON = ':',
    DASH = '-',
    GREATER_THAN = '>',
    COMA = ',',

    pub fn identify(char: u8) !TokenType {
        switch (char) {
            '(', ')', ':', '-', '>', ',', '#' => |token| return @enumFromInt(token),
            // Explicit illegal characters: 'ε', 'λ'
            else => if (isAlphaNum(char))
                return TokenType.CHARACTER
            else
                return error.IlegalCharacter,
        }
    }

    pub fn isKeyword(char: u8) bool {
        return switch (char) {
            '(', ')', ':', '-', '>', ',', '#' => true,
            else => false,
        };
    }
};

const Token = struct {
    tType: TokenType,
    data: ?[]u8 = null,

    pub fn print(this: Token) void {
        std.log.debug("Token: {s}", .{@tagName(this.tType)});

        if (this.data) |data| {
            std.log.debug("Data: {s}\n", .{data});
        }
    }
};

const Tokenizer = struct {
    source: []u8,
    col: usize,
    line: usize,
    pos: usize,

    pub fn init(src: []u8) Tokenizer {
        return .{ .source = src, .col = 1, .line = 1, .pos = 0 };
    }

    pub fn consume(this: *Tokenizer) !?Token {
        this.skipWhitespaces();
        if (this.pos == this.source.len) return null;

        const iPos = this.pos;
        const iLine = this.line;
        _ = &iLine;
        const iCol = this.col;
        _ = &iCol;

        while (this.pos < this.source.len) {
            if (isWhitespace(this.source[this.pos])) {
                break;
            }

            if (TokenType.isKeyword(this.source[this.pos])) {
                break;
            }

            this.movePos();
        }

        if (this.pos == iPos) {
            this.movePos();

            const tType = TokenType.identify(this.source[iPos]) catch |err| {
                std.log.err("Unexpected token [{c}] found at line {d} in column {d}", .{ this.source[iPos], iLine, iCol });
                return err;
            };
            return Token{ .tType = tType };
        }

        const data = this.source[iPos..this.pos];
        if (eql(u8, data, "FinalNodes")) {
            return Token{
                .tType = .LITERAL_FINAL_NODES,
            };
        }

        return Token{ .tType = .STRING, .data = this.source[iPos..this.pos] };
    }

    pub fn skipLine(this: *Tokenizer) void {
        while (this.pos < this.source.len) {
            const char = this.source[this.pos];
            this.movePos();

            if (char == '\n') {
                this.moveLine();
                return;
            }
        }
    }

    fn skipWhitespaces(this: *Tokenizer) void {
        while (this.pos < this.source.len) {
            const char = this.source[this.pos];

            if (isWhitespace(char)) {
                this.movePos();

                if (char == '\n') {
                    this.moveLine();
                }
                continue;
            }

            return;
        }
    }

    fn movePos(this: *Tokenizer) void {
        this.col += 1;
        this.pos += 1;
    }

    fn moveLine(this: *Tokenizer) void {
        this.line += 1;
        this.col = 1;
    }
};

pub fn verify(io: Io, alloc: Allocator, path: []const u8, name: []const u8) !void {
    std.log.debug("Name: {s}", .{name});

    const bytes = try fileReader.readFileContent(io, alloc, path);
    defer alloc.free(bytes);

    var tokenizer = Tokenizer.init(bytes);
    while (try tokenizer.consume()) |token| {
        if (token.tType == .COMMENT) tokenizer.skipLine();
        token.print();
    }
}
