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

        pub fn add(this: *Self, item: T) !void {
            if (this.len == this.data.len) {
                this.data = try this.alloc.realloc(this.data, this.len + 10);
            }

            this.data[this.len] = item;
            this.len += 1;
        }

        pub fn removeByIdx(this: *Self, idx: usize) !void {
            if (this.len < idx) return error.OutOfBounds;
            if ((this.len - 1) == idx) {
                this.len -= 1;
                return;
            }

            std.mem.copyForwards(T, this.data[idx..this.len], this.data[idx + 1 .. this.len]);

            this.len -= 1;
            return;
        }

        pub fn remove(this: *Self, item: T) void {
            for (0..(this.len - 1)) |idx| {
                if (eql(T, this.data[idx], item)) {
                    std.mem.copyForwards(T, this.data[idx..this.len], this.data[idx + 1 .. this.len]);

                    this.len -= 1;
                    return;
                }
            }

            if (eql(T, this.data[(this.len - 1)], item)) {
                this.len -= 1;
                return;
            }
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

        pub fn getOrPut(this: *Self, item: T) !T {
            if (this.get(item)) |exists| {
                return exists;
            }

            try this.add(item);
            return this.data[this.len - 1];
        }

        pub fn deinit(this: *Self) void {
            this.alloc.free(this.data);
            this.len = 0;
        }
    };
}
