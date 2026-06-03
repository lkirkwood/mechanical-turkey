const std = @import("std");
const test_allocator = std.testing.allocator;

const board = @import("board.zig");
const moves = @import("moves.zig");
const pawns = @import("pawns.zig");
const knights = @import("knights.zig");

test "force all tests" {
    std.testing.refAllDecls(board);
    std.testing.refAllDecls(moves);
    std.testing.refAllDecls(pawns);
    std.testing.refAllDecls(knights);
}
