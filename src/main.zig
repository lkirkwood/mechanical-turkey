const std = @import("std");
const test_allocator = std.testing.allocator;

const Board = @import("Board.zig");
const moves = @import("moves.zig");
const eval = @import("eval.zig");
const generics = @import("generics.zig");
const search = @import("search.zig");
const uci = @import("uci.zig");

pub fn main() u8 {
    return 0;
}

test "force all tests" {
    std.testing.refAllDecls(Board);
    std.testing.refAllDecls(moves);
    std.testing.refAllDecls(eval);
    std.testing.refAllDecls(generics);
    std.testing.refAllDecls(search);
    std.testing.refAllDecls(uci);
}
