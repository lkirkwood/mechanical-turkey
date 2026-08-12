const std = @import("std");
const expect = std.testing.expect;
const expectEq = std.testing.expectEqual;
const test_alloc = std.testing.allocator;
const test_io = std.testing.io;
const test_board_sep = [_]u8{'-'} ** 15 ++ [_]u8{'\n'};

const Board = @import("../Board.zig");
const inbounds = @import("inbounds.zig");
const moves = @import("../moves.zig");
const UciMove = moves.UciMove;
const BoardMove = moves.BoardMove;
const squaresToUciMove = moves.squaresToUciMove;

const one_u64: u64 = 1;
const black_pawn_starts = 0xff00;
const white_pawn_starts = 0xff000000000000;

/// Returns the board after all possible pawn moves.
///
/// This is a long function but its pretty simple.
/// For every square, if it has an active pawn:
/// + Check if next square is free.
/// + Take left and right if possible.
/// + Move forward if possible.
/// + Check if current square is a starting pawn square.
/// + Double move if possible.
///
/// TODO promotions, en passant
pub fn pawnMoves(alloc: std.mem.Allocator, board: Board) !std.ArrayList(BoardMove) {
    const pawns = @constCast(&board).activePawns().*;
    const active_occupied = @constCast(&board).activeOccupied().*;
    const inactive_occupied = @constCast(&board).inactiveOccupied().*;
    const occupied = active_occupied ^ inactive_occupied;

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

    var move_board: Board = undefined;
    var move: UciMove = undefined;
    var move_boards: std.ArrayList(BoardMove) = .empty;
    var new_square: ?u64 = null;
    var take_square: ?u64 = null;
    for (0..64) |idx_usize| {
        const idx: u6 = @intCast(idx_usize);
        const idx_i7: i7 = @intCast(idx);
        const square = one_u64 << idx;

        // if there is a pawn on that square
        if (square & pawns == 0) {
            continue;
        }

        // check move forward one square is valid
        // If at the end of the board, can't move at all.
        new_square = inbounds.move_inbounds_vertically(square, forward_one_square_bshift);
        if (new_square == null) {
            continue;
        }

        // take left if valid
        take_square = inbounds.move_inbounds_horizontally(new_square.?, 1);
        if (take_square != null and inactive_occupied & take_square.? != 0) {
            move_board = board;
            _ = move_board.movePiece(move_board.activePawns(), square, take_square.?);
            move = squaresToUciMove(idx, @intCast(idx_i7 + forward_one_square_bshift + 1));
            try move_boards.append(alloc, .{ .node = move_board, .move = move });
        }

        // take right if valid
        take_square = inbounds.move_inbounds_horizontally(new_square.?, -1);
        if (take_square != null and inactive_occupied & take_square.? != 0) {
            move_board = board;
            _ = move_board.movePiece(move_board.activePawns(), square, take_square.?);
            move = squaresToUciMove(idx, @intCast(idx_i7 + forward_one_square_bshift - 1));
            try move_boards.append(alloc, .{ .node = move_board, .move = move });
        }

        if (new_square.? & occupied != 0) {
            continue;
        }

        // move forward if square free
        move_board = board;
        _ = move_board.movePiece(move_board.activePawns(), square, new_square.?);
        move = squaresToUciMove(idx, @intCast(idx_i7 + forward_one_square_bshift));
        try move_boards.append(alloc, .{ .node = move_board, .move = move });

        // if square is a starting square try move twice
        if (start_squares & square == 0) {
            continue;
        }

        new_square = inbounds.move_inbounds_vertically(new_square.?, forward_one_square_bshift);
        if (new_square == null or occupied & new_square.? != 0) {
            // TODO create promotion boards here
            continue;
        }

        move_board = board;
        _ = move_board.movePiece(move_board.activePawns(), square, new_square.?);
        move = squaresToUciMove(idx, @intCast(idx_i7 + forward_one_square_bshift + forward_one_square_bshift));
        try move_boards.append(alloc, .{ .node = move_board, .move = move });
    }

    return move_boards;
}

test "pawn moves starting board" {
    var boards_string_buf: std.ArrayList(u8) = .empty;
    defer boards_string_buf.deinit(test_alloc);

    var pawn_move_boards = try pawnMoves(test_alloc, Board.startingBoard());
    defer pawn_move_boards.deinit(test_alloc);

    for (pawn_move_boards.items) |node_move| {
        try boards_string_buf.appendSlice(test_alloc, &node_move.node.toString());
        try boards_string_buf.appendSlice(test_alloc, &test_board_sep);
    }

    const boards_file = try std.Io.Dir.cwd().openFile(test_io, "test/pawn_moves", .{});
    defer boards_file.close(test_io);

    var boards_file_buf: [4096]u8 = undefined;
    const boards_file_bytes = try boards_file.readPositionalAll(test_io, &boards_file_buf, 0);
    try expect(boards_file_bytes != 0);

    for (0..boards_file_bytes) |idx| {
        try expectEq(boards_file_buf[idx], boards_string_buf.items[idx]);
    }
}

