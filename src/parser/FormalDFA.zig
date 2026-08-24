//! Table of symbols implementation
const std = @import("std");
const BDFA = @import("../runner/BinaryDFA.zig");
const ArrayList = @import("../structures/ArrayList.zig");
const MemoryHelper = @import("../helper/memory.zig");

const copyBackwards = MemoryHelper.copyBackwards;

const Allocator = std.mem.Allocator;
const BinaryDFA = BDFA.BinaryDFA;

const CharArray = ArrayList.ArrayList(u8);
const StringArray = ArrayList.ArrayList([]u8);
const NumericArray = ArrayList.ArrayList(usize);

const TransitionTable = struct {
    pub const EMPTY: usize = std.math.maxInt(usize);

    alloc: Allocator,

    data: []usize,
    itemCount: usize = 0,

    rows: usize = 0,
    cols: usize = 0,

    pub fn init(alloc: Allocator, capacity: usize) !TransitionTable {
        const data = try alloc.alloc(usize, capacity);
        errdefer alloc.free(data);

        for (data) |*cell| cell.* = EMPTY;

        return .{ .alloc = alloc, .data = data };
    }

    pub fn addRow(this: *TransitionTable) !void {
        this.data = try this.alloc.realloc(this.data, ((this.rows + 1) * this.cols));

        const newRowStart = this.rows * this.cols;
        for (this.data[newRowStart..]) |*cell| cell.* = EMPTY;

        this.rows += 1;
        std.log.debug("Capacidad de datos: {d}", .{ this.data.len });
    }

    pub fn addCol(this: *TransitionTable) !void {
        const newCols = this.cols + 1;
        this.data = try this.alloc.realloc(this.data, (this.rows * newCols));

        const cols = this.cols;
        for (0..this.rows) |row| {
            const targetRow = (this.rows-1) - row;

            const oldPos = targetRow * cols;
            const newPos = targetRow * newCols;

            copyBackwards(usize, this.data[newPos..(newPos + cols)], this.data[oldPos..(oldPos + cols)]);

            this.data[newPos + cols] = EMPTY;
        }

        this.cols += 1;
        std.log.debug("Capacidad de datos: {d}", .{ this.data.len });
    }

    pub fn tableCapcity(this: *TransitionTable) usize {
        return this.cols * this.rows;
    }

    pub fn addTransition(this: *TransitionTable, row: usize, col: usize, data: usize) !void {
        std.log.debug("Transición: fila {d}, columna {d}, destino {d}", .{row, col, data});
        if (row >= this.rows) {
            std.log.err("Fila inválida [{d}]. Filas actuales: {d}", .{row, this.rows});
            return error.InvalidRow;
        }

        if (col >= this.cols) {
            std.log.err("Columna inválida [{d}]. Columnas actuales: {d}", .{col, this.cols});
            return error.InvalidColumn;
        }

        const pos = (row * this.cols) + col;
        if (this.data[pos] != EMPTY) {
            std.log.err("Transición duplicada en la fila [{d}], columna [{d}]", .{ row, col });
            return error.DuplicateTransition;
        }

        this.data[pos] = data;
        this.itemCount += 1;
        std.log.debug("Transición creada correctamente", .{});
    }

    pub fn getTransition(this: *TransitionTable, row: usize, col: usize) !usize {
        if (row >= this.rows) {
            std.log.err("Fila inválida [{d}]. Filas actuales: {d}", .{row, this.rows});
            return error.InvalidRow;
        }

        if (col >= this.cols) {
            std.log.err("Columna inválida [{d}]. Columnas actuales: {d}", .{col, this.cols});
            return error.InvalidColumn;
        }

        return this.data[(row * this.cols) + col];
    }

    pub fn getRow(this: *TransitionTable, row: usize) ![]usize {
        if (row >= this.rows) {
            std.log.err("Fila inválida [{d}]. Filas actuales: {d}", .{row, this.rows});
            return error.InvalidRow;
        }

        const initialPos = row * this.cols;
        const finalPos = (row * this.cols) + this.cols;
        return this.data[initialPos..finalPos];
    }

    pub fn isValid(this: *TransitionTable) bool {
        return this.itemCount == (this.rows * this.cols);
    }

    pub fn deinit(this: *TransitionTable) void {
        this.alloc.free(this.data);
        this.itemCount = 0;
        this.rows = 0;
        this.cols = 0;
    }
};

