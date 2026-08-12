const std = @import("std");
const expect = std.testing.expect;
const expectEq = std.testing.expectEqual;
const test_alloc = std.testing.allocator;
const test_io = std.testing.io;
const test_board_sep = [_]u8{'-'} ** 15 ++ [_]u8{'\n'};

const Board = @import("../Board.zig");
const bitfieldToString = Board.bitfieldToString;
const inbounds = @import("inbounds.zig");
const moves = @import("../moves.zig");
const UciMove = moves.UciMove;
const BoardMove = moves.BoardMove;
const squaresToUciMove = moves.squaresToUciMove;

const one_u64: u64 = 1;
/// Bit shifts representing ways knight can move.
/// +8 == one square up. +1 == one square right.
const knight_move_shifts = [8][2]i6{
    .{ 8, -2 },
    .{ 16, -1 },
    .{ 16, 1 },
    .{ 8, 2 },
    .{ -8, -2 },
    .{ -16, -1 },
    .{ -16, 1 },
    .{ -8, 2 },
};

/// Returns the board after all possible knight moves.
pub fn knightMoves(alloc: std.mem.Allocator, board: Board) !std.ArrayList(BoardMove) {
    const knights = @constCast(&board).activeKnights().*;
    const active_occupied = @constCast(&board).activeOccupied().*;

    var move_boards: std.ArrayList(BoardMove) = .empty;
    var move: UciMove = undefined;
    var move_board: Board = undefined;
    var new_square: ?u64 = 0;
    for (0..64) |idx_usize| {
        const idx: u6 = @intCast(idx_usize);
        const idx_i7: i7 = @intCast(idx);
        const square = one_u64 << idx;

        if (knights & square == 0) {
            continue;
        }

        for (knight_move_shifts) |shifts| {
            new_square = inbounds.move_inbounds_vertically(square, shifts[0]);
            if (new_square == null) {
                continue;
            }

            new_square = inbounds.move_inbounds_horizontally(new_square.?, shifts[1]);
            if (new_square == null or new_square.? & active_occupied != 0) {
                continue;
            }

            move_board = board;
            _ = move_board.movePiece(move_board.activeKnights(), square, new_square.?);
            move = squaresToUciMove(idx, @intCast(idx_i7 + shifts[0] + shifts[1]));
            try move_boards.append(alloc, .{ .node = move_board, .move = move });
        }
    }

    return move_boards;
}

test "knight moves starting board" {
    var boards_string_buf: std.ArrayList(u8) = .empty;
    defer boards_string_buf.deinit(test_alloc);

    var knight_move_boards = try knightMoves(test_alloc, Board.startingBoard());
    defer knight_move_boards.deinit(test_alloc);

    for (knight_move_boards.items) |board_move| {
        try boards_string_buf.appendSlice(test_alloc, &board_move.node.toString());
        try boards_string_buf.appendSlice(test_alloc, &test_board_sep);
    }

    const boards_file = try std.Io.Dir.cwd().openFile(test_io, "test/knight_moves", .{});
    defer boards_file.close(test_io);

    var boards_file_buf: [4096]u8 = undefined;
    const boards_file_bytes = try boards_file.readPositionalAll(test_io, &boards_file_buf, 0);
    try expect(boards_file_bytes != 0);

    for (0..boards_file_bytes) |idx| {
        try expectEq(boards_file_buf[idx], boards_string_buf.items[idx]);
    }
}

// r n b q k b n r
// p p p p p p p p
// . . . . . . . .
// . . . . . . . .
// . . . P . . . .
// . . . . . . . .
// P P P . P P P P
// R N B Q K B N R
test "knight moves queens pawn gone" {
    var boards_string_buf: std.ArrayList(u8) = .empty;
    defer boards_string_buf.deinit(test_alloc);

    var starting_board = Board.startingBoard();
    // move white queens pawn out of the way
    _ = starting_board.movePiece(starting_board.activePawns(), 0x8000000000000, 0x800000000);
    starting_board.white_active = true;
    var knight_move_boards = try knightMoves(test_alloc, starting_board);
    defer knight_move_boards.deinit(test_alloc);

    for (knight_move_boards.items) |board_move| {
        try boards_string_buf.appendSlice(test_alloc, &board_move.node.toString());
        try boards_string_buf.appendSlice(test_alloc, &test_board_sep);
    }

    const boards_file = try std.Io.Dir.cwd().openFile(test_io, "test/knight_moves_queens_pawn", .{});
    defer boards_file.close(test_io);

    var boards_file_buf: [4096]u8 = undefined;
    const boards_file_bytes = try boards_file.readPositionalAll(test_io, &boards_file_buf, 0);
    try expect(boards_file_bytes != 0);

    for (0..boards_file_bytes) |idx| {
        try expectEq(boards_file_buf[idx], boards_string_buf.items[idx]);
    }
}

