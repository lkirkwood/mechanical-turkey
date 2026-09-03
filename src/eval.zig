const std = @import("std");
const expect = std.testing.expect;
const expectEq = std.testing.expectEqual;
const test_alloc = std.testing.allocator;

const moves = @import("moves.zig");
const Board = @import("Board.zig");

/// Claude Shannon's simple evaluation function.
///
/// f(p) = 200(K-K')
///         + 9(Q-Q')
///         + 5(R-R')
///         + 3(B-B' + N-N')
///         + 1(P-P')
///         - 0.5(D-D' + S-S' + I-I')
///         + 0.1(M-M')
///
/// KQRBNP = number of kings, queens, rooks, bishops, knights and pawns
/// D,S,I = doubled, blocked and isolated pawns
/// M = Mobility (the number of legal moves)
pub fn shannon(alloc: std.mem.Allocator, _board: Board) !f64 {
    var board: *Board = @constCast(&_board);
    var score: f64 = 0;

    // material
    var king_score: i16 = @popCount(board.activeKings().*);
    king_score -= @popCount(board.inactiveKings().*);
    score += 200 * king_score;

    var queen_score: i16 = @popCount(board.activeQueens().*);
    queen_score -= @popCount(board.inactiveQueens().*);
    score += 9 * queen_score;

    var rook_score: i16 = @popCount(board.activeRooks().*);
    rook_score -= @popCount(board.inactiveRooks().*);
    score += 5 * rook_score;

    var bishop_score: i16 = @popCount(board.activeBishops().*);
    bishop_score -= @popCount(board.inactiveBishops().*);
    score += 3 * bishop_score;

    var knight_score: i16 = @popCount(board.activeKnights().*);
    knight_score -= @popCount(board.inactiveKnights().*);
    score += 3 * knight_score;

    var pawn_score: i16 = @popCount(board.activePawns().*);
    pawn_score -= @popCount(board.inactivePawns().*);
    score += pawn_score;

    var pawn_structure_score: f64 = @floatFromInt(doubledIsolatedPawns(board.activePawns().*));
    pawn_structure_score -= doubledIsolatedPawns(board.inactivePawns().*);
    score += 0.5 * pawn_structure_score;

    var active_moves = try moves.allMoves(alloc, _board);
    defer active_moves.deinit(alloc);
    while (active_moves.next()) |_| {
        score += 0.1;
    }

    var inactive_board = _board;
    inactive_board.switchActive();
    var inactive_moves = try moves.allMoves(alloc, _board);
    defer inactive_moves.deinit(alloc);
    while (inactive_moves.next()) |_| {
        score -= 0.1;
    }

    return score;
}

const one_u64: u64 = 1;

/// Returns the number of doubled or isolated pawns in the given bit field.
fn doubledIsolatedPawns(pawns: u64) u8 {
    var count: u8 = 0;
    if (pawns == 0) {
        return count;
    }

    // how many pawns in each file
    var files = [8]u4{ 0, 0, 0, 0, 0, 0, 0, 0 };

    for (0..64) |idx_usize| {
        const idx: u6 = @intCast(idx_usize);
        const square = one_u64 << idx;

        if (square & pawns != 0) {
            files[idx % 8] += 1;

            const next_rank_square = moves.inbounds.move_inbounds_vertically(square, 8);
            if (next_rank_square != null and next_rank_square.? & pawns != 0) {
                count += 1;
            }
        }
    }

    if (files[1] == 0) {
        count += files[0];
    }

    if (files[6] == 0) {
        count += files[7];
    }

    for (1..7) |file| {
        if (files[file - 1] == 0 and files[file + 1] == 0) {
            count += files[file];
        }
    }

    return count;
}

// Shannon tests

test "shannon starting board" {
    try expect(@abs(try shannon(test_alloc, Board.startingBoard())) < 0.000000000000001);
}

test "shannon white extra queen" {
    var board = Board.startingBoard();
    board.white_queen ^= 0x800000000;
    board.white_occupied ^= 0x800000000;

    try expect(try shannon(test_alloc, board) > 0.0);
}

test "shannon black extra queen" {
    var board = Board.startingBoard();
    board.black_queen ^= 0x8000000;
    board.black_occupied ^= 0x8000000;

    try expect(try shannon(test_alloc, board) < 0.0);
}

test "shannon white extra rook" {
    var board = Board.startingBoard();
    board.white_rook ^= 0x800000000;
    board.white_occupied ^= 0x800000000;

    try expect(try shannon(test_alloc, board) > 0.0);
}

test "shannon black extra rook" {
    var board = Board.startingBoard();
    board.black_rook ^= 0x8000000;
    board.black_occupied ^= 0x8000000;

    try expect(try shannon(test_alloc, board) < 0.0);
}

test "shannon white extra bishop" {
    var board = Board.startingBoard();
    board.white_bishop ^= 0x800000000;
    board.white_occupied ^= 0x800000000;

    try expect(try shannon(test_alloc, board) > 0.0);
}

test "shannon black extra bishop" {
    var board = Board.startingBoard();
    board.black_bishop ^= 0x8000000;
    board.black_occupied ^= 0x8000000;

    try expect(try shannon(test_alloc, board) < 0.0);
}

test "shannon white extra knight" {
    var board = Board.startingBoard();
    board.white_knight ^= 0x800000000;
    board.white_occupied ^= 0x800000000;

    try expect(try shannon(test_alloc, board) > 0.0);
}

test "shannon black extra knight" {
    var board = Board.startingBoard();
    board.black_knight ^= 0x8000000;
    board.black_occupied ^= 0x8000000;

    try expect(try shannon(test_alloc, board) < 0.0);
}

test "shannon white extra pawn" {
    var board = Board.startingBoard();
    board.white_pawn ^= 0x800000000;
    board.white_occupied ^= 0x800000000;

    try expect(try shannon(test_alloc, board) > 0.0);
}

test "shannon black extra pawn" {
    var board = Board.startingBoard();
    board.black_pawn ^= 0x8000000;
    board.black_occupied ^= 0x8000000;

    try expect(try shannon(test_alloc, board) < 0.0);
}

// . . . . . . . .
// p . . p . . . .
// . . . . Q . . .
// . . . . . . . .
// . . . . . . . .
// . . . . . . . .
// . . . . . . . .
// . . . . . . . .
test "shannon 2 pawn one queen" {
    const board = Board{
        .black_pawn = 0x900,
        .black_occupied = 0x900,
        .white_queen = 0x100000,
        .white_occupied = 0x100000,
    };

    try expect(try shannon(test_alloc, board) > 0.0);
}

// Pawn structure tests

// . . . . . . . .
// . . . . . . . .
// . . . . . . . .
// . . . P . . . .
// . . . P . . . .
// . . . . . . . .
// . . . . . . . .
// . . . . . . . .
test "doubled and isolated pawns simple" {
    try expectEq(3, doubledIsolatedPawns(0x808000000));
}

// . . . . . . . .
// . . . . . . . .
// . . . . . . . .
// . . . P . . . .
// . . . . P . . .
// . . . . . . . .
// . . . . . . . .
// . . . . . . . .
test "doubled and isolated pawns small chain" {
    try expectEq(0, doubledIsolatedPawns(0x100800000000));
}

// P . P . P . P .
// P . P . P . P .
// P . P . P . P .
// P . P . P . P .
// P . P . P . P .
// P . P . P . P .
// P . P . P . P .
// P . P . P . P .
test "doubled and isolated pawns max" {
    // all 32 pawns are isolated, and all but the top 4 are doubled.
    try expectEq(60, doubledIsolatedPawns(0x5555555555555555));
}