pub const FormalDFA = struct {
    alloc: Allocator,

    alphabet: CharArray,
    nodeNames: StringArray,
    finalNodes: NumericArray,
    transitions: TransitionTable,
    initialNode: ?usize = null,

    pub fn init(alloc: Allocator) !FormalDFA {
        var alph = try CharArray.init(alloc, 10);
        errdefer alph.deinit();

        var nodes = try StringArray.init(alloc, 10);
        errdefer nodes.deinit();

        var finalNodes = try NumericArray.init(alloc, 10);
        errdefer finalNodes.deinit();

        var transitions = try TransitionTable.init(alloc, 1);
        errdefer transitions.deinit();

        return .{
            .alloc = alloc,
            .alphabet = alph,
            .nodeNames = nodes,
            .finalNodes = finalNodes,
            .transitions = transitions,
        };
    }

    pub fn getOrPutAlph(this: *FormalDFA, alph: u8) !usize {
        if (this.alphabet.indexOf(alph)) |idx| {
            return idx;
        }

        try this.alphabet.put(alph);
        try this.transitions.addCol();

        return this.alphabet.len - 1;
    }

    pub fn getOrPutNode(this: *FormalDFA, name: []u8) !usize {
        if (this.nodeNames.indexOf(name)) |idx| {
            return idx;
        }

        try this.nodeNames.put(name);
        try this.transitions.addRow();

        return this.nodeNames.len - 1;
    }

    pub fn getOrPutFinalNode(this: *FormalDFA, name: []u8) !usize {
        const node = try this.getOrPutNode(name);
        return try this.finalNodes.getOrPut(node);
    }

    pub fn addTransition(this: *FormalDFA, nodeA: usize, nodeB: usize, alph: usize) !void {
        this.transitions.addTransition(nodeA, alph, nodeB) catch |err| {
            if (err == error.DuplicateTransition) {
                const prev = this.transitions.data[(nodeA * this.transitions.cols) + alph];
                std.log.err("No-determinismo: el estado '{s}' ya tiene una transición con el símbolo '{c}' hacia '{s}', no se puede redefinir hacia '{s}'", .{
                    this.nodeNames.data[nodeA],
                    this.alphabet.data[alph],
                    this.nodeNames.data[prev],
                    this.nodeNames.data[nodeB],
                });
            }

            return err;
        };
    }

    pub fn sliceNodes(this: *FormalDFA) ?[][]u8 {
        if (this.nodeNames.len == 0) return null;
        return this.nodeNames.data[0..this.nodeNames.len];
    }

    pub fn sliceFinalNodes(this: *FormalDFA) ?[]usize {
        if (this.finalNodes.len == 0) return null;
        return this.finalNodes.data[0..this.finalNodes.len];
    }

    pub fn sliceAlph(this: *FormalDFA) ?[]u8 {
        if (this.alphabet.len == 0) return null;
        return this.alphabet.data[0..this.alphabet.len];
    }

    pub fn validate(this: *FormalDFA) !void {
        if (this.nodeNames.len == 0) {
            std.log.err("El autómata debe definir al menos un estado.", .{});
            return error.InvalidNodeList;
        }

        if (this.alphabet.len == 0) {
            std.log.err("El autómata debe definir al menos un símbolo en el alfabeto.", .{});
            return error.InvalidAlphabet;
        }

        if (this.initialNode == null) {
            std.log.err("El autómata no tiene estado inicial definido.", .{});
            return error.InvalidInitialNode;
        }

        var missing = false;
        for (0..this.transitions.rows) |row| {
            for (0..this.transitions.cols) |col| {
                if (this.transitions.data[(row * this.transitions.cols) + col] != TransitionTable.EMPTY) continue;

                std.log.err("El estado '{s}' carece de transición para el símbolo '{c}'", .{
                    this.nodeNames.data[row],
                    this.alphabet.data[col],
                });
                missing = true;
            }
        }

        if (missing) return error.InvalidTransitions;
    }

    pub fn writeTo(this: *FormalDFA, w: *std.Io.Writer) !void {
        try this.validate();

        var bdfa: BinaryDFA = .{
            .alloc = this.alloc,
            .alphabet = this.sliceAlph().?,
            .nodeNames = this.sliceNodes().?,
            .finalNodes = this.sliceFinalNodes(),
            .initialNode = this.initialNode.?,
            .transitions = this.transitions.data,
        };

        try bdfa.print();
        try bdfa.writeTo(w);
    }

    pub fn deinit(this: *FormalDFA) void {
        this.nodeNames.deinit();
        this.finalNodes.deinit();
        this.alphabet.deinit();
        this.transitions.deinit();
    }
};
