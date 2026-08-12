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
const queen_move_cardinal_shifts = [4]i5{ 1, -1, 8, -8 };
const queen_move_diagonal_shifts = [4][2]i5{ .{ 8, 1 }, .{ 8, -1 }, .{ -8, 1 }, .{ -8, -1 } };

/// Returns the board after all possible queen moves.
pub fn queenMoves(alloc: std.mem.Allocator, board: Board) !std.ArrayList(BoardMove) {
    const queens = @constCast(&board).activeQueens().*;
    const active_occupied = @constCast(&board).activeOccupied().*;

    var move_boards: std.ArrayList(BoardMove) = .empty;
    var move: UciMove = undefined;
    var move_board: Board = undefined;
    var new_square: ?u64 = 0;

    for (0..64) |idx_usize| {
        const idx: u6 = @intCast(idx_usize);
        const idx_i7: i7 = @intCast(idx);
        const square = one_u64 << idx;

        if (queens & square == 0) {
            continue;
        }

        for (queen_move_cardinal_shifts) |shift| {
            var move_inbounds: *const fn (u64, i7) ?u64 = undefined;
            if (@abs(shift) == 1) {
                move_inbounds = &inbounds.move_inbounds_horizontally;
            } else {
                move_inbounds = &inbounds.move_inbounds_vertically;
            }

            new_square = move_inbounds(square, shift);

            while (new_square != null) {
                if (new_square.? & active_occupied != 0) {
                    break;
                }

                move_board = board;
                const taken_piece = move_board.movePiece(move_board.activeQueens(), square, new_square.?);
                move = squaresToUciMove(idx, @intCast(idx_i7 + shift));
                try move_boards.append(alloc, .{ .node = move_board, .move = move });

                if (taken_piece != null) {
                    break;
                }

                new_square = move_inbounds(new_square.?, shift);
            }
        }

        for (queen_move_diagonal_shifts) |shift| {
            new_square = inbounds.move_inbounds_vertically(square, shift[0]);
            if (new_square == null) {
                continue;
            }
            new_square = inbounds.move_inbounds_horizontally(new_square.?, shift[1]);

            while (new_square != null) {
                if (new_square.? & active_occupied != 0) {
                    break;
                }

                move_board = board;
                const taken_piece = move_board.movePiece(move_board.activeQueens(), square, new_square.?);
                move = squaresToUciMove(idx, @intCast(idx_i7 + shift[0] + shift[1]));
                try move_boards.append(alloc, .{ .node = move_board, .move = move });

                if (taken_piece != null) {
                    break;
                }

                new_square = inbounds.move_inbounds_vertically(new_square.?, shift[0]);
                if (new_square == null) {
                    break;
                }
                new_square = inbounds.move_inbounds_horizontally(new_square.?, shift[1]);
            }
        }
    }

    return move_boards;
}

test "queen moves starting board" {
    var boards_string_buf: std.ArrayList(u8) = .empty;
    defer boards_string_buf.deinit(test_alloc);

    var queen_move_boards = try queenMoves(test_alloc, Board.startingBoard());
    defer queen_move_boards.deinit(test_alloc);

    try expectEq(0, queen_move_boards.items.len);
}

// . . . . . . . .
// . . . . . . . .
// . . . . . . . .
// . . . . . . . .
// . . . Q . . . .
// . . . . . . . .
// . . . . . . . .
// . . . . . . . .
test "queen moves empty board" {
    var boards_string_buf: std.ArrayList(u8) = .empty;
    defer boards_string_buf.deinit(test_alloc);

    var starting_board = Board{};
    // place queen
    starting_board.white_queen ^= 0x800000000;
    starting_board.white_occupied ^= 0x800000000;

    var queen_move_boards = try queenMoves(test_alloc, starting_board);
    defer queen_move_boards.deinit(test_alloc);

    for (queen_move_boards.items) |board_move| {
        try boards_string_buf.appendSlice(test_alloc, &board_move.node.toString());
        try boards_string_buf.appendSlice(test_alloc, &test_board_sep);
    }

    const boards_file = try std.Io.Dir.cwd().openFile(test_io, "test/queen_moves_empty", .{});
    defer boards_file.close(test_io);

    var boards_file_buf: [4096]u8 = undefined;
    const boards_file_bytes = try boards_file.readPositionalAll(test_io, &boards_file_buf, 0);
    try expect(boards_file_bytes != 0);

    for (0..boards_file_bytes) |idx| {
        try expectEq(boards_file_buf[idx], boards_string_buf.items[idx]);
    }
}

