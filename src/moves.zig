const std = @import("std");
const test_alloc = std.testing.allocator;
const test_io = std.testing.io;
const expect = std.testing.expect;
const expectEq = std.testing.expectEqual;

const generics = @import("generics.zig");
const NodeMove = generics.NodeMove;
const OwningIterator = generics.OwningIterator;
const OwningArrayListIter = generics.OwningArrayListIter;
const ChainIter = generics.ChainIter;

const Board = @import("Board.zig");
pub const inbounds = @import("moves/inbounds.zig");
pub const bishopMoves = @import("moves/bishops.zig").bishopMoves;
pub const kingMoves = @import("moves/kings.zig").kingMoves;
pub const knightMoves = @import("moves/knights.zig").knightMoves;
pub const pawnMoves = @import("moves/pawns.zig").pawnMoves;
pub const queenMoves = @import("moves/queens.zig").queenMoves;
pub const rookMoves = @import("moves/rooks.zig").rookMoves;

const test_board_sep = [_]u8{'-'} ** 15 ++ [_]u8{'\n'};

/// A UCI notation move, e.g. e2e4
pub const UciMove = [4]u8;

/// Returns the UCI notation move, from the /shifts/ of two squares.
/// i.e. `a8` would have the shift 0 as it is the first square in the bitboard.
/// `h1` would have the shift 63 as it is the last square, so a 1 would need the
/// operation `1 << 63` to set the h1 bit.
pub fn squaresToUciMove(old_square_shift: u7, new_square_shift: u7) UciMove {
    const old_file = old_square_shift % 8;
    const old_rank = 8 - (old_square_shift / 8);

    const new_file = new_square_shift % 8;
    const new_rank = 8 - (new_square_shift / 8);

    return [4]u8{ old_file + 97, old_rank + 48, new_file + 97, new_rank + 48 };
}

pub const BoardMove = NodeMove(Board, UciMove);

/// Convenience function for below.
fn boardMoveListIter(alloc: std.mem.Allocator, boardList: std.ArrayList(BoardMove)) !OwningIterator(BoardMove) {
    return OwningArrayListIter(BoardMove).fromOwnedArrayList(alloc, boardList);
}

/// Returns a lists of boards after possible moves for each piece type.
pub fn allMoves(alloc: std.mem.Allocator, board: Board) !OwningIterator(BoardMove) {
    const stack_move_iters = [6]OwningIterator(BoardMove){
        try boardMoveListIter(alloc, try pawnMoves(alloc, board)),
        try boardMoveListIter(alloc, try rookMoves(alloc, board)),
        try boardMoveListIter(alloc, try bishopMoves(alloc, board)),
        try boardMoveListIter(alloc, try knightMoves(alloc, board)),
        try boardMoveListIter(alloc, try kingMoves(alloc, board)),
        try boardMoveListIter(alloc, try queenMoves(alloc, board)),
    };
    const move_iters = try alloc.create([6]OwningIterator(BoardMove));
    @memcpy(move_iters, &stack_move_iters);
    return ChainIter(BoardMove).fromOwnedIters(alloc, move_iters);
}

test "all moves starting board" {
    var boards_string_buf: std.ArrayList(u8) = .empty;
    defer boards_string_buf.deinit(test_alloc);

    var all_move_boards = try allMoves(test_alloc, Board.startingBoard());
    defer all_move_boards.deinit(test_alloc);

    try expect(!all_move_boards.empty());
    while (all_move_boards.next()) |board_move| {
        try boards_string_buf.appendSlice(test_alloc, &board_move.node.toString());
        try boards_string_buf.appendSlice(test_alloc, &test_board_sep);
    }
    try expect(all_move_boards.empty());

    const boards_file = try std.Io.Dir.cwd().openFile(test_io, "test/all_moves", .{});
    defer boards_file.close(test_io);

    var boards_file_buf: [4096]u8 = undefined;
    const boards_file_bytes = try boards_file.readPositionalAll(test_io, &boards_file_buf, 0);
    try expect(boards_file_bytes != 0);

    for (0..boards_file_bytes) |idx| {
        try expectEq(boards_file_buf[idx], boards_string_buf.items[idx]);
    }
}

// . . . . . . . .
// p . . p . . . .
// . . . . Q . . .
// . . . . . . . .
// . . . . . . . .
// . . . . . . . .
// . . . . . . . .
// . . . . . . . .
test "all moves two pawns one queen" {
    var boards_string_buf: std.ArrayList(u8) = .empty;
    defer boards_string_buf.deinit(test_alloc);

    const board = Board{
        .black_pawn = 0x900,
        .black_occupied = 0x900,
        .white_queen = 0x100000,
        .white_occupied = 0x100000,
    };
    var all_move_boards = try allMoves(test_alloc, board);
    defer all_move_boards.deinit(test_alloc);

    try expect(!all_move_boards.empty());
    while (all_move_boards.next()) |board_move| {
        try boards_string_buf.appendSlice(test_alloc, &board_move.node.toString());
        try boards_string_buf.appendSlice(test_alloc, &test_board_sep);
    }
    try expect(all_move_boards.empty());

    const boards_file = try std.Io.Dir.cwd().openFile(test_io, "test/all_moves_two_pawns_one_queen", .{});
    defer boards_file.close(test_io);

    var boards_file_buf: [4096]u8 = undefined;
    const boards_file_bytes = try boards_file.readPositionalAll(test_io, &boards_file_buf, 0);
    try expect(boards_file_bytes != 0);

    for (0..boards_file_bytes) |idx| {
        try expectEq(boards_file_buf[idx], boards_string_buf.items[idx]);
    }
}
