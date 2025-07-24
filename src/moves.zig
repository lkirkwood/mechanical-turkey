const Board = @import("board.zig").Board;
const std = @import("std");
const expect_eq = std.testing.expectEqual;

const one_u64: u64 = 1;
const max_u64: u64 = std.math.pow(u128, 2, 64) - 1;

/// Returns false if the move would result in a piece being placed outside the bounds of the board,
/// or wrapping around the edges pac-man style.
pub fn move_inbounds(start_pos: u64, move_shift: i7) bool {
    const umove_shift: u6 = @truncate(@abs(move_shift));
    var target_square: u128 = @intCast(start_pos);
    if (move_shift < 0) {
        target_square >>= umove_shift;
    } else {
        target_square <<= umove_shift;
    }

    if (target_square > max_u64 or target_square == 0) {
        return false;
    }

    return true;
}

test "black pawn single move off the end invalid a1" {
    const square = one_u64 << (7 * 8);
    const move_shift = 8;
    try expect_eq(false, move_inbounds(square, move_shift));
}

test "black pawn double move off the end invalid a2" {
    const square = one_u64 << (6 * 8);
    const move_shift = 16;
    try expect_eq(false, move_inbounds(square, move_shift));
}

test "white pawn single move off the end invalid c8" {
    const square = one_u64 << 2;
    const move_shift = -8;
    try expect_eq(false, move_inbounds(square, move_shift));
}

test "white pawn double move off the end invalid h2" {
    const square = one_u64 << 2;
    const move_shift = -16;
    try expect_eq(false, move_inbounds(square, move_shift));
}

test "white kings pawn opening valid" {
    const square = one_u64 << ((8 * 6) + 4);
    const move_shift = -16;
    try expect_eq(true, move_inbounds(square, move_shift));
}

test "white rook to h8 valid" {
    const square = one_u64 << 63;
    const move_shift = -8 * 7;
    try expect_eq(true, move_inbounds(square, move_shift));
}

test "black rook to a1 valid" {
    const square = one_u64;
    const move_shift = 8 * 7;
    try expect_eq(true, move_inbounds(square, move_shift));
}

test "black bishop a8 to h1 valid" {
    const square = one_u64;
    const move_shift = (8 * 8) - 1;
    try expect_eq(true, move_inbounds(square, move_shift));
}

test "black rook to a9 invalid" {
    const square = one_u64;
    const move_shift = -8;
    try expect_eq(false, move_inbounds(square, move_shift));
}

}
