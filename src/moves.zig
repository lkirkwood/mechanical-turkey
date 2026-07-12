const std = @import("std");
const test_alloc = std.testing.allocator;
const test_io = std.testing.io;
const expect = std.testing.expect;
const expectEq = std.testing.expectEqual;

const generics = @import("generics.zig");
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

/// Convenience function for below.
fn boardListIter(alloc: std.mem.Allocator, boardList: std.ArrayList(Board)) !OwningIterator(Board) {
    return OwningArrayListIter(Board).fromOwnedArrayList(alloc, boardList);
}

/// Returns a lists of boards after possible moves for each piece type.
pub fn allMoves(alloc: std.mem.Allocator, board: Board) !OwningIterator(Board) {
    const stack_move_iters = [6]OwningIterator(Board){
        try boardListIter(alloc, try pawnMoves(alloc, board)),
        try boardListIter(alloc, try rookMoves(alloc, board)),
        try boardListIter(alloc, try bishopMoves(alloc, board)),
        try boardListIter(alloc, try knightMoves(alloc, board)),
        try boardListIter(alloc, try kingMoves(alloc, board)),
        try boardListIter(alloc, try queenMoves(alloc, board)),
    };
    const move_iters = try alloc.create([6]OwningIterator(Board));
    @memcpy(move_iters, &stack_move_iters);
    return ChainIter(Board).fromOwnedIters(alloc, move_iters);
}

test "all moves starting board" {
    var boards_string_buf: std.ArrayList(u8) = .empty;
    defer boards_string_buf.deinit(test_alloc);

    var all_move_boards = try allMoves(test_alloc, Board.startingBoard());
    defer all_move_boards.deinit(test_alloc);
    while (all_move_boards.next()) |board| {
        try boards_string_buf.appendSlice(test_alloc, &board.toString());
        try boards_string_buf.appendSlice(test_alloc, &test_board_sep);
    }

    const boards_file = try std.Io.Dir.cwd().openFile(test_io, "test/all_moves", .{});
    defer boards_file.close(test_io);

    var boards_file_buf: [4096]u8 = undefined;
    const boards_file_bytes = try boards_file.readPositionalAll(test_io, &boards_file_buf, 0);
    try expect(boards_file_bytes != 0);

    for (0..boards_file_bytes) |idx| {
        try expectEq(boards_file_buf[idx], boards_string_buf.items[idx]);
    }
}
