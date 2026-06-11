const std = @import("std");
const expect = std.testing.expect;
const expectEq = std.testing.expectEqual;
const test_alloc = std.testing.allocator;
const test_io = std.testing.io;
const test_board_sep = [_]u8{'-'} ** 15 ++ [_]u8{'\n'};

const Board = @import("../board.zig");
const bitfieldToString = Board.bitfieldToString;
const moves = @import("inbounds.zig");

const one_u64: u64 = 1;
const bishop_move_shifts = [4][2]i5{ .{ 8, 1 }, .{ 8, -1 }, .{ -8, 1 }, .{ -8, -1 } };

/// Returns the board after all possible bishop moves.
pub fn bishopMoves(alloc: std.mem.Allocator, board: Board) std.ArrayList(Board) {
    const bishops = @constCast(&board).activeBishops().*;
    const active_occupied = @constCast(&board).activeOccupied().*;

    var move_boards: std.ArrayList(Board) = .empty;
    var move_board: Board = undefined;
    var new_square: ?u64 = 0;

    for (0..64) |idx_usize| {
        const idx: u6 = @intCast(idx_usize);
        const square = one_u64 << idx;

        if (bishops & square == 0) {
            continue;
        }

        for (bishop_move_shifts) |shift| {
            new_square = moves.move_inbounds_vertically(square, shift[0]);
            if (new_square == null) {
                continue;
            }
            new_square = moves.move_inbounds_horizontally(new_square.?, shift[1]);

            while (new_square != null) {
                if (new_square.? & active_occupied != 0) {
                    break;
                }

                move_board = board;
                const taken_piece = move_board.movePiece(move_board.activeBishops(), square, new_square.?);
                move_boards.append(alloc, move_board) catch {
                    std.debug.panic("Unable to allocate for new board when calculating bishop moves. OOM?", .{});
                };

                if (taken_piece != null) {
                    break;
                }

                new_square = moves.move_inbounds_vertically(new_square.?, shift[0]);
                if (new_square == null) {
                    break;
                }
                new_square = moves.move_inbounds_horizontally(new_square.?, shift[1]);
            }
        }
    }

    return move_boards;
}

test "bishop moves starting board" {
    var boards_string_buf: std.ArrayList(u8) = .empty;
    defer boards_string_buf.deinit(test_alloc);

    var bishop_move_boards = bishopMoves(test_alloc, Board.startingBoard());
    defer bishop_move_boards.deinit(test_alloc);

    try expectEq(0, bishop_move_boards.items.len);
}

// . . . . . . . .
// . . . . . . . .
// . . . . . . . .
// . . . . . . . .
// . . . B . . . .
// . . . . . . . .
// . . . . . . . .
// . . . . . . . .
test "bishop moves empty board" {
    var boards_string_buf: std.ArrayList(u8) = .empty;
    defer boards_string_buf.deinit(test_alloc);

    var starting_board = Board{};
    // place bishop
    starting_board.white_bishop ^= 0x800000000;
    starting_board.white_occupied ^= 0x800000000;

    var bishop_move_boards = bishopMoves(test_alloc, starting_board);
    defer bishop_move_boards.deinit(test_alloc);

    for (bishop_move_boards.items) |board| {
        try boards_string_buf.appendSlice(test_alloc, &board.toString());
        try boards_string_buf.appendSlice(test_alloc, &test_board_sep);
    }

    const boards_file = try std.Io.Dir.cwd().openFile(test_io, "test/bishop_moves_empty", .{});
    defer boards_file.close(test_io);

    var boards_file_buf: [4096]u8 = undefined;
    const boards_file_bytes = try boards_file.readPositionalAll(test_io, &boards_file_buf, 0);
    try expect(boards_file_bytes != 0);

    for (0..boards_file_bytes) |idx| {
        try expectEq(boards_file_buf[idx], boards_string_buf.items[idx]);
    }
}

// . . . . . . . .
// p . . . . . p .
// . . . . . . . .
// . . . . . . . .
// . . . B . . . .
// . . p . . . . .
// . . . . . p . .
// . . . . . . . .
test "bishop moves take pieces" {
    var boards_string_buf: std.ArrayList(u8) = .empty;
    defer boards_string_buf.deinit(test_alloc);

    var starting_board = Board{};
    // place bishop
    starting_board.white_bishop ^= 0x800000000;
    starting_board.white_occupied ^= 0x800000000;
    // place pawns
    starting_board.black_pawn ^= 0x20040000004100;
    starting_board.black_occupied ^= 0x20040000004100;

    var bishop_move_boards = bishopMoves(test_alloc, starting_board);
    defer bishop_move_boards.deinit(test_alloc);

    for (bishop_move_boards.items) |board| {
        try boards_string_buf.appendSlice(test_alloc, &board.toString());
        try boards_string_buf.appendSlice(test_alloc, &test_board_sep);
    }

    const boards_file = try std.Io.Dir.cwd().openFile(test_io, "test/bishop_moves_take_pieces", .{});
    defer boards_file.close(test_io);

    var boards_file_buf: [4096]u8 = undefined;
    const boards_file_bytes = try boards_file.readPositionalAll(test_io, &boards_file_buf, 0);
    try expect(boards_file_bytes != 0);

    for (0..boards_file_bytes) |idx| {
        try expectEq(boards_file_buf[idx], boards_string_buf.items[idx]);
    }
}

// . . . . . . . .
// p . . . . . p .
// . . . . . . . .
// . . . . . . . .
// . . . B . . . .
// . . P . . . . .
// . . . . . P . .
// . . . . . . . .
test "bishop moves blocked by friendly" {
    var boards_string_buf: std.ArrayList(u8) = .empty;
    defer boards_string_buf.deinit(test_alloc);

    var starting_board = Board{};
    // place bishop
    starting_board.white_bishop ^= 0x800000000;
    starting_board.white_occupied ^= 0x800000000;
    // place white pawns
    starting_board.white_pawn ^= 0x20040000000000;
    starting_board.white_occupied ^= 0x20040000000000;
    // place black pawns
    starting_board.black_pawn ^= 0x4100;
    starting_board.black_occupied ^= 0x4100;

    var bishop_move_boards = bishopMoves(test_alloc, starting_board);
    defer bishop_move_boards.deinit(test_alloc);

    for (bishop_move_boards.items) |board| {
        try boards_string_buf.appendSlice(test_alloc, &board.toString());
        try boards_string_buf.appendSlice(test_alloc, &test_board_sep);
    }

    const boards_file = try std.Io.Dir.cwd().openFile(test_io, "test/bishop_moves_blocked", .{});
    defer boards_file.close(test_io);

    var boards_file_buf: [4096]u8 = undefined;
    const boards_file_bytes = try boards_file.readPositionalAll(test_io, &boards_file_buf, 0);
    try expect(boards_file_bytes != 0);

    for (0..boards_file_bytes) |idx| {
        try expectEq(boards_file_buf[idx], boards_string_buf.items[idx]);
    }
}
