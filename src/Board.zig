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
///
/// Weighs roughly 140 bytes.
pub const Board = @This();

white_pawn: u64 = 0,
white_rook: u64 = 0,
white_bishop: u64 = 0,
white_knight: u64 = 0,
white_king: u64 = 0,
white_queen: u64 = 0,
white_occupied: u64 = 0,
/// Squares the white king can castle onto.
white_castling: u64 = 0,

black_pawn: u64 = 0,
black_rook: u64 = 0,
black_bishop: u64 = 0,
black_knight: u64 = 0,
black_king: u64 = 0,
black_queen: u64 = 0,
black_occupied: u64 = 0,
/// Squares the black king can castle onto.
black_castling: u64 = 0,

en_passant: u64 = 0,

white_active: bool = true,
halfmove_clock: u8 = 0,
fullmoves: u16 = 0,

const Piece = enum { pawn, rook, bishop, knight, king, queen };

/// Switches the currently active player.
pub fn switchActive(self: *Board) void {
    self.white_active ^= true;
}

/// Returns pointer to the currently active occupied squares field.
pub fn activeOccupied(self: *Board) *u64 {
    if (self.white_active) {
        return &self.white_occupied;
    } else {
        return &self.black_occupied;
    }
}

/// Returns pointer to the currently inactive occupied squares field.
pub fn inactiveOccupied(self: *Board) *u64 {
    if (self.white_active) {
        return &self.black_occupied;
    } else {
        return &self.white_occupied;
    }
}

/// Moves a piece on the active side from the old square to the new square.
/// Swaps the active side after the move. Returns the piece taken, if any.
pub fn movePiece(self: *Board, piece_field: *u64, old_square: u64, new_square: u64) ?Piece {
    std.debug.assert(piece_field.* & old_square & self.activeOccupied().* != 0);

    const change_mask = old_square ^ new_square;
    piece_field.* ^= change_mask;
    self.activeOccupied().* ^= change_mask;
    defer self.switchActive();

    if (self.inactiveOccupied().* & new_square != 0) {
        return self.take(new_square);
    } else {
        return null;
    }
}

/// Take a piece from the inactive side on the given square.
/// Returns the taken piece type.
pub fn take(self: *Board, square: u64) Piece {
    std.debug.assert(self.inactiveOccupied().* & square != 0);

    self.inactiveOccupied().* ^= square;

    if (self.inactivePawns().* & square != 0) {
        self.inactivePawns().* ^= square;
        return Piece.pawn;
    } else if (self.inactiveRooks().* & square != 0) {
        self.inactiveRooks().* ^= square;
        return Piece.rook;
    } else if (self.inactiveBishops().* & square != 0) {
        self.inactiveBishops().* ^= square;
        return Piece.bishop;
    } else if (self.inactiveKnights().* & square != 0) {
        self.inactiveKnights().* ^= square;
        return Piece.knight;
    } else if (self.inactiveKings().* & square != 0) {
        self.inactiveKings().* ^= square;
        return Piece.king;
    } else if (self.inactiveQueens().* & square != 0) {
        self.inactiveQueens().* ^= square;
        return Piece.queen;
    }

    std.debug.panic(
        "Tried to take but found no inactive pieces? Board:\n{s}\nSquare:\n{s}",
        .{ self.toString(), bitfieldToString(square) },
    );
}

/// Returns pointer to the currently active pawns field.
pub fn activePawns(self: *Board) *u64 {
    if (self.white_active) {
        return &self.white_pawn;
    } else {
        return &self.black_pawn;
    }
}

/// Returns pointer to the currently inactive pawns field.
pub fn inactivePawns(self: *Board) *u64 {
    if (self.white_active) {
        return &self.black_pawn;
    } else {
        return &self.white_pawn;
    }
}

/// Returns pointer to the currently active rooks field.
pub fn activeRooks(self: *Board) *u64 {
    if (self.white_active) {
        return &self.white_rook;
    } else {
        return &self.black_rook;
    }
}

/// Returns pointer to the currently inactive rooks field.
pub fn inactiveRooks(self: *Board) *u64 {
    if (self.white_active) {
        return &self.black_rook;
    } else {
        return &self.white_rook;
    }
}

/// Returns pointer to the currently active bishops field.
pub fn activeBishops(self: *Board) *u64 {
    if (self.white_active) {
        return &self.white_bishop;
    } else {
        return &self.black_bishop;
    }
}

/// Returns pointer to the currently inactive bishops field.
pub fn inactiveBishops(self: *Board) *u64 {
    if (self.white_active) {
        return &self.black_bishop;
    } else {
        return &self.white_bishop;
    }
}