// . . . . . . . .
// . . . . . . . .
// . . . . . . . .
// . . . . . . . .
// . . . N . . . .
// . . . . . . . .
// . . . . . . . .
// . . . . . . . .
test "knight moves empty board" {
    var boards_string_buf: std.ArrayList(u8) = .empty;
    defer boards_string_buf.deinit(test_alloc);

    var starting_board = Board{};
    // place knight on d4
    starting_board.white_knight ^= 0x800000000;
    starting_board.white_occupied ^= 0x800000000;
    var knight_move_boards = try knightMoves(test_alloc, starting_board);
    defer knight_move_boards.deinit(test_alloc);

    for (knight_move_boards.items) |board_move| {
        try boards_string_buf.appendSlice(test_alloc, &board_move.node.toString());
        try boards_string_buf.appendSlice(test_alloc, &test_board_sep);
    }

    const boards_file = try std.Io.Dir.cwd().openFile(test_io, "test/knight_moves_empty_board", .{});
    defer boards_file.close(test_io);

    var boards_file_buf: [4096]u8 = undefined;
    const boards_file_bytes = try boards_file.readPositionalAll(test_io, &boards_file_buf, 0);
    try expect(boards_file_bytes != 0);

    for (0..boards_file_bytes) |idx| {
        try expectEq(boards_file_buf[idx], boards_string_buf.items[idx]);
    }
}

// . . . . . . . .
// . . . . . . . .
// . . + . + . . .
// . + . . . + . .
// . . . N . . . .
// . + . . . + . .
// . . + . + . . .
// . . . . . . . .
test "knight moves adversarial placement" {
    var starting_board = Board{};

    // place knight on d4
    starting_board.white_knight ^= 0x800000000;
    starting_board.white_occupied ^= 0x800000000;
    // place pieces on all target squares
    starting_board.white_pawn ^= 0x14220022140000;
    starting_board.white_occupied ^= 0x14220022140000;

    var knight_move_boards = try knightMoves(test_alloc, starting_board);
    defer knight_move_boards.deinit(test_alloc);

    try expectEq(0, knight_move_boards.items.len);
}

// . . . . . . . .
// . . . . . . . .
// . . * . * . . .
// . * . . . * . .
// . . . N . . . .
// . * . . . * . .
// . . * . * . . .
// . . . . . . . .
test "knight moves tasty placement of enemies" {
    var boards_string_buf: std.ArrayList(u8) = .empty;
    defer boards_string_buf.deinit(test_alloc);

    var starting_board = Board{};

    // place knight on d4
    starting_board.white_knight ^= 0x800000000;
    starting_board.white_occupied ^= 0x800000000;
    // place pieces on all target squares
    starting_board.black_pawn ^= 0x14220022140000;
    starting_board.black_occupied ^= 0x14220022140000;

    var knight_move_boards = try knightMoves(test_alloc, starting_board);
    defer knight_move_boards.deinit(test_alloc);

    for (knight_move_boards.items) |board_move| {
        try boards_string_buf.appendSlice(test_alloc, &board_move.node.toString());
        try boards_string_buf.appendSlice(test_alloc, &test_board_sep);
    }

    const boards_file = try std.Io.Dir.cwd().openFile(test_io, "test/knight_moves_tasty", .{});
    defer boards_file.close(test_io);

    var boards_file_buf: [4096]u8 = undefined;
    const boards_file_bytes = try boards_file.readPositionalAll(test_io, &boards_file_buf, 0);
    try expect(boards_file_bytes != 0);

    for (0..boards_file_bytes) |idx| {
        try expectEq(boards_file_buf[idx], boards_string_buf.items[idx]);
    }
}
