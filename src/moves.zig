const Board = @import("board.zig").Board;
const std = @import("std");
const expect_eq = std.testing.expectEqual;

const one_u64: u64 = 1;
const max_u6: u6 = 63;

/// Returns false if the move would result in a piece being placed outside the bounds of the board,
/// or wrapping around the edges pac-man style.
pub fn valid_move(square: u6, move_shift: i6) bool {
    const umove_shift: u6 = @intCast(move_shift);
    var target_square: u70 = @intCast(square);
    if (move_shift < 0) {
        target_square >>= umove_shift;
    } else {
        target_square <<= umove_shift;
    }

    if (target_square > max_u6) {
        return false;
    }

    const move_shift_mod = @mod(move_shift, 8);
    const square_mod = @mod(square, 8);
    if (move_shift_mod != 0) {
        if (square_mod == 0 and move_shift_mod == 7) {
            return false;
        } else if (square_mod == 7 and move_shift_mod == 1) {
            return false;
        }
    }
    return true;
}

test "pawn move off the end invalid" {
    const square: u6 = 7 * 8; // a1
    const move_shift = 8;
    try expect_eq(valid_move(square, move_shift), false);
}
