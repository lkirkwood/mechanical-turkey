const std = @import("std");
const ArrayList = std.ArrayList;
const one_u64: u64 = 1;

/// Bitboard with 64-bit fields for each piece.
/// White starting side is at the "bottom" i.e. the MSB side.
/// LSB is a8, 7th bit is h8, etc.
/// Starting position looks like:
///    a b c d e f g h
///   +---------------
/// 8 |r n b q k b n r
/// 7 |p p p p p p p p
/// 6 |. . . . . . . .
/// 5 |. . . . . . . .
/// 4 |. . . . . . . .
/// 3 |. . . . . . . .
/// 2 |P P P P P P P P
/// 1 |R N B Q K B N R
const Board = struct {
    white_pawn: u64 = 0,
    white_rook: u64 = 0,
    white_bishop: u64 = 0,
    white_knight: u64 = 0,
    white_king: u64 = 0,
    white_queen: u64 = 0,
    /// Squares the white king can castle onto.
    white_castling: u64 = 0,

    black_pawn: u64 = 0,
    black_rook: u64 = 0,
    black_bishop: u64 = 0,
    black_knight: u64 = 0,
    black_king: u64 = 0,
    black_queen: u64 = 0,
    /// Squares the black king can castle onto.
    black_castling: u64 = 0,

    en_passant: u64 = 0,

    white_active: bool = true,
    halfmove_clock: u8 = 0,
    fullmoves: u16 = 0,

    fn toString(self: *const Board) [128]u8 {
        var outstr = [_]u8{0} ** 128;

        var square: u6 = 0;
        for (0..128) |idx| {
            if (idx % 2 == 1) {
                if (idx % 16 == 15) {
                    outstr[idx] = '\n';
                } else {
                    outstr[idx] = ' ';
                }
                continue;
            }

            defer square +%= 1;
            const piece_pos = (one_u64 << square);
            if (self.white_pawn & piece_pos > 0) {
                outstr[idx] = 'P';
            } else if (self.white_rook & piece_pos > 0) {
                outstr[idx] = 'R';
            } else if (self.white_bishop & piece_pos > 0) {
                outstr[idx] = 'B';
            } else if (self.white_knight & piece_pos > 0) {
                outstr[idx] = 'N';
            } else if (self.white_king & piece_pos > 0) {
                outstr[idx] = 'K';
            } else if (self.white_queen & piece_pos > 0) {
                outstr[idx] = 'Q';
            } else if (self.black_pawn & piece_pos > 0) {
                outstr[idx] = 'p';
            } else if (self.black_rook & piece_pos > 0) {
                outstr[idx] = 'r';
            } else if (self.black_bishop & piece_pos > 0) {
                outstr[idx] = 'b';
            } else if (self.black_knight & piece_pos > 0) {
                outstr[idx] = 'n';
            } else if (self.black_king & piece_pos > 0) {
                outstr[idx] = 'k';
            } else if (self.black_queen & piece_pos > 0) {
                outstr[idx] = 'q';
            } else {
                outstr[idx] = '.';
            }
        }

        return outstr;
    }
};

/// Mutates board by placing "piece" on "square".
fn placePiece(piece: u8, square: u6, board: *Board) void {
    switch (piece) {
        // white
        'P' => {
            board.white_pawn ^= one_u64 << square;
        },
        'R' => {
            board.white_rook ^= one_u64 << square;
        },
        'B' => {
            board.white_bishop ^= one_u64 << square;
        },
        'N' => {
            board.white_knight ^= one_u64 << square;
        },
        'K' => {
            board.white_king ^= one_u64 << square;
        },
        'Q' => {
            board.white_queen ^= one_u64 << square;
        },
        // black
        'p' => {
            board.black_pawn ^= one_u64 << square;
        },
        'r' => {
            board.black_rook ^= one_u64 << square;
        },
        'b' => {
            board.black_bishop ^= one_u64 << square;
        },
        'n' => {
            board.black_knight ^= one_u64 << square;
        },
        'k' => {
            board.black_king ^= one_u64 << square;
        },
        'q' => {
            board.black_queen ^= one_u64 << square;
        },
        else => {},
    }
}

pub fn fenToBoard(fen: std.ArrayList(u8)) Board {
    var board = Board{};
    defer fen.deinit();

    var idx: u8 = 0;
    var square: u6 = 0;
    while (idx < fen.items.len) : (idx += 1) {
        const char = fen.items[idx];
        if (char == ' ') {
            break;
        } else if (char == '/') {
            continue;
        }

        if (48 <= char and char <= 56) {
            square += @intCast(char - 48);
            continue;
        }

        placePiece(char, square, &board);
        square +%= 1;
    }

    return board;
}

// Tests

const expect = std.testing.expect;
const test_allocator = std.testing.allocator;

test "starting fen" {
    var starting_fen = std.ArrayList(u8).init(test_allocator);
    try starting_fen.appendSlice("rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1");

    const expected_board = Board{
        .white_pawn = 0xff000000000000,
        .white_bishop = 0x2400000000000000,
        .white_knight = 0x4200000000000000,
        .white_rook = 0x8100000000000000,
        .white_king = 0x1000000000000000,
        .white_queen = 0x800000000000000,
        .black_pawn = 0xff00,
        .black_bishop = 0x24,
        .black_knight = 0x42,
        .black_rook = 0x81,
        .black_king = 0x10,
        .black_queen = 0x8,
    };

    const actual_board = fenToBoard(starting_fen);

    const matches = std.meta.eql(expected_board, actual_board);
    if (!matches) {
        std.debug.print("Expected board:\n", .{});
        std.debug.print("{s}\n", .{expected_board.toString()});
        std.debug.print("Actual board:\n", .{});
        std.debug.print("{s}\n", .{actual_board.toString()});
    }

    try expect(matches);
}
