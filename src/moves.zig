pub const std = @import("std");
const test_alloc = std.testing.allocator;
const test_io = std.testing.io;
const expect = std.testing.expect;
const expect_eq = std.testing.expectEqual;

pub const Board = @import("board.zig");
pub const bishop_moves = @import("moves/bishops.zig").bishop_moves;
pub const king_moves = @import("moves/kings.zig").king_moves;
pub const knight_moves = @import("moves/knights.zig").knight_moves;
pub const pawn_moves = @import("moves/pawns.zig").pawn_moves;
pub const queen_moves = @import("moves/queens.zig").queen_moves;
pub const rook_moves = @import("moves/rooks.zig").rook_moves;

const test_board_sep = [_]u8{'-'} ** 15 ++ [_]u8{'\n'};

/// Returns a lists of boards after possible moves for each piece type.
pub fn all_moves(alloc: std.mem.Allocator, board: Board) [6]std.ArrayList(Board) {
    return .{
        pawn_moves(alloc, board),
        rook_moves(alloc, board),
        bishop_moves(alloc, board),
        knight_moves(alloc, board),
        king_moves(alloc, board),
        queen_moves(alloc, board),
    };
}

test "all moves starting board" {
    var boards_string_buf: std.ArrayList(u8) = .empty;
    defer boards_string_buf.deinit(test_alloc);

    var all_move_boards = all_moves(test_alloc, Board.starting_board());
    for (all_move_boards, 0..) |board_list, idx| {
        for (board_list.items) |board| {
            try boards_string_buf.appendSlice(test_alloc, &board.to_string());
            try boards_string_buf.appendSlice(test_alloc, &test_board_sep);
        }

        all_move_boards[idx].deinit(test_alloc);
    }

    const boards_file = try std.Io.Dir.cwd().openFile(test_io, "test/all_moves", .{});
    defer boards_file.close(test_io);

    var boards_file_buf: [4096]u8 = undefined;
    const boards_file_bytes = try boards_file.readPositionalAll(test_io, &boards_file_buf, 0);
    try expect(boards_file_bytes != 0);

    for (0..boards_file_bytes) |idx| {
        try expect_eq(boards_file_buf[idx], boards_string_buf.items[idx]);
    }
}
