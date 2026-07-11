const std = @import("std");
const minimax = @import("search/minimax.zig");

pub const minimaxSearch = minimax.minimaxSearch;

/// A path through a search tree of nodes with type T
/// to a given depth (maximum `max_depth`), and the evaluation at the final node.
pub fn SearchPath(comptime T: type, comptime max_depth: usize) type {
    return struct {
        nodes: [max_depth]T,
        depth: usize,
        evaluation: f64,

        const This = @This();
        pub fn new() This {
            return .{ .nodes = undefined, .depth = 0, .evaluation = 0 };
        }

        pub fn push(self: *This, node: T) void {
            self.nodes[self.depth] = node;
            self.depth += 1;
        }

        pub fn pop(self: *This) T {
            self.depth -= 1;
            return self.nodes[self.depth];
        }
    };
}

test "force all tests" {
    std.testing.refAllDecls(minimax);
}
