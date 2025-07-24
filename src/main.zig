const std = @import("std");
const board = @import("board.zig");
const moves = @import("moves.zig");

test "placeholder use board" {
    const starting_board = board.Board.starting_board();
    std.debug.print("Starting board:\n{s}\n", .{starting_board.to_string()});
}

test "placeholder use valid_move" {
    std.debug.print("Valid move a8 -> a8: {}\n", .{moves.move_inbounds(0, 0)});
}
