const std = @import("std");
const FileHelper = @import("../helper/files.zig");
const MemoryHelper = @import("../helper/memory.zig");

const fmtAlloc = std.fmt.allocPrint;
const Allocator = std.mem.Allocator;
const eql = MemoryHelper.cmp;
const Io = std.Io;

fn writeRepeat(w: *std.Io.Writer, byte: u8, count: usize) !void {
    for (0..count) |_| try w.writeByte(byte);
}

fn indexOf(comptime T: type, list: []T, item: T) ?usize {
    for (list, 0..) |c, idx| if (item == c) return idx;

    return null;
}

pub fn JoinDFA(alloc: Allocator, a: *BinaryDFA, b: *BinaryDFA) !BinaryDFA {
    var alphabetMismatch = false;

    for (a.alphabet) |symbol| {
        if (indexOf(u8, b.alphabet, symbol) == null) {
            std.log.err("El símbolo '{c}' del autómata 1 no existe en el alfabeto del autómata 2", .{symbol});
            alphabetMismatch = true;
        }
    }

    for (b.alphabet) |symbol| {
        if (indexOf(u8, a.alphabet, symbol) == null) {
            std.log.err("El símbolo '{c}' del autómata 2 no existe en el alfabeto del autómata 1", .{symbol});
            alphabetMismatch = true;
        }
    }

    if (alphabetMismatch) {
        std.log.err("Los autómatas deben compartir exactamente el mismo alfabeto", .{});
        return error.AlphabetMissmatch;
    }

    const alph = try alloc.dupe(u8, a.alphabet);

    var nodeNames = try alloc.alloc([]u8, a.nodeNames.len * b.nodeNames.len);
    errdefer alloc.free(nodeNames);
    var initialNode: ?usize = null;

    const aFNLen = if (a.finalNodes) |afn| afn.len else 0;
    const bFNLen = if (b.finalNodes) |bfn| bfn.len else 0;

    const fNodesLen = (aFNLen * b.nodeNames.len) + (bFNLen * a.nodeNames.len) - (aFNLen * bFNLen);
    var fNodes = try alloc.alloc(usize, fNodesLen);
    errdefer alloc.free(fNodes);

    var idx: usize = 0;
    var fIdx: usize = 0;

    const transitionLen = nodeNames.len * alph.len;
    const transitions = try alloc.alloc(usize, transitionLen);
    errdefer alloc.free(transitions);
    var tIdx: usize = 0;

    for (a.nodeNames, 0..) |aNodes, aIdx| {
        const isAFNode = if (a.finalNodes) |aFNodes| indexOf(usize, aFNodes, aIdx) != null else false;
        for (b.nodeNames, 0..) |bNodes, bIdx| {
            if (aIdx == a.initialNode and bIdx == b.initialNode) initialNode = idx;
            const isBFNode = if (b.finalNodes) |bFNodes| indexOf(usize, bFNodes, bIdx) != null else false;

            nodeNames[idx] = fmtAlloc(alloc, "({s},{s})", .{ aNodes, bNodes }) catch |err| {
                for (0..idx) |i| {
                    alloc.free(nodeNames[i]);
                }
                return err;
            };

            for (alph) |alphE| {
                std.log.debug("Creando transición para el símbolo [{c}] desde el nodo [{s}]", .{ alphE, nodeNames[idx] });
                const aTrans = try a.getTransation(aIdx, alphE);
                const bTrans = try b.getTransation(bIdx, alphE);

                const nodeIdx = (aTrans * b.nodeNames.len) + bTrans;
                transitions[tIdx] = nodeIdx;
                tIdx += 1;
            }

            if (isAFNode or isBFNode) {
                fNodes[fIdx] = idx;
                fIdx += 1;
            }
            idx += 1;
        }
    }
    errdefer for (0..nodeNames.len) |i| alloc.free(nodeNames[i]);
    if (initialNode == null) unreachable;
    if (fIdx < fNodes.len) {
        std.log.warn("El conjunto de estados finales no se llenó completamente", .{});
        unreachable;
    }

    const bdfa: BinaryDFA = .{
        .alloc = alloc,
        .alphabet = alph,
        .nodeNames = nodeNames,
        .initialNode = initialNode.?,
        .finalNodes = fNodes,
        .transitions = transitions,
    };
    return bdfa;
}

