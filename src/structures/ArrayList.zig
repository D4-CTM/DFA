//! Simple generic arraylist implementation
const std = @import("std");

const Allocator = std.mem.Allocator;

fn eql(comptime T: type, a: T, b: T) bool {
    const info = @typeInfo(T);

    const is_slice = switch (info) {
        .pointer => |ptr| ptr.size == .slice,
        else => false,
    };

    if (is_slice) {
        const Child = info.pointer.child;
        if (std.mem.eql(Child, a, b)) {
            return true;
        }
    } else {
        if (a == b) {
            return true;
        }
    }

    return false;
}

pub fn ArrayList(comptime T: anytype) type {
    return struct {
        const Self = @This();

        data: []T,
        len: usize,
        alloc: Allocator,

        pub fn init(alloc: Allocator, initialSize: usize) !Self {
            return .{ .alloc = alloc, .len = 0, .data = try alloc.alloc(T, initialSize) };
        }

        /// This makes sure that the ArrayList is capable of supporting `n` amount of elements
        /// this will never shrink the data but will trigger a realloc if needed.
        pub fn ensureCapacity(this: *Self, n: usize) !void {
            if (this.data.len <= n) {
                return ;
            }

            this.data = this.alloc.realloc(this.data, n);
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
            if (this.len < idx) return error.OutOfBounds;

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
