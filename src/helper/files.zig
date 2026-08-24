//! Helper methods to open, create and read files.
const std = @import("std");
const Io = std.Io;
const Allocator = std.mem.Allocator;

/// Creates a file
pub fn createFile(io: Io, path: []const u8) !Io.File {
    return if (std.fs.path.isAbsolute(path))
        try Io.Dir.createFileAbsolute(io, path, .{})
    else
        try Io.Dir.cwd().createFile(io, path, .{});
}

/// Opens and existing file
pub fn openFile(io: Io, path: []const u8) !Io.File {
    return if (std.fs.path.isAbsolute(path))
        try Io.Dir.openFileAbsolute(io, path, .{})
    else
        try Io.Dir.cwd().openFile(io, path, .{});

}

/// Returns allocated file content. Remember to free memory
pub fn readFileContent(io: Io, alloc: Allocator, path: []const u8) ![]u8 {
    var file = openFile(io, path) catch |err| {
        std.log.err("No se pudo abrir el archivo: {s}", .{ path });
        return err;
    };
    defer file.close(io);

    var buffer: [1024]u8 = undefined;
    var reader = file.reader(io, &buffer);

    var interface = &reader.interface;
    return try interface.allocRemaining(alloc, .unlimited);
}
