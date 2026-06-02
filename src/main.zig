const std = @import("std");
const test_allocator = std.testing.allocator;

const board = @import("board.zig");
const moves = @import("moves.zig");

test "force all tests" {
    std.testing.refAllDecls(board);
    std.testing.refAllDecls(moves);
}
