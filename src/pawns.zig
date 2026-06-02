const std = @import("std");
const expect = std.testing.expect;
const expect_eq = std.testing.expectEqual;
const test_alloc = std.testing.allocator;
const test_io = std.testing.io;

const Board = @import("board.zig").Board;
const moves = @import("moves.zig");

const black_pawn_starts = 0xff00;
const white_pawn_starts = 0xff000000000000;

/// Returns the board after all possible pawn moves.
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

    var move_boards: std.ArrayList(Board) = .empty;
    var new_square: ?u64 = null;
    var squares_mask: u64 = 0;
    for (0..64) |idx_usize| {
        const idx: u6 = @intCast(idx_usize);
        const square = moves.one_u64 << idx;

        // if there is a pawn on that square
        if (square & pawns == 0) {
            continue;
        }

        // check move "forward" one square is valid
        new_square = moves.move_inbounds(square, forward_one_square_bshift);
        if (new_square == null or board.occupied_squares & new_square.? != 0) {
            continue;
        }

        // copy board, erase old pawn, place new pawn
        var move_board = board;
        squares_mask = square ^ new_square.?;
        move_board.active_pawns().* ^= squares_mask;
        move_board.occupied_squares ^= squares_mask;

        move_boards.append(alloc, move_board) catch {
            std.debug.print("Current board has more than 16 pawns on the board: {s}", .{board.to_string()});
            std.debug.panic("Overflowed pawn moves buffer. Are there more than 16 pawns on the board?", .{});
        };

        // if square is a starting square
        if (start_squares & square == 0) {
            continue;
        }

        // check move "forward" two squares is valid
        new_square = moves.move_inbounds(square, forward_one_square_bshift * 2);
        if (new_square == null or board.occupied_squares & new_square.? != 0) {
            continue;
        }

        move_board = board;
        squares_mask = square ^ new_square.?;
        move_board.active_pawns().* ^= squares_mask;
        move_board.occupied_squares ^= squares_mask;

        move_boards.append(alloc, move_board) catch {
            std.debug.print("Current board has more than 16 pawns on the board: {s}", .{board.to_string()});
            std.debug.panic("Overflowed pawn moves buffer. Are there more than 16 pawns on the board?", .{});
        };
    }

    return move_boards;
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

test "pawn moves after kings pawn opening" {
    var boards_string_buf: std.ArrayList(u8) = .empty;
    defer boards_string_buf.deinit(test_alloc);

    var starting_board = Board.starting_board();
    starting_board.white_pawn ^= 0x10001000000000;
    starting_board.occupied_squares ^= 0x10001000000000;
    var pawn_move_boards = pawn_moves(test_alloc, starting_board);
    defer pawn_move_boards.deinit(test_alloc);

    for (pawn_move_boards.items) |board| {
        try boards_string_buf.appendSlice(test_alloc, &board.to_string());
    }

    const boards_file = try std.Io.Dir.cwd().openFile(test_io, "test/pawn_moves_kings_pawn", .{});
    defer boards_file.close(test_io);

    var boards_file_buf: [4096]u8 = undefined;
    const boards_file_bytes = try boards_file.readPositionalAll(test_io, &boards_file_buf, 0);
    try expect(boards_file_bytes != 0);

    for (0..boards_file_bytes) |idx| {
        try expect_eq(boards_file_buf[idx], boards_string_buf.items[idx]);
    }
}

test "pawn moves dont collide" {
    var boards_string_buf: std.ArrayList(u8) = .empty;
    defer boards_string_buf.deinit(test_alloc);

    var starting_board = Board.starting_board();
    starting_board.white_pawn ^= 0x10000010000000;
    starting_board.occupied_squares ^= 0x10000010000000;
    starting_board.white_active = false;
    var pawn_move_boards = pawn_moves(test_alloc, starting_board);
    defer pawn_move_boards.deinit(test_alloc);

    for (pawn_move_boards.items) |board| {
        try boards_string_buf.appendSlice(test_alloc, &board.to_string());
    }

    const boards_file = try std.Io.Dir.cwd().openFile(test_io, "test/pawn_moves_dont_collide", .{});
    defer boards_file.close(test_io);

    var boards_file_buf: [4096]u8 = undefined;
    const boards_file_bytes = try boards_file.readPositionalAll(test_io, &boards_file_buf, 0);
    try expect(boards_file_bytes != 0);

    for (0..boards_file_bytes) |idx| {
        try expect_eq(boards_file_buf[idx], boards_string_buf.items[idx]);
    }
}

test "pawn moves dont skip over" {
    var boards_string_buf: std.ArrayList(u8) = .empty;
    defer boards_string_buf.deinit(test_alloc);

    var starting_board = Board.starting_board();
    starting_board.white_pawn ^= 0x10000000100000;
    starting_board.occupied_squares ^= 0x10000000100000;
    starting_board.white_active = false;
    var pawn_move_boards = pawn_moves(test_alloc, starting_board);
    defer pawn_move_boards.deinit(test_alloc);

    for (pawn_move_boards.items) |board| {
        try boards_string_buf.appendSlice(test_alloc, &board.to_string());
    }

    const boards_file = try std.Io.Dir.cwd().openFile(test_io, "test/pawn_moves_dont_skip_over", .{});
    defer boards_file.close(test_io);

    var boards_file_buf: [4096]u8 = undefined;
    const boards_file_bytes = try boards_file.readPositionalAll(test_io, &boards_file_buf, 0);
    try expect(boards_file_bytes != 0);

    for (0..boards_file_bytes) |idx| {
        try expect_eq(boards_file_buf[idx], boards_string_buf.items[idx]);
    }
}
