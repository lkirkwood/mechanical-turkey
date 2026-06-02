const std = @import("std");
const test_allocator = std.testing.allocator;

const board = @import("board.zig");
const moves = @import("moves.zig");

test "placeholder use board" {
    const starting_board = board.Board.starting_board();
    std.debug.print("Starting board:\n{s}\n", .{starting_board.to_string()});
}

test "placeholder use valid_move" {
    std.debug.print("Valid move a8 -> a8: {?}\n\n", .{moves.move_inbounds(0, 0)});
}

test "placeholder use pawn_moves" {
    var pawn_move_boards = moves.pawn_moves(test_allocator, board.Board.starting_board());
    defer pawn_move_boards.deinit(test_allocator);
    std.debug.print("First pawn move:\n{s}\n", .{pawn_move_boards.items[0].to_string()});
}
