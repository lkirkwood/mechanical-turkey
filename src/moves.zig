const std = @import("std");
const expect = std.testing.expect;
const expect_eq = std.testing.expectEqual;
const test_alloc = std.testing.allocator;

const Board = @import("board.zig").Board;

pub const one_u64: u64 = 1;
const max_u64: u64 = std.math.pow(u128, 2, 64) - 1;

/// Returns the new square after the move, if it is between the top and bottom of the board.
/// Null otherwise.
pub fn move_inbounds_vertically(start_pos: u64, move_shift: i7) ?u64 {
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

/// Returns the new square after the move if it is on the same rank,
/// i.e. no pacman-style wrapping around the edges horizontally.
/// Null otherwise.
pub fn move_inbounds_horizontally(start_pos: u64, move_shift: i7) ?u64 {
    // start file is position of the only set bit in u64 bitfield, i.e. log_2 of field,
    // modulo 8. lateral movement is number of squares left/right after removing up/down movement,
    // i.e. the bit shift mod 8. Target file is start file + lateral movement.
    const start_file: i7 = @intCast(std.math.log2_int(u64, start_pos) % 8);
    const target_file = start_file + move_shift;
    if (target_file < 0 or target_file > 7) {
        return null;
    }

    if (move_shift < 0) {
        return start_pos >> @truncate(@abs(move_shift));
    } else {
        return start_pos << @truncate(@abs(move_shift));
    }
}

test "black pawn single move off the end invalid a1" {
    const square = one_u64 << (7 * 8);
    const move_shift = 8;
    try expect_eq(null, move_inbounds_vertically(square, move_shift));
}

test "black pawn double move off the end invalid a2" {
    const square = one_u64 << (6 * 8);
    const move_shift = 16;
    try expect_eq(null, move_inbounds_vertically(square, move_shift));
}

test "white pawn single move off the end invalid c8" {
    const square = one_u64 << 2;
    const move_shift = -8;
    try expect_eq(null, move_inbounds_vertically(square, move_shift));
}

test "white pawn double move off the end invalid h2" {
    const square = one_u64 << 2;
    const move_shift = -16;
    try expect_eq(null, move_inbounds_vertically(square, move_shift));
}

test "white kings pawn opening valid" {
    const square = one_u64 << ((8 * 6) + 4);
    const move_shift = -16;
    try expect_eq(68719476736, move_inbounds_vertically(square, move_shift).?);
}

test "white rook h1 to h8 valid" {
    const square = one_u64 << 63;
    const move_shift = -8 * 7;
    try expect_eq(128, move_inbounds_vertically(square, move_shift).?);
}

test "black rook a8 to a1 valid" {
    const square = one_u64;
    const move_shift = 8 * 7;
    try expect_eq(72057594037927936, move_inbounds_vertically(square, move_shift).?);
}

test "black bishop a8 to h1 valid" {
    const square = one_u64;
    const move_shift = (8 * 8) - 1;
    try expect_eq(9223372036854775808, move_inbounds_vertically(square, move_shift).?);
}

test "black rook to a9 invalid" {
    const square = one_u64;
    const move_shift = -8;
    try expect_eq(null, move_inbounds_vertically(square, move_shift));
}
