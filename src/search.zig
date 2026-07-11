const std = @import("std");
const minimax = @import("search/minimax.zig");

pub const minimaxSearch = minimax.minimaxSearch;

/// A path through a search tree of nodes with type T.
pub fn SearchPath(comptime T: type) type {
    return struct {
        /// The nodes along this path.
        nodes: std.ArrayList(T),
        /// The maximum depth this path will be explored.
        max_depth: usize,
        /// The evaluation at the final explored node of this path.
        evaluation: f64,

        const This = @This();
        pub fn new(max_depth: usize) This {
            return .{ .nodes = .empty, .max_depth = max_depth, .evaluation = 0 };
        }

        pub fn push(self: *This, alloc: std.mem.Allocator, node: T) !void {
            return self.nodes.append(alloc, node);
        }

        pub fn pop(self: *This) ?T {
            return self.nodes.pop();
        }

        /// Return a copy of this path.
        pub fn clone(self: *const This, alloc: std.mem.Allocator) !This {
            return .{
                .nodes = try self.nodes.clone(alloc),
                .max_depth = self.max_depth,
                .evaluation = self.evaluation,
            };
        }

        pub fn deinit(self: *This, alloc: std.mem.Allocator) void {
            self.nodes.deinit(alloc);
        }
    };
}

test "force all tests" {
    std.testing.refAllDecls(minimax);
}