test "pawn moves starting board black moves" {
    var boards_string_buf: std.ArrayList(u8) = .empty;
    defer boards_string_buf.deinit(test_alloc);

    var starting_board = Board.startingBoard();
    starting_board.white_active = false;
    var pawn_move_boards = try pawnMoves(test_alloc, starting_board);
    defer pawn_move_boards.deinit(test_alloc);

    for (pawn_move_boards.items) |node_move| {
        try boards_string_buf.appendSlice(test_alloc, &node_move.node.toString());
        try boards_string_buf.appendSlice(test_alloc, &test_board_sep);
    }

    const boards_file = try std.Io.Dir.cwd().openFile(test_io, "test/pawn_moves_black", .{});
    defer boards_file.close(test_io);

    var boards_file_buf: [4096]u8 = undefined;
    const boards_file_bytes = try boards_file.readPositionalAll(test_io, &boards_file_buf, 0);
    try expect(boards_file_bytes != 0);

    for (0..boards_file_bytes) |idx| {
        try expectEq(boards_file_buf[idx], boards_string_buf.items[idx]);
    }
}

test "pawn moves after kings pawn opening" {
    var boards_string_buf: std.ArrayList(u8) = .empty;
    defer boards_string_buf.deinit(test_alloc);

    var starting_board = Board.startingBoard();
    _ = starting_board.movePiece(starting_board.activePawns(), 0x10000000000000, 0x1000000000);
    starting_board.white_active = true;
    var pawn_move_boards = try pawnMoves(test_alloc, starting_board);
    defer pawn_move_boards.deinit(test_alloc);

    for (pawn_move_boards.items) |node_move| {
        try boards_string_buf.appendSlice(test_alloc, &node_move.node.toString());
        try boards_string_buf.appendSlice(test_alloc, &test_board_sep);
    }

    const boards_file = try std.Io.Dir.cwd().openFile(test_io, "test/pawn_moves_kings_pawn", .{});
    defer boards_file.close(test_io);

    var boards_file_buf: [4096]u8 = undefined;
    const boards_file_bytes = try boards_file.readPositionalAll(test_io, &boards_file_buf, 0);
    try expect(boards_file_bytes != 0);

    for (0..boards_file_bytes) |idx| {
        try expectEq(boards_file_buf[idx], boards_string_buf.items[idx]);
    }
}

test "pawn moves dont collide" {
    var boards_string_buf: std.ArrayList(u8) = .empty;
    defer boards_string_buf.deinit(test_alloc);

    var starting_board = Board.startingBoard();
    _ = starting_board.movePiece(starting_board.activePawns(), 0x10000000000000, 0x10000000);
    starting_board.white_active = false;
    var pawn_move_boards = try pawnMoves(test_alloc, starting_board);
    defer pawn_move_boards.deinit(test_alloc);

    for (pawn_move_boards.items) |node_move| {
        try boards_string_buf.appendSlice(test_alloc, &node_move.node.toString());
        try boards_string_buf.appendSlice(test_alloc, &test_board_sep);
    }

    const boards_file = try std.Io.Dir.cwd().openFile(test_io, "test/pawn_moves_dont_collide", .{});
    defer boards_file.close(test_io);

    var boards_file_buf: [4096]u8 = undefined;
    const boards_file_bytes = try boards_file.readPositionalAll(test_io, &boards_file_buf, 0);
    try expect(boards_file_bytes != 0);

    for (0..boards_file_bytes) |idx| {
        try expectEq(boards_file_buf[idx], boards_string_buf.items[idx]);
    }
}

test "pawn moves dont skip over" {
    var boards_string_buf: std.ArrayList(u8) = .empty;
    defer boards_string_buf.deinit(test_alloc);

    var starting_board = Board.startingBoard();
    _ = starting_board.movePiece(starting_board.activePawns(), 0x10000000000000, 0x100000);
    starting_board.white_active = false;
    var pawn_move_boards = try pawnMoves(test_alloc, starting_board);
    defer pawn_move_boards.deinit(test_alloc);

    for (pawn_move_boards.items) |node_move| {
        try boards_string_buf.appendSlice(test_alloc, &node_move.node.toString());
        try boards_string_buf.appendSlice(test_alloc, &test_board_sep);
    }

    const boards_file = try std.Io.Dir.cwd().openFile(test_io, "test/pawn_moves_dont_skip_over", .{});
    defer boards_file.close(test_io);

    var boards_file_buf: [4096]u8 = undefined;
    const boards_file_bytes = try boards_file.readPositionalAll(test_io, &boards_file_buf, 0);
    try expect(boards_file_bytes != 0);

    for (0..boards_file_bytes) |idx| {
        try expectEq(boards_file_buf[idx], boards_string_buf.items[idx]);
    }
}
