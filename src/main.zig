const std = @import("std");
const test_allocator = std.testing.allocator;

const board = @import("board.zig");
const moves = @import("moves.zig");
const pawns = @import("pawns.zig");
const rooks = @import("rooks.zig");
const bishops = @import("bishops.zig");
const knights = @import("knights.zig");
const kings = @import("kings.zig");
const queens = @import("queens.zig");

test "force all tests" {
    std.testing.refAllDecls(board);
    std.testing.refAllDecls(moves);
    std.testing.refAllDecls(pawns);
    std.testing.refAllDecls(rooks);
    std.testing.refAllDecls(bishops);
    std.testing.refAllDecls(knights);
    std.testing.refAllDecls(kings);
    std.testing.refAllDecls(queens);
}
