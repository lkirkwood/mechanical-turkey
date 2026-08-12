const std = @import("std");
const minimax = @import("search/minimax.zig");
const NodeMove = @import("generics.zig").NodeMove;

pub const minimaxSearch = minimax.minimaxSearch;

/// A path through a search tree of nodes with type T.
pub fn SearchPath(comptime Node: type, comptime Move: type) type {
    return struct {
        /// The nodes along this path.
        node_moves: std.ArrayList(NodeMove(Node, Move)),
        /// The maximum depth this path will be explored.
        max_depth: usize,
        /// The evaluation at the final explored node of this path.
        evaluation: f64,

        const This = @This();
        pub fn new(max_depth: usize) This {
            return .{ .node_moves = .empty, .max_depth = max_depth, .evaluation = 0 };
        }

        pub fn push(self: *This, alloc: std.mem.Allocator, node_move: NodeMove(Node, Move)) !void {
            return self.node_moves.append(alloc, node_move);
        }

        pub fn pop(self: *This) ?NodeMove(Node, Move) {
            return self.node_moves.pop();
        }

        pub fn end(self: *const This) ?NodeMove(Node, Move) {
            if (self.node_moves.items.len == 0) {
                return null;
            }

            return self.node_moves.items[self.node_moves.items.len - 1];
        }

        /// Return a copy of this path.
        pub fn clone(self: *const This, alloc: std.mem.Allocator) !This {
            return .{
                .node_moves = try self.node_moves.clone(alloc),
                .max_depth = self.max_depth,
                .evaluation = self.evaluation,
            };
        }

        /// Free the memory used to store the nodes in this path.
        pub fn deinit(self: *This, alloc: std.mem.Allocator) void {
            self.node_moves.deinit(alloc);
        }

        /// Extend this path by extending with `suffix`.
        pub fn extend(
            self: *This,
            alloc: std.mem.Allocator,
            suffix: SearchPath(Node, Move),
        ) !void {
            try self.node_moves.appendSlice(alloc, suffix.node_moves.items);
        }

        pub fn exploredDepth(self: *const This) usize {
            return self.node_moves.items.len;
        }
    };
}

// /// Debug struct for... debugging
// pub fn DebugSearchPath(comptime T: type) type {
//     return struct {
//         /// The nodes along this path.
//         nodes: std.ArrayList(T),
//         /// The maximum depth this path will be explored.
//         max_depth: usize,
//         /// The evaluation at the final explored node of this path.
//         evaluation: f64,
//         /// Whether this has been deinitialised.
//         deinited: bool,

//         const This = @This();
//         pub fn new(max_depth: usize) This {
//             return .{
//                 .nodes = .empty,
//                 .max_depth = max_depth,
//                 .evaluation = 0,
//                 .deinited = false,
//             };
//         }

//         fn deinit_check(self: *const This, usage: []const u8) void {
//             if (self.deinited) {
//                 std.debug.panic("Tried to use deinitialised search path! Usage was: {s}\n", .{usage});
//             }
//         }

//         pub fn push(self: *This, alloc: std.mem.Allocator, node: T) !void {
//             self.deinit_check("push");
//             if (self.nodes.items.len == self.max_depth) {
//                 std.debug.panic("Pushing to search path already at max depth!", .{});
//             }
//             return self.nodes.append(alloc, node);
//         }

//         pub fn pop(self: *This) ?T {
//             self.deinit_check("pop");
//             return self.nodes.pop();
//         }

//         /// Return a copy of this path.
//         pub fn clone(self: *const This, alloc: std.mem.Allocator) !This {
//             self.deinit_check("clone");
//             return .{
//                 .nodes = try self.nodes.clone(alloc),
//                 .max_depth = self.max_depth,
//                 .evaluation = self.evaluation,
//                 .deinited = false,
//             };
//         }

//         /// Free the memory used to store the nodes in this path.
//         pub fn deinit(self: *This, alloc: std.mem.Allocator) void {
//             self.deinit_check("deinit");
//             std.debug.print("Deinitialising search path...\n", .{});
//             self.nodes.deinit(alloc);
//         }

//         /// Extend this path by extending with `suffix`.
//         pub fn extend(self: *This, alloc: std.mem.Allocator, suffix: DebugSearchPath(T)) !void {
//             self.deinit_check("extend into");
//             suffix.deinit_check("extend from");
//             for (suffix.nodes.items) |node| {
//                 try self.push(alloc, node);
//             }
//         }

//         pub fn exploredDepth(self: *const This) usize {
//             self.deinit_check("check explored depth");
//             return self.nodes.items.len;
//         }
//     };
// }

test "force all tests" {
    std.testing.refAllDecls(minimax);
}
