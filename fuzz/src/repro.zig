const std = @import("std");
const Io = std.Io;
const assert = std.debug.assert;
const fuzz = @import("fuzz.zig").fuzz;

pub fn main(init: std.process.Init) !void {
    var gpa_state: std.heap.DebugAllocator(.{}) = .init;
    defer assert(gpa_state.deinit() == .ok);
    const gpa = gpa_state.allocator();
    const io = init.io;

    var buf: [1024]u8 = undefined;
    var stdin = Io.File.stdin().reader(io, &buf);
    const input = try stdin.interface.allocRemaining(gpa, .unlimited);
    defer gpa.free(input);
    try fuzz(gpa, input);
}
