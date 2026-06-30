const std = @import("std");
const test_alloc = std.testing.allocator;
const test_io = std.testing.io;
const expect = std.testing.expect;
const expectEq = std.testing.expectEqual;

const Board = @import("Board.zig");
pub const inbounds = @import("moves/inbounds.zig");
pub const bishopMoves = @import("moves/bishops.zig").bishopMoves;
pub const kingMoves = @import("moves/kings.zig").kingMoves;
pub const knightMoves = @import("moves/knights.zig").knightMoves;
pub const pawnMoves = @import("moves/pawns.zig").pawnMoves;
pub const queenMoves = @import("moves/queens.zig").queenMoves;
pub const rookMoves = @import("moves/rooks.zig").rookMoves;

const test_board_sep = [_]u8{'-'} ** 15 ++ [_]u8{'\n'};

/// Board lists for the moves for each piece type.
/// pawn, rook, bishop, knight, king, queen.
pub const PieceMoveBoardList = [6]std.ArrayList(Board);

/// Zero-copy iterator over piece move board lists.
pub const BoardListIter = struct {
    board_lists: *PieceMoveBoardList,
    idx_of_blist: usize = 0,
    idx_in_blist: usize = 0,

    pub fn init(board_lists: *PieceMoveBoardList) BoardListIter {
        return struct {
            board_lists: board_lists,
            idx_of_blist: 0,
            idx_in_blist: 0,
        };
    }

    /// Returns the board list currently being iterated.
    fn boardList(self: *BoardListIter) []Board {
        return self.piece_boards[self.idx_of_blist].items;
    }

    pub fn next(self: *BoardListIter) ?Board {
        const board_list = self.boardList();
        if (board_list.len > self.idx_in_blist) {
            return board_list[self.idx_in_blist];
        } else if (self.idx_of_blist < 5) {
            self.idx_of_blist += 1;
            self.idx_in_blist = 0;
            return self.next();
        }

        return null;
    }
};

/// Returns a lists of boards after possible moves for each piece type.
pub fn allMoves(alloc: std.mem.Allocator, board: Board) PieceMoveBoardList {
    return .{
        pawnMoves(alloc, board),
        rookMoves(alloc, board),
        bishopMoves(alloc, board),
        knightMoves(alloc, board),
        kingMoves(alloc, board),
        queenMoves(alloc, board),
    };
}

test "all moves starting board" {
    var boards_string_buf: std.ArrayList(u8) = .empty;
    defer boards_string_buf.deinit(test_alloc);

    var all_move_boards = allMoves(test_alloc, Board.startingBoard());
    for (all_move_boards, 0..) |board_list, idx| {
        for (board_list.items) |board| {
            try boards_string_buf.appendSlice(test_alloc, &board.toString());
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
        try expectEq(boards_file_buf[idx], boards_string_buf.items[idx]);
    }
}
