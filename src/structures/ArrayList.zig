//! Simple generic arraylist implementation
const std = @import("std");
const MemoryHelper = @import("../helper/memory.zig");

const cmp = MemoryHelper.cmp;
const Allocator = std.mem.Allocator;

fn eql(comptime T: type, a: T, b: T) bool {
    const info = @typeInfo(T);

    const is_slice = switch (info) {
        .pointer => |ptr| ptr.size == .slice,
        else => false,
    };

    if (is_slice) {
        const Child = info.pointer.child;
        if (cmp(Child, a, b)) {
            return true;
        }
    } else {
        if (a == b) {
            return true;
        }
    }

    return false;
}

pub fn ArrayList(comptime T: type) type {
    return struct {
        const Self = @This();

        const Iterator = struct {
            data: []T,
            current: usize = 0,
            max: usize,

            pub fn peek(this: *Iterator) ?T {
                if (this.current >= this.max)
                    return null;

                const data = this.data[this.current];
                return data;
            }

            pub fn next(this: *Iterator) ?T {
                const data = this.peek();
                this.current += 1;
                return data;
            }
        };

        data: []T,
        len: usize,
        alloc: Allocator,

        pub fn init(alloc: Allocator, initialSize: usize) !Self {
            return .{ .alloc = alloc, .len = 0, .data = try alloc.alloc(T, initialSize) };
        }

        pub fn iterate(this: *Self) Iterator {
            return .{
                .data = this.data,
                .max = this.len
            };
        }

        pub fn put(this: *Self, item: T) !void {
            if (this.len == this.data.len) {
                this.data = try this.alloc.realloc(this.data, this.len + 10);
            }

            this.data[this.len] = item;
            this.len += 1;
        }

        pub fn get(this: *Self, item: T) ?T {
            for (0..this.len) |idx| {
                if (eql(T, this.data[idx], item)) return this.data[idx];
            }

            return null;
        }

        pub fn indexOf(this: *Self, item: T) ?usize {
            for (0..this.len) |idx| {
                if (eql(T, this.data[idx], item)) return idx;
            }

            return null;
        }

        pub fn getByIndex(this: *Self, idx: usize) !T {
            if (idx >= this.len) return error.OutOfBounds;

            return this.data[idx];
        }

        pub fn getOrPut(this: *Self, item: T) !usize {
            if (this.indexOf(item)) |exists| {
                return exists;
            }

            try this.put(item);
            return this.len - 1;
        }

        pub fn deinit(this: *Self) void {
            this.alloc.free(this.data);
            this.len = 0;
        }
    };
}