// . . . . . . . .
// . . . p . . . .
// . . . . . . . .
// . . . . . . . .
// p . . Q . p . .
// . . . p . . . .
// . . . . . . . .
// . . . . . . . .
test "queen moves take pieces cardinal" {
    var boards_string_buf: std.ArrayList(u8) = .empty;
    defer boards_string_buf.deinit(test_alloc);

    var starting_board = Board{};
    // place queen
    starting_board.white_queen ^= 0x800000000;
    starting_board.white_occupied ^= 0x800000000;
    // place pawns
    starting_board.black_pawn ^= 0x82100000800;
    starting_board.black_occupied ^= 0x82100000800;

    var queen_move_boards = try queenMoves(test_alloc, starting_board);
    defer queen_move_boards.deinit(test_alloc);

    for (queen_move_boards.items) |board_move| {
        try boards_string_buf.appendSlice(test_alloc, &board_move.node.toString());
        try boards_string_buf.appendSlice(test_alloc, &test_board_sep);
    }

    const boards_file = try std.Io.Dir.cwd().openFile(test_io, "test/queen_moves_take_pieces_cardinal", .{});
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
// . . . Q . . . .
// . . p . . . . .
// . . . . . p . .
// . . . . . . . .
test "queen moves take pieces diagonal" {
    var boards_string_buf: std.ArrayList(u8) = .empty;
    defer boards_string_buf.deinit(test_alloc);

    var starting_board = Board{};
    // place queen
    starting_board.white_queen ^= 0x800000000;
    starting_board.white_occupied ^= 0x800000000;
    // place pawns
    starting_board.black_pawn ^= 0x20040000004100;
    starting_board.black_occupied ^= 0x20040000004100;

    var queen_move_boards = try queenMoves(test_alloc, starting_board);
    defer queen_move_boards.deinit(test_alloc);

    for (queen_move_boards.items) |board_move| {
        try boards_string_buf.appendSlice(test_alloc, &board_move.node.toString());
        try boards_string_buf.appendSlice(test_alloc, &test_board_sep);
    }

    const boards_file = try std.Io.Dir.cwd().openFile(test_io, "test/queen_moves_take_pieces_diagonal", .{});
    defer boards_file.close(test_io);

    var boards_file_buf: [4096]u8 = undefined;
    const boards_file_bytes = try boards_file.readPositionalAll(test_io, &boards_file_buf, 0);
    try expect(boards_file_bytes != 0);

    for (0..boards_file_bytes) |idx| {
        try expectEq(boards_file_buf[idx], boards_string_buf.items[idx]);
    }
}

// . . . . . . . .
// . . . p . . . .
// . . . . . . . .
// . . . . . . . .
// p . . Q . P . .
// . . . P . . . .
// . . . . . . . .
// . . . . . . . .
test "queen moves blocked by friendly cardinal" {
    var boards_string_buf: std.ArrayList(u8) = .empty;
    defer boards_string_buf.deinit(test_alloc);

    var starting_board = Board{};
    // place queen
    starting_board.white_queen ^= 0x800000000;
    starting_board.white_occupied ^= 0x800000000;
    // place white pawns
    starting_board.white_pawn ^= 0x82000000000;
    starting_board.white_occupied ^= 0x82000000000;
    // place black pawns
    starting_board.black_pawn ^= 0x100000800;
    starting_board.black_occupied ^= 0x100000800;

    var queen_move_boards = try queenMoves(test_alloc, starting_board);
    defer queen_move_boards.deinit(test_alloc);

    for (queen_move_boards.items) |board_move| {
        try boards_string_buf.appendSlice(test_alloc, &board_move.node.toString());
        try boards_string_buf.appendSlice(test_alloc, &test_board_sep);
    }

    const boards_file = try std.Io.Dir.cwd().openFile(test_io, "test/queen_moves_blocked_cardinal", .{});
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
// . . . Q . . . .
// . . P . . . . .
// . . . . . P . .
// . . . . . . . .
test "queen moves blocked by friendly diagonal" {
    var boards_string_buf: std.ArrayList(u8) = .empty;
    defer boards_string_buf.deinit(test_alloc);

    var starting_board = Board{};
    // place queen
    starting_board.white_queen ^= 0x800000000;
    starting_board.white_occupied ^= 0x800000000;
    // place white pawns
    starting_board.white_pawn ^= 0x20040000000000;
    starting_board.white_occupied ^= 0x20040000000000;
    // place black pawns
    starting_board.black_pawn ^= 0x4100;
    starting_board.black_occupied ^= 0x4100;

    var queen_move_boards = try queenMoves(test_alloc, starting_board);
    defer queen_move_boards.deinit(test_alloc);

    for (queen_move_boards.items) |board_move| {
        try boards_string_buf.appendSlice(test_alloc, &board_move.node.toString());
        try boards_string_buf.appendSlice(test_alloc, &test_board_sep);
    }

    const boards_file = try std.Io.Dir.cwd().openFile(test_io, "test/queen_moves_blocked_diagonal", .{});
    defer boards_file.close(test_io);

    var boards_file_buf: [4096]u8 = undefined;
    const boards_file_bytes = try boards_file.readPositionalAll(test_io, &boards_file_buf, 0);
    try expect(boards_file_bytes != 0);

    for (0..boards_file_bytes) |idx| {
        try expectEq(boards_file_buf[idx], boards_string_buf.items[idx]);
    }
}
