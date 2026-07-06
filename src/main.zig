const std = @import("std");
const test_allocator = std.testing.allocator;

const Board = @import("Board.zig");
const moves = @import("moves.zig");
const eval = @import("eval.zig");
const generics = @import("generics.zig");
const search = @import("search.zig");
const uci = @import("uci.zig");

pub fn main() !u8 {
    var alloc = std.heap.page_allocator;
    var io = std.Io.Threaded.init(alloc, .{});

    const input_buf = try alloc.alloc(u8, 1024);
    var stdin_reader = std.Io.File.stdin().reader(io.io(), input_buf);

    const output_buf = try alloc.alloc(u8, 1024);
    var stdout_writer = std.Io.File.stdout().writer(io.io(), output_buf);

    const cancel: std.atomic.Value(bool) = .init(false);
    try uci.serve(std.heap.page_allocator, &stdin_reader.interface, &stdout_writer.interface, &cancel);

    return 0;
}

test "force all tests" {
    std.testing.refAllDecls(Board);
    std.testing.refAllDecls(moves);
    std.testing.refAllDecls(eval);
    std.testing.refAllDecls(generics);
    std.testing.refAllDecls(search);
    std.testing.refAllDecls(uci);
}