/// Returns pointer to the currently active knights field.
pub fn activeKnights(self: *Board) *u64 {
    if (self.white_active) {
        return &self.white_knight;
    } else {
        return &self.black_knight;
    }
}

/// Returns pointer to the currently inactive knights field.
pub fn inactiveKnights(self: *Board) *u64 {
    if (self.white_active) {
        return &self.black_knight;
    } else {
        return &self.white_knight;
    }
}

/// Returns pointer to the currently active queens field.
pub fn activeQueens(self: *Board) *u64 {
    if (self.white_active) {
        return &self.white_queen;
    } else {
        return &self.black_queen;
    }
}

/// Returns pointer to the currently inactive queens field.
pub fn inactiveQueens(self: *Board) *u64 {
    if (self.white_active) {
        return &self.black_queen;
    } else {
        return &self.white_queen;
    }
}

/// Returns pointer to the currently active kings field.
pub fn activeKings(self: *Board) *u64 {
    if (self.white_active) {
        return &self.white_king;
    } else {
        return &self.black_king;
    }
}

/// Returns pointer to the currently inactive kings field.
pub fn inactiveKings(self: *Board) *u64 {
    if (self.white_active) {
        return &self.black_king;
    } else {
        return &self.white_king;
    }
}

/// Returns the starting board with all pieces.
pub fn startingBoard() Board {
    return Board{
        .white_pawn = 0xff000000000000,
        .white_bishop = 0x2400000000000000,
        .white_knight = 0x4200000000000000,
        .white_rook = 0x8100000000000000,
        .white_king = 0x1000000000000000,
        .white_queen = 0x800000000000000,
        .white_castling = 0x4400000000000000,
        .white_occupied = 0xffff000000000000,

        .black_pawn = 0xff00,
        .black_bishop = 0x24,
        .black_knight = 0x42,
        .black_rook = 0x81,
        .black_king = 0x10,
        .black_queen = 0x8,
        .black_castling = 0x44,
        .black_occupied = 0xffff,

        .fullmoves = 1,
    };
}

