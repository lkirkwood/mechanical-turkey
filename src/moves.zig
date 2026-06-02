const Board = @import("board.zig").Board;
const std = @import("std");
const expect = std.testing.expect;
const expect_eq = std.testing.expectEqual;
const test_alloc = std.testing.allocator;
const test_io = std.testing.io;

const one_u64: u64 = 1;
const max_u64: u64 = std.math.pow(u128, 2, 64) - 1;

/// Returns the new square after the move, if it is inbounds. Null otherwise.
pub fn move_inbounds(start_pos: u64, move_shift: i7) ?u64 {
    const umove_shift: u6 = @truncate(@abs(move_shift));
    var target_square: u128 = @intCast(start_pos);
    if (move_shift < 0) {
        target_square >>= umove_shift;
    } else {
        target_square <<= umove_shift;
    }

    if (target_square > max_u64 or target_square == 0) {
        return null;
    }

    return @truncate(target_square);
}

test "black pawn single move off the end invalid a1" {
    const square = one_u64 << (7 * 8);
    const move_shift = 8;
    try expect_eq(null, move_inbounds(square, move_shift));
}

test "black pawn double move off the end invalid a2" {
    const square = one_u64 << (6 * 8);
    const move_shift = 16;
    try expect_eq(null, move_inbounds(square, move_shift));
}

test "white pawn single move off the end invalid c8" {
    const square = one_u64 << 2;
    const move_shift = -8;
    try expect_eq(null, move_inbounds(square, move_shift));
}

test "white pawn double move off the end invalid h2" {
    const square = one_u64 << 2;
    const move_shift = -16;
    try expect_eq(null, move_inbounds(square, move_shift));
}

test "white kings pawn opening valid" {
    const square = one_u64 << ((8 * 6) + 4);
    const move_shift = -16;
    try expect_eq(68719476736, move_inbounds(square, move_shift).?);
}

test "white rook h1 to h8 valid" {
    const square = one_u64 << 63;
    const move_shift = -8 * 7;
    try expect_eq(128, move_inbounds(square, move_shift).?);
}

test "black rook a8 to a1 valid" {
    const square = one_u64;
    const move_shift = 8 * 7;
    try expect_eq(72057594037927936, move_inbounds(square, move_shift).?);
}

test "black bishop a8 to h1 valid" {
    const square = one_u64;
    const move_shift = (8 * 8) - 1;
    try expect_eq(9223372036854775808, move_inbounds(square, move_shift).?);
}

test "black rook to a9 invalid" {
    const square = one_u64;
    const move_shift = -8;
    try expect_eq(null, move_inbounds(square, move_shift));
}

const black_pawn_starts = 0xff00;
const white_pawn_starts = 0xff000000000000;

pub fn pawn_moves(alloc: std.mem.Allocator, board: Board) std.ArrayList(Board) {
    const pawns = board.const_active_pawns().*;

    // Bit shift for a "forward one square" move.
    const forward_one_square_bshift: i6 = blk: {
        if (board.white_active) {
            break :blk -8;
        } else {
            break :blk 8;
        }
    };

    const start_squares: u64 = blk: {
        if (board.white_active) {
            break :blk white_pawn_starts;
        } else {
            break :blk black_pawn_starts;
        }
    };

    var moves: std.ArrayList(Board) = .empty;
    var new_square: ?u64 = null;
    for (@as(u6, 0)..64) |idx_usize| {
        const idx: u6 = @intCast(idx_usize);
        const square = one_u64 << idx;

        // if there is a pawn on that square
        if (square & pawns == 0) {
            continue;
        }

        // check move "forward" one square is valid
        new_square = move_inbounds(square, forward_one_square_bshift);
        if (new_square == null and board.occupied_squares & new_square.? == 0) {
            continue;
        }

        // copy board, erase old pawn, place new pawn
        var move_board = board;
        move_board.active_pawns().* ^= square;
        move_board.active_pawns().* ^= new_square.?;

        moves.append(alloc, move_board) catch {
            std.debug.print("Current board has more than 16 pawns on the board: {s}", .{board.to_string()});
            std.debug.panic("Overflowed pawn moves buffer. Are there more than 16 pawns on the board?", .{});
        };

        // if square is a starting square
        if (start_squares & square == 0) {
            continue;
        }

        // check move "forward" two squares is valid
        new_square = move_inbounds(square, forward_one_square_bshift * 2);
        if (new_square == null and board.occupied_squares & new_square.? == 0) {
            continue;
        }

        move_board = board;
        move_board.active_pawns().* ^= square;
        move_board.active_pawns().* ^= new_square.?;

        moves.append(alloc, move_board) catch {
            std.debug.print("Current board has more than 16 pawns on the board: {s}", .{board.to_string()});
            std.debug.panic("Overflowed pawn moves buffer. Are there more than 16 pawns on the board?", .{});
        };
    }

    return moves;
}

test "pawn moves starting board" {
    var boards_string_buf: std.ArrayList(u8) = .empty;
    defer boards_string_buf.deinit(test_alloc);

    var pawn_move_boards = pawn_moves(test_alloc, Board.starting_board());
    defer pawn_move_boards.deinit(test_alloc);

    for (pawn_move_boards.items) |board| {
        try boards_string_buf.appendSlice(test_alloc, &board.to_string());
    }

    const boards_file = try std.Io.Dir.cwd().openFile(test_io, "test/pawn_moves", .{});
    defer boards_file.close(test_io);

    var boards_file_buf: [4096]u8 = undefined;
    const boards_file_bytes = try boards_file.readPositionalAll(test_io, &boards_file_buf, 0);
    try expect(boards_file_bytes != 0);

    for (0..boards_file_bytes) |idx| {
        try expect_eq(boards_file_buf[idx], boards_string_buf.items[idx]);
    }
}

test "pawn moves starting board black moves" {
    var boards_string_buf: std.ArrayList(u8) = .empty;
    defer boards_string_buf.deinit(test_alloc);

    var starting_board = Board.starting_board();
    starting_board.white_active = false;
    var pawn_move_boards = pawn_moves(test_alloc, starting_board);
    defer pawn_move_boards.deinit(test_alloc);

    for (pawn_move_boards.items) |board| {
        try boards_string_buf.appendSlice(test_alloc, &board.to_string());
    }

    const boards_file = try std.Io.Dir.cwd().openFile(test_io, "test/pawn_moves_black", .{});
    defer boards_file.close(test_io);

    var boards_file_buf: [4096]u8 = undefined;
    const boards_file_bytes = try boards_file.readPositionalAll(test_io, &boards_file_buf, 0);
    try expect(boards_file_bytes != 0);

    for (0..boards_file_bytes) |idx| {
        try expect_eq(boards_file_buf[idx], boards_string_buf.items[idx]);
    }
}