pub const BinaryDFA = struct {
    alloc: Allocator,

    nodeNames: [][]u8,
    alphabet: []u8,
    initialNode: usize,
    finalNodes: ?[]usize,
    transitions: []usize,

    /// File format
    /// 1. NodeNames : usize -> [usize -> []u8]
    /// 2. Alphabet : usize -> [u8]
    /// 3. InitialNode : usize
    /// 4. FinalNode : bool (-> usize -> [usize])
    /// 5. transitions : [usize]
    ///
    /// The `[usize -> []u8]` is used for storing strings.
    /// Transitions are saved directly cause the nodeNames.len and
    /// alphabet.len are the rows and columns, respectively.
    pub fn writeTo(this: *BinaryDFA, w: *std.Io.Writer) !void {
        try w.writeSliceEndian(u8, "BDFA", .big);

        try w.writeInt(usize, this.nodeNames.len, .little);
        for (this.nodeNames) |node| {
            try w.writeInt(usize, node.len, .little);
            try w.writeSliceEndian(u8, node, .little);
        }

        try w.writeInt(usize, this.alphabet.len, .little);
        try w.writeSliceEndian(u8, this.alphabet, .little);

        try w.writeInt(usize, this.initialNode, .little);

        if (this.finalNodes) |fNodes| {
            try w.writeInt(u8, @intFromBool(true), .little);
            try w.writeInt(usize, fNodes.len, .little);
            try w.writeSliceEndian(usize, fNodes, .little);
        } else {
            std.log.warn("El autómata no tiene ningún estado de aceptación definido", .{});
            try w.writeInt(u8, @intFromBool(false), .little);
        }

        try w.writeSliceEndian(usize, this.transitions, .little);

        try w.flush();
    }

    pub fn readFrom(alloc: Allocator, io: Io, path: []const u8) !BinaryDFA {
        var file = FileHelper.openFile(io, path) catch |err| {
            std.log.err("Incapaz de abrir el archivo: {s}", .{path});
            return err;
        };
        defer file.close(io);

        var buffer: [1024]u8 = undefined;
        var reader = file.readerStreaming(io, &buffer);
        var r = &reader.interface;

        var magic: [4]u8 = undefined;
        try r.readSliceEndian(u8, &magic, .big);
        if (!eql(u8, &magic, "BDFA")) {
            std.log.err("El archivo [{s}] no es un bdfa valido", .{path});
            return error.IncorrectFileFormat;
        }

        const nodesLen = try r.takeInt(usize, .little);
        var nodeNames = try alloc.alloc([]u8, nodesLen);
        for (0..nodesLen) |idx| {
            const nameLen = try r.takeInt(usize, .little);
            nodeNames[idx] = try r.readSliceEndianAlloc(alloc, u8, nameLen, .little);
        }

        const alphabetLen = try r.takeInt(usize, .little);
        const alphs = try r.readSliceEndianAlloc(alloc, u8, alphabetLen, .little);

        const initialNode = try r.takeInt(usize, .little);

        const existsFinalNodes = try r.takeInt(u8, .little);
        var finalNodes: ?[]usize = null;
        if (existsFinalNodes == @intFromBool(true)) {
            const fNodesLen = try r.takeInt(usize, .little);
            finalNodes = try r.readSliceEndianAlloc(alloc, usize, fNodesLen, .little);
        }

        const transitionsLen = nodesLen * alphabetLen;
        const transitions = try r.readSliceEndianAlloc(alloc, usize, transitionsLen, .little);

        return .{
            .alloc = alloc,
            .nodeNames = nodeNames,
            .alphabet = alphs,
            .initialNode = initialNode,
            .finalNodes = finalNodes,
            .transitions = transitions,
        };
    }

    pub fn mermaid(this: *BinaryDFA, w: *std.Io.Writer) !void {
        try w.print("%% Diagram autogenerated from a .bdfa\n", .{});
        try w.print("stateDiagram-v2\n\tdirection LR\n\n", .{});

        try w.print("%% Aliasing the nodes to avoid invalid names\n", .{});
        for (this.nodeNames, 0..) |node, idx| {
            try w.print("\tstate \"{s}\" as q{d}\n", .{ node, idx });
        }

        try w.print("\n\t[*] --> q{d}\n", .{this.initialNode});

        for (0..this.nodeNames.len) |nIdx| {
            const offset = nIdx * this.alphabet.len;
            for (this.alphabet, 0..) |alph, aIdx| {
                const tNode = this.transitions[offset + aIdx];
                try w.print("\tq{d} --> q{d} : {c}\n", .{ nIdx, tNode, alph });
            }
        }

        if (this.finalNodes) |fNodes| {
            try w.print("\n\tclassDef finalState fill:#fff,stroke:#000,stroke-width:2px,stroke-dasharray: 5;\n", .{});
            for (fNodes) |fNode| {
                try w.print("\tclass q{d} finalState\n", .{fNode});
            }
        }

        try w.flush();
    }

    pub fn getTransation(this: *BinaryDFA, row: usize, data: u8) !usize {
        const alph = this.alphabet;

        const col = indexOf(u8, alph, data) orelse return error.InvalidAlphabetItem;

        return this.transitions[(row * alph.len) + col];
    }

    pub fn execute(this: *BinaryDFA, input: []const u8) !bool {
        const alph = this.alphabet;
        const fNodes = this.finalNodes orelse {
            std.log.warn("El autómata no tiene estados de aceptación definidos.", .{});
            return false;
        };

        var curNode = this.initialNode;
        const initialNode = this.nodeNames[curNode];
        std.log.info("=== Iniciando ejecucion ===", .{});

        std.log.info("Inicio en: {s}", .{this.nodeNames[curNode]});
        std.log.info("δ'({s}, ε) = {s}\n", .{initialNode, initialNode});
        for (input, 0..) |char, idx| {
            const alphIdx = indexOf(u8, alph, char) orelse {
                std.log.err("La cadena contiene un símbolo inválido [{c}] en la posición: {d}", .{ char, idx });
                return error.InvalidInput;
            };

            const prevNode = curNode;
            curNode = this.transitions[(curNode * alph.len) + alphIdx];

            std.log.info("{s} -[{c}]-> {s}", .{ this.nodeNames[prevNode], char, this.nodeNames[curNode] });
            if (idx == 0) {
                std.log.info("δ'({s}, {c}) = δ(δ'({s}, ε), {c}) = δ({s}, {c}) = {s}\n", .{initialNode, char, initialNode, char, initialNode, char,this.nodeNames[curNode]});
            } else {
                const inSlice = input[0..(idx+1)];
                const prevSlice = input[0..(idx)];
                std.log.info("δ'({s}, {s}) = δ(δ'({s}, {s}), {c}) = δ({s}, {c}) = {s}\n", .{ initialNode, inSlice, initialNode, prevSlice, char, this.nodeNames[prevNode], char,this.nodeNames[curNode]});
            }
        }

        const accepted = indexOf(usize, fNodes, curNode) != null;
        std.log.info("Estado final alcanzado: {s} ({s})", .{
            this.nodeNames[curNode],
            if (accepted) "estado de aceptación" else "estado de NO aceptación",
        });

        return accepted;
    }

    pub fn print(this: *BinaryDFA) !void {
        // Column width = longest state name (manual search)
        var width: usize = 0;
        for (this.nodeNames) |node| {
            if (node.len > width) width = node.len;
        }

        // Reusable line buffer, sized for the longest possible line:
        // the component summaries or a transition table row.
        var lineLen: usize = 25; // "Estados de aceptación: [" is the longest prefix
        for (this.nodeNames) |node| {
            lineLen += node.len + 2; // name + ", "
        }

        const alphLen = 11 + (3 * this.alphabet.len); // "Alfabeto: [...]"
        if (alphLen > lineLen) lineLen = alphLen;

        const rowLen = 3 + width + (this.alphabet.len * (3 + width));
        if (rowLen > lineLen) lineLen = rowLen;

        const buf = try this.alloc.alloc(u8, lineLen);
        defer this.alloc.free(buf);

        var lw = std.Io.Writer.fixed(buf);

        // Component summary (names, not indices)
        try lw.writeAll("Nodos: [");
        for (this.nodeNames, 0..) |node, idx| {
            if (idx > 0) try lw.writeAll(", ");
            try lw.writeAll(node);
        }
        try lw.writeAll("]");
        std.log.info("{s}", .{lw.buffered()});

        lw = std.Io.Writer.fixed(buf);
        try lw.writeAll("Alfabeto: [");
        for (this.alphabet, 0..) |symbol, idx| {
            if (idx > 0) try lw.writeAll(", ");
            try lw.writeByte(symbol);
        }
        try lw.writeAll("]");
        std.log.info("{s}", .{lw.buffered()});

        std.log.info("Estado inicial: {s}", .{this.nodeNames[this.initialNode]});

        if (this.finalNodes) |fNodes| {
            lw = std.Io.Writer.fixed(buf);
            try lw.writeAll("Estados de aceptación: [");
            for (fNodes, 0..) |fNode, idx| {
                if (idx > 0) try lw.writeAll(", ");
                try lw.writeAll(this.nodeNames[fNode]);
            }
            try lw.writeAll("]");
            std.log.info("{s}", .{lw.buffered()});
        } else {
            std.log.info("Estados de aceptación: ninguno", .{});
        }

        std.log.info("Transiciones:", .{});

        // Header: one column per alphabet symbol
        lw = std.Io.Writer.fixed(buf);
        try writeRepeat(&lw, ' ', 3 + width);
        for (this.alphabet) |symbol| {
            try lw.writeAll(" | ");
            try lw.writeByte(symbol);
            try writeRepeat(&lw, ' ', width - 1);
        }
        std.log.info("{s}", .{lw.buffered()});

        // Divider
        lw = std.Io.Writer.fixed(buf);
        try writeRepeat(&lw, '-', 3 + width);
        for (0..this.alphabet.len) |_| {
            try lw.writeAll("-+");
            try writeRepeat(&lw, '-', width + 1);
        }
        std.log.info("{s}", .{lw.buffered()});

        // One row per state: "->" marks the initial state, "*" accepting ones
        for (this.nodeNames, 0..) |name, nIdx| {
            lw = std.Io.Writer.fixed(buf);

            try lw.writeAll(if (nIdx == this.initialNode) "->" else "  ");

            const isFinal = if (this.finalNodes) |fNodes|
                indexOf(usize, fNodes, nIdx) != null
            else
                false;
            try lw.writeByte(if (isFinal) '*' else ' ');

            try lw.writeAll(name);
            try writeRepeat(&lw, ' ', width - name.len);

            const offset = nIdx * this.alphabet.len;
            for (0..this.alphabet.len) |aIdx| {
                const dest = this.nodeNames[this.transitions[offset + aIdx]];
                try lw.writeAll(" | ");
                try lw.writeAll(dest);
                try writeRepeat(&lw, ' ', width - dest.len);
            }

            std.log.info("{s}", .{lw.buffered()});
        }
    }

    pub fn deinit(this: *BinaryDFA) void {
        for (this.nodeNames) |str| {
            this.alloc.free(str);
        }
        this.alloc.free(this.nodeNames);
        this.alloc.free(this.alphabet);

        if (this.finalNodes) |fNodes| {
            this.alloc.free(fNodes);
        }
        this.finalNodes = null;

        this.alloc.free(this.transitions);
    }
};