/// TODO add rank and file labels
pub fn toString(self: *const Board) [128]u8 {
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

/// Mutates board by placing `piece` on `square`.
/// `piece` should be a FEN piece character, one of
/// 'P', 'R', 'B', 'N', 'K', or 'Q' for the white pieces.
/// Lowercase equivalents for the black pieces.
fn placePiece(self: *Board, piece: u8, square: u6) void {
    switch (piece) {
        // white
        'P' => {
            self.white_pawn ^= one_u64 << square;
            self.white_occupied ^= one_u64 << square;
        },
        'R' => {
            self.white_rook ^= one_u64 << square;
            self.white_occupied ^= one_u64 << square;
        },
        'B' => {
            self.white_bishop ^= one_u64 << square;
            self.white_occupied ^= one_u64 << square;
        },
        'N' => {
            self.white_knight ^= one_u64 << square;
            self.white_occupied ^= one_u64 << square;
        },
        'K' => {
            self.white_king ^= one_u64 << square;
            self.white_occupied ^= one_u64 << square;
        },
        'Q' => {
            self.white_queen ^= one_u64 << square;
            self.white_occupied ^= one_u64 << square;
        },
        // black
        'p' => {
            self.black_pawn ^= one_u64 << square;
            self.black_occupied ^= one_u64 << square;
        },
        'r' => {
            self.black_rook ^= one_u64 << square;
            self.black_occupied ^= one_u64 << square;
        },
        'b' => {
            self.black_bishop ^= one_u64 << square;
            self.black_occupied ^= one_u64 << square;
        },
        'n' => {
            self.black_knight ^= one_u64 << square;
            self.black_occupied ^= one_u64 << square;
        },
        'k' => {
            self.black_king ^= one_u64 << square;
            self.black_occupied ^= one_u64 << square;
        },
        'q' => {
            self.black_queen ^= one_u64 << square;
            self.black_occupied ^= one_u64 << square;
        },
        else => {},
    }
}

/// Set a castling option. One of:
/// + 'K' (white king side)
/// + 'Q' (white queen side)
/// + 'k' (black king side)
/// + 'q' (black queen side)
fn setCastling(self: *Board, option: u8) void {
    switch (option) {
        'K' => {
            self.white_castling ^= (one_u64 << 62);
        },
        'Q' => {
            self.white_castling ^= (one_u64 << 58);
        },
        'k' => {
            self.black_castling ^= (one_u64 << 6);
        },
        'q' => {
            self.black_castling ^= (one_u64 << 2);
        },
        else => std.log.warn("Unexpected castling byte in FEN: {d}", .{option}),
    }
}

/// Creates a bitboard from the ASCII coordinates of a square.
/// File letter is the high 8 bits, rank number the low 8.
/// Rank number is NOT the numbers 0-7, it is the ASCII characters 1-8.
fn coordsToBitboard(chars: u16) u64 {
    const rank_u3: u3 = @truncate(chars - '1');
    const rank: u6 = 7 - rank_u3; // invert because black is on LSB rank
    const file: u3 = @truncate((chars >> 8) - 'a');

    return one_u64 << file << (rank << 3);
}

// TODO remove this hack also
pub const BoardFromUciPos = struct {
    board: Board,
    remaining_pos: ?[]const u8,
};

// TODO add halfmove and fullmove
pub fn fromUciPosition(position: []const u8) BoardFromUciPos {
    var board = Board{};

    var idx: u8 = 0;
    var section: u8 = 1;
    var square: u6 = 0;

    var first_en_passant_char = true;
    while (idx < position.len) : (idx += 1) {
        const char = position[idx];
        if (char == ' ') {
            section += 1;
            if (section == 7) {
                return .{ .board = board, .remaining_pos = position[idx..] };
            }
            continue;
        } else if (char == '/') {
            continue;
        }

        switch (section) {
            1 => {
                if (48 <= char and char <= 56) {
                    square += @intCast(char - 48);
                } else {
                    board.placePiece(char, square);
                    square +%= 1;
                }
            },
            2 => {
                if (char == 'w') {
                    board.white_active = true;
                } else {
                    board.white_active = false;
                }
            },
            3 => board.setCastling(char),
            4 => {
                if (char != '-') {
                    if (first_en_passant_char) {
                        board.en_passant ^= char;
                        board.en_passant <<= 8;
                        first_en_passant_char = false;
                    } else {
                        board.en_passant = coordsToBitboard(@truncate(board.en_passant ^ char));
                    }
                }
            },
            else => {},
        }
    }

    return .{ .board = board, .remaining_pos = null };
}

pub const NodeMoveError = error{
    InvalidMove,
    VacantSourceSquare,
    OccupiedSourceButNoPiece,
};

/// Parse and make a UCI notation move, e.g. `e2e4`.
pub fn uciMove(self: *Board, move: *const [4]u8) NodeMoveError!?Piece {
    var source_file = move[0];
    if ('a' > source_file or 'h' < source_file) {
        return NodeMoveError.InvalidMove;
    }
    source_file = source_file - 'a';

    var source_rank = move[1];
    if ('1' > source_rank or '8' < source_rank) {
        return NodeMoveError.InvalidMove;
    }
    source_rank = 7 - (source_rank - '1');

    const source_square_shift: u6 = @truncate(source_file + (source_rank * 8));
    const source_square = one_u64 << source_square_shift;
    if (self.activeOccupied().* & source_square == 0) {
        return NodeMoveError.VacantSourceSquare;
    }

    var target_file = move[2];
    if ('a' > target_file or 'h' < target_file) {
        return NodeMoveError.InvalidMove;
    }
    target_file -= 'a';

    var target_rank = move[3];
    if ('1' > target_rank or '8' < target_rank) {
        return NodeMoveError.InvalidMove;
    }
    target_rank = 7 - (target_rank - '1');

    const target_square_shift: u6 = @truncate(target_file + (target_rank * 8));
    const target_square = one_u64 << target_square_shift;
    if (self.activePawns().* & source_square != 0) {
        return self.movePiece(self.activePawns(), source_square, target_square);
    } else if (self.activeRooks().* & source_square != 0) {
        return self.movePiece(self.activeRooks(), source_square, target_square);
    } else if (self.activeBishops().* & source_square != 0) {
        return self.movePiece(self.activeBishops(), source_square, target_square);
    } else if (self.activeKnights().* & source_square != 0) {
        return self.movePiece(self.activeKnights(), source_square, target_square);
    } else if (self.activeKings().* & source_square != 0) {
        return self.movePiece(self.activeKings(), source_square, target_square);
    } else if (self.activeQueens().* & source_square != 0) {
        return self.movePiece(self.activeQueens(), source_square, target_square);
    } else {
        return NodeMoveError.OccupiedSourceButNoPiece;
    }
}

// Tests

const expectEq = std.testing.expectEqual;
const expectEqDeep = std.testing.expectEqualDeep;
const test_allocator = std.testing.allocator;

test "a8 bitboard" {
    const a8_u16: u16 = ('a' << 8) ^ '8';
    const a8_bitboard = coordsToBitboard(a8_u16);
    try expectEq(1, a8_bitboard);
}

test "h8 bitboard" {
    const h8_u16: u16 = ('h' << 8) ^ '8';
    const h8_bitboard = coordsToBitboard(h8_u16);
    try expectEq((1 << 7), h8_bitboard);
}

test "a1 bitboard" {
    const a1_u16: u16 = ('a' << 8) ^ '1';
    const a1_bitboard = coordsToBitboard(a1_u16);
    try expectEq((1 << (7 << 3)), a1_bitboard);
}

test "h1 bitboard" {
    const h1_u16: u16 = ('h' << 8) ^ '1';
    const h1_bitboard = coordsToBitboard(h1_u16);
    try expectEq((1 << 7 << (7 << 3)), h1_bitboard);
}

test "c7 bitboard" {
    const c7_u16: u16 = ('c' << 8) ^ '7';
    const c7_bitboard = coordsToBitboard(c7_u16);
    try expectEq((1 << 2 << (1 << 3)), c7_bitboard);
}

test "d6 bitboard" {
    const d6_u16: u16 = ('d' << 8) ^ '6';
    const d6_bitboard = coordsToBitboard(d6_u16);
    try expectEq((1 << 3 << (2 << 3)), d6_bitboard);
}

test "starting fen" {
    var fen = try std.ArrayList(u8).initCapacity(test_allocator, 0);
    defer fen.deinit(test_allocator);
    try fen.appendSlice(test_allocator, "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1");

    const expected_board = Board{
        .white_pawn = 0xff000000000000,
        .white_bishop = 0x2400000000000000,
        .white_knight = 0x4200000000000000,
        .white_rook = 0x8100000000000000,
        .white_king = 0x1000000000000000,
        .white_queen = 0x800000000000000,
        .white_castling = 0x4400000000000000,
        .white_occupied = 0xffff000000000000,

        .black_pawn = 0xff00,
        .black_bishop = 0x24,
        .black_knight = 0x42,
        .black_rook = 0x81,
        .black_king = 0x10,
        .black_queen = 0x8,
        .black_castling = 0x44,
        .black_occupied = 0xffff,
    };

    const actual_board = fromUciPosition(fen.items).board;

    try expectEqDeep(expected_board, actual_board);
}

test "en passant d6" {
    var fen = try std.ArrayList(u8).initCapacity(test_allocator, 0);
    defer fen.deinit(test_allocator);
    try fen.appendSlice(test_allocator, "rnbqkbnr/ppp1pppp/8/3pP3/8/8/PPPP1PPP/RNBQKBNR w KQkq d6 0 2");

    const expected_board = Board{
        .white_pawn = 0xef000010000000,
        .white_bishop = 0x2400000000000000,
        .white_knight = 0x4200000000000000,
        .white_rook = 0x8100000000000000,
        .white_king = 0x1000000000000000,
        .white_queen = 0x800000000000000,
        .white_castling = 0x4400000000000000,
        .white_occupied = 0xffef000010000000,

        .black_pawn = 0x800f700,
        .black_bishop = 0x24,
        .black_knight = 0x42,
        .black_rook = 0x81,
        .black_king = 0x10,
        .black_queen = 0x8,
        .black_castling = 0x44,
        .black_occupied = 0x800f7ff,

        .en_passant = 0x80000,
    };

    const actual_board = fromUciPosition(fen.items).board;

    try expectEqDeep(expected_board, actual_board);
}

test "en passant d3" {
    var fen = try std.ArrayList(u8).initCapacity(test_allocator, 0);
    defer fen.deinit(test_allocator);
    try fen.appendSlice(test_allocator, "rnbqkb1r/pp2pppp/5n2/8/2pP4/2N5/PP3PPP/R1BQKBNR b KQkq d3 0 1");

    const expected_board = Board{
        .white_pawn = 0xe3000800000000,
        .white_bishop = 0x2400000000000000,
        .white_knight = 0x4000040000000000,
        .white_rook = 0x8100000000000000,
        .white_king = 0x1000000000000000,
        .white_queen = 0x800000000000000,
        .white_castling = 0x4400000000000000,
        .white_occupied = 0xfde3040800000000,

        .black_pawn = 0x40000f300,
        .black_bishop = 0x24,
        .black_knight = 0x200002,
        .black_rook = 0x81,
        .black_king = 0x10,
        .black_queen = 0x8,
        .black_castling = 0x44,
        .black_occupied = 0x40020f3bf,

        .en_passant = 0x80000000000,
        .white_active = false,
    };

    const actual_board = fromUciPosition(fen.items).board;

    try expectEqDeep(expected_board, actual_board);
}

test "bongcloud castling" {
    var fen = try std.ArrayList(u8).initCapacity(test_allocator, 0);
    defer fen.deinit(test_allocator);
    try fen.appendSlice(test_allocator, "rnbqkbnr/pppp1ppp/8/4p3/4P3/8/PPPPKPPP/RNBQ1BNR b kq - 0 1");

    const expected_board = Board{
        .white_pawn = 0xef001000000000,
        .white_bishop = 0x2400000000000000,
        .white_knight = 0x4200000000000000,
        .white_rook = 0x8100000000000000,
        .white_king = 0x10000000000000,
        .white_queen = 0x800000000000000,
        .white_castling = 0x0,
        .white_occupied = 0xefff001000000000,

        .black_pawn = 0x1000ef00,
        .black_bishop = 0x24,
        .black_knight = 0x42,
        .black_rook = 0x81,
        .black_king = 0x10,
        .black_queen = 0x8,
        .black_castling = 0x44,
        .black_occupied = 0x1000efff,

        .white_active = false,
    };

    const actual_board = fromUciPosition(fen.items).board;

    try expectEqDeep(expected_board, actual_board);
}

test "bongcloud castling and en passant d3" {
    var fen = try std.ArrayList(u8).initCapacity(test_allocator, 0);
    defer fen.deinit(test_allocator);
    try fen.appendSlice(test_allocator, "rnbqkbnr/ppp2ppp/8/3P4/3Pp3/5N2/PPP1KPPP/RNBQ1B1R b kq d3 0 1");

    const expected_board = Board{
        .white_pawn = 0xe7000808000000,
        .white_bishop = 0x2400000000000000,
        .white_knight = 0x200200000000000,
        .white_rook = 0x8100000000000000,
        .white_king = 0x10000000000000,
        .white_queen = 0x800000000000000,
        .white_castling = 0x0,
        .white_occupied = 0xaff7200808000000,

        .black_pawn = 0x100000e700,
        .black_bishop = 0x24,
        .black_knight = 0x42,
        .black_rook = 0x81,
        .black_king = 0x10,
        .black_queen = 0x8,
        .black_castling = 0x44,
        .black_occupied = 0x100000e7ff,

        .en_passant = 0x80000000000,
        .white_active = false,
    };

    const actual_board = fromUciPosition(fen.items).board;

    try expectEqDeep(expected_board, actual_board);
}

test "reverse bongcloud castling" {
    var fen = try std.ArrayList(u8).initCapacity(test_allocator, 0);
    defer fen.deinit(test_allocator);
    try fen.appendSlice(test_allocator, "rnbq1bnr/ppppkppp/8/4p3/4P3/2N5/PPPP1PPP/R1BQKBNR w KQ - 0 1");

    const expected_board = Board{
        .white_pawn = 0xef001000000000,
        .white_bishop = 0x2400000000000000,
        .white_knight = 0x4000040000000000,
        .white_rook = 0x8100000000000000,
        .white_king = 0x1000000000000000,
        .white_queen = 0x800000000000000,
        .white_castling = 0x4400000000000000,
        .white_occupied = 0xfdef041000000000,

        .black_pawn = 0x1000ef00,
        .black_bishop = 0x24,
        .black_knight = 0x42,
        .black_rook = 0x81,
        .black_king = 0x1000,
        .black_queen = 0x8,
        .black_castling = 0x0,
        .black_occupied = 0x1000ffef,
    };

    const actual_board = fromUciPosition(fen.items).board;

    try expectEqDeep(expected_board, actual_board);
}

test "move e2e4" {
    var expected_board = Board.startingBoard();
    _ = expected_board.movePiece(&expected_board.white_pawn, 0x10000000000000, 0x1000000000);

    var actual_board = Board.startingBoard();
    const taken = try actual_board.uciMove("e2e4");

    try expectEq(null, taken);
    try expectEqDeep(expected_board, actual_board);
}

test "move b1c3" {
    var expected_board = Board.startingBoard();
    _ = expected_board.movePiece(&expected_board.white_knight, 0x200000000000000, 0x40000000000);

    var actual_board = Board.startingBoard();
    const taken = try actual_board.uciMove("b1c3");

    try expectEq(null, taken);
    try expectEqDeep(expected_board, actual_board);
}

// Bitfield operations

/// Debug function for printing a bitfield in the same format as a board.
pub fn bitfieldToString(field: u64) [128]u8 {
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
        const pos = (one_u64 << square);
        if (field & pos != 0) {
            outstr[idx] = '+';
        } else {
            outstr[idx] = '.';
        }
    }

    return outstr;
}
