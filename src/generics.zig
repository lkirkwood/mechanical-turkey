const std = @import("std");

/// Shorthand for error{OutOfMemory}!T
pub fn OOM(comptime T: type) type {
    return error{OutOfMemory}!T;
}

// Game Trees

/// A function that computes the children of a node and returns an iterator over
/// the children and the move to make to get to the child.
pub fn ChildGeneratorFn(Node: type, Move: type) type {
    return *const fn (std.mem.Allocator, Node) OOM(OwningIterator(NodeMove(Node, Move)));
}

/// A generic evaluation function for a type.
pub fn EvalFn(comptime T: type) type {
    return *const fn (std.mem.Allocator, T) OOM(f64);
}

/// A move to a new node.
pub fn NodeMove(comptime Node: type, comptime Move: type) type {
    return struct {
        node: Node,
        move: Move,
    };
}

/// A game tree with dynamically computed nodes.
pub fn Tree(comptime Node: type, comptime Move: type) type {
    return struct {
        /// The root node of the tree.
        root: Node,
        /// A function for computing children of a node.
        child_generator: ChildGeneratorFn(Node, Move),
        /// An evaluation function for the nodes.
        eval_fn: EvalFn(Node),
        /// Whether the evaluation maximising player is initially moving,
        /// as opposed to the evaluation minimising player.
        maximising: bool,

        const ThisTree = @This();

        /// Return a subtree with the child at the root.
        pub fn subtree(self: ThisTree, new_root: Node) ThisTree {
            return .{
                .root = new_root,
                .child_generator = self.child_generator,
                .eval_fn = self.eval_fn,
                .maximising = !self.maximising,
            };
        }
    };
}

// Iterators

/// Generic interface for owning iterator.
/// Items are no longer usable once yielded by the iterator.
/// Memory should be free with `deinit` before dropping.
///
/// To implement, do something like:
/// ```zig
///  // Implementing OwningIterator(T) interface.
///
///  const ThisIter = @This();
///
///  pub fn fromOwnedCollection(
///     alloc: std.mem.Allocator, data: Collection(T),
///  ) error{OutOfMemory}!OwningIterator(T) {
///     const iter = try alloc.create(ThisIter);
///     // set up the iterator
///     return .{ iter = @ptrCast(iter), .next_fn = next, .deinit_fn = deinit };
///  }
///
///  fn next(self: *anyopaque) ?T {
///      var specific: *ThisIter = @ptrCast(@alignCast(self));
///      // return the next item (or not)
///  }
///
///  fn empty(self: *anyopaque) bool {
///      const specific: *ThisIter = @ptrCast(@alignCast(self));
///      // return whether the iterator is empty
///  }
///
///  fn deinit(self: *anyopaque, alloc: std.mem.Allocator) ?T {
///      var specific: *ThisIter = @ptrCast(@alignCast(self));
///      // free the underlying memory
///  }
/// ```
pub fn OwningIterator(comptime T: type) type {
    return struct {
        const ThisIter = @This();

        iter: *anyopaque,
        next_fn: *const fn (*anyopaque) ?T,
        empty_fn: *const fn (*anyopaque) bool,
        deinit_fn: *const fn (*anyopaque, std.mem.Allocator) void,

        /// Get the next item if there is one.
        pub fn next(self: ThisIter) ?T {
            return self.next_fn(self.iter);
        }

        /// Return whether the iterator is empty.
        pub fn empty(self: ThisIter) bool {
            return self.empty_fn(self.iter);
        }

        /// Free the memory of the items in this iterator, and the iterator itself.
        /// Iterator becomes unusable after calling this method.
        pub fn deinit(self: ThisIter, alloc: std.mem.Allocator) void {
            self.deinit_fn(self.iter, alloc);
        }
    };
}

/// Implements `OwningIterator(T)` for a slice of `T`.
pub fn OwningSliceIter(comptime T: type) type {
    return struct {
        const ThisIter = @This();

        index: usize,
        slice: []const T,

        /// Initialise the iterator with a slice owned by `alloc`.
        pub fn fromOwnedSlice(
            alloc: std.mem.Allocator,
            slice: []const T,
        ) error{OutOfMemory}!OwningIterator(T) {
            const iter = try alloc.create(ThisIter);
            iter.* = .{ .index = 0, .slice = slice };
            return .{
                .iter = iter,
                .next_fn = next,
                .empty_fn = empty,
                .deinit_fn = deinit,
            };
        }

        // Implementing `OwningIterator(T)` interface.

        fn next(self: *anyopaque) ?T {
            var specific: *ThisIter = @ptrCast(@alignCast(self));
            if (specific.index < specific.slice.len) {
                defer specific.index += 1;
                return specific.slice[specific.index];
            }

            return null;
        }

        fn empty(self: *anyopaque) bool {
            const specific: *ThisIter = @ptrCast(@alignCast(self));
            return !(specific.index < specific.slice.len);
        }

        fn deinit(self: *anyopaque, alloc: std.mem.Allocator) void {
            const specific: *ThisIter = @ptrCast(@alignCast(self));
            alloc.free(specific.slice);
            alloc.destroy(specific);
        }
    };
}

pub fn OwningArrayListIter(comptime T: type) type {
    return struct {
        const ThisIter = @This();

        index: usize,
        array_list: std.ArrayList(T),

        /// Initialise the iterator with a array_list owned by `alloc`.
        pub fn fromOwnedArrayList(
            alloc: std.mem.Allocator,
            array_list: std.ArrayList(T),
        ) error{OutOfMemory}!OwningIterator(T) {
            const iter = try alloc.create(ThisIter);
            iter.* = .{ .index = 0, .array_list = array_list };
            return .{
                .iter = iter,
                .next_fn = next,
                .empty_fn = empty,
                .deinit_fn = deinit,
            };
        }

        // Implementing `OwningIterator(T)` interface.

        fn next(self: *anyopaque) ?T {
            var specific: *ThisIter = @ptrCast(@alignCast(self));
            if (specific.index < specific.array_list.items.len) {
                defer specific.index += 1;
                return specific.array_list.items[specific.index];
            }

            return null;
        }

        fn empty(self: *anyopaque) bool {
            const specific: *ThisIter = @ptrCast(@alignCast(self));
            return !(specific.index < specific.array_list.items.len);
        }

        fn deinit(self: *anyopaque, alloc: std.mem.Allocator) void {
            const specific: *ThisIter = @ptrCast(@alignCast(self));
            specific.array_list.deinit(alloc);
            alloc.destroy(specific);
        }
    };
}

/// Chains several `OwningIterator(T)`s into one iterator yielding `T`s.
pub fn ChainIter(comptime T: type) type {
    return struct {
        const ThisIter = @This();

        index: usize,
        iters: []OwningIterator(T),

        pub fn fromOwnedIters(
            alloc: std.mem.Allocator,
            iters: []OwningIterator(T),
        ) error{OutOfMemory}!OwningIterator(T) {
            const self = try alloc.create(ThisIter);
            self.* = .{ .index = 0, .iters = iters };
            return .{
                .iter = @ptrCast(self),
                .next_fn = next,
                .empty_fn = empty,
                .deinit_fn = deinit,
            };
        }

        fn next(self: *anyopaque) ?T {
            var specific: *ThisIter = @ptrCast(@alignCast(self));
            while (specific.index < specific.iters.len) {
                var iter = specific.iters[specific.index];
                const item = iter.next();

                if (item != null) {
                    return item;
                }

                specific.index += 1;
            }

            return null;
        }

        fn empty(self: *anyopaque) bool {
            const specific: *ThisIter = @ptrCast(@alignCast(self));
            while (specific.index < specific.iters.len) {
                if (!specific.iters[specific.index].empty()) {
                    return false;
                }

                specific.index += 1;
            }

            return true;
        }

        fn deinit(self: *anyopaque, alloc: std.mem.Allocator) void {
            const specific: *ThisIter = @ptrCast(@alignCast(self));
            for (specific.iters) |iter| {
                iter.deinit(alloc);
            }

            alloc.free(specific.iters);
            alloc.destroy(specific);
        }
    };
}

test "iter over slice of usizes" {
    const stack_usizes = [_]usize{ 0, 1, 2, 3, 4, 5, 6, 7 };
    const usizes = try std.testing.allocator.alloc(usize, 8);
    @memcpy(usizes, &stack_usizes);
    var iter = try OwningSliceIter(usize).fromOwnedSlice(std.testing.allocator, usizes);
    defer iter.deinit(std.testing.allocator);

    try std.testing.expect(!iter.empty());
    try std.testing.expectEqual(0, iter.next());
    try std.testing.expectEqual(1, iter.next());
    try std.testing.expectEqual(2, iter.next());
    try std.testing.expectEqual(3, iter.next());
    try std.testing.expectEqual(4, iter.next());
    try std.testing.expectEqual(5, iter.next());
    try std.testing.expectEqual(6, iter.next());
    try std.testing.expectEqual(7, iter.next());
    try std.testing.expect(iter.empty());
    try std.testing.expectEqual(null, iter.next());
    try std.testing.expectEqual(null, iter.next());
    try std.testing.expect(iter.empty());
}

fn testOwningSliceIterUsizes(alloc: std.mem.Allocator) error{OutOfMemory}!OwningIterator(usize) {
    const stack_usizes = [_]usize{ 0, 1, 2, 3, 4, 5, 6, 7 };
    const usizes = try alloc.alloc(usize, 8);
    @memcpy(usizes, &stack_usizes);
    const iter = try OwningSliceIter(usize).fromOwnedSlice(std.testing.allocator, usizes);
    return iter;
}

test "iter over slice of usizes, returned from fn" {
    var iter = try testOwningSliceIterUsizes(std.testing.allocator);
    defer iter.deinit(std.testing.allocator);

    try std.testing.expect(!iter.empty());
    try std.testing.expectEqual(0, iter.next());
    try std.testing.expectEqual(1, iter.next());
    try std.testing.expectEqual(2, iter.next());
    try std.testing.expectEqual(3, iter.next());
    try std.testing.expectEqual(4, iter.next());
    try std.testing.expectEqual(5, iter.next());
    try std.testing.expectEqual(6, iter.next());
    try std.testing.expectEqual(7, iter.next());
    try std.testing.expect(iter.empty());
    try std.testing.expectEqual(null, iter.next());
    try std.testing.expectEqual(null, iter.next());
    try std.testing.expect(iter.empty());
}

test "iter over array list of usizes" {
    const stack_usizes = [_]usize{ 0, 1, 2, 3, 4, 5, 6, 7 };
    const usizes = try std.testing.allocator.alloc(usize, 8);
    @memcpy(usizes, &stack_usizes);
    const array_list: std.ArrayList(usize) = .fromOwnedSlice(usizes);

    var iter = try OwningArrayListIter(usize).fromOwnedArrayList(std.testing.allocator, array_list);
    defer iter.deinit(std.testing.allocator);

    try std.testing.expect(!iter.empty());
    try std.testing.expectEqual(0, iter.next());
    try std.testing.expectEqual(1, iter.next());
    try std.testing.expectEqual(2, iter.next());
    try std.testing.expectEqual(3, iter.next());
    try std.testing.expectEqual(4, iter.next());
    try std.testing.expectEqual(5, iter.next());
    try std.testing.expectEqual(6, iter.next());
    try std.testing.expectEqual(7, iter.next());
    try std.testing.expect(iter.empty());
    try std.testing.expectEqual(null, iter.next());
    try std.testing.expectEqual(null, iter.next());
    try std.testing.expect(iter.empty());
}

fn testOwningArrayListIterUsizes(alloc: std.mem.Allocator) error{OutOfMemory}!OwningIterator(usize) {
    const stack_usizes = [_]usize{ 0, 1, 2, 3, 4, 5, 6, 7 };
    const usizes = try alloc.alloc(usize, 8);
    @memcpy(usizes, &stack_usizes);
    const array_list: std.ArrayList(usize) = .fromOwnedSlice(usizes);
    const iter = try OwningArrayListIter(usize).fromOwnedArrayList(alloc, array_list);
    return iter;
}

test "iter over array list of usizes, returned from fn" {
    var iter = try testOwningArrayListIterUsizes(std.testing.allocator);
    defer iter.deinit(std.testing.allocator);

    try std.testing.expect(!iter.empty());
    try std.testing.expectEqual(0, iter.next());
    try std.testing.expectEqual(1, iter.next());
    try std.testing.expectEqual(2, iter.next());
    try std.testing.expectEqual(3, iter.next());
    try std.testing.expectEqual(4, iter.next());
    try std.testing.expectEqual(5, iter.next());
    try std.testing.expectEqual(6, iter.next());
    try std.testing.expectEqual(7, iter.next());
    try std.testing.expect(iter.empty());
    try std.testing.expectEqual(null, iter.next());
    try std.testing.expectEqual(null, iter.next());
    try std.testing.expect(iter.empty());
}

test "chained iters over usizes" {
    const stack_usizes_1 = [_]usize{ 0, 1 };
    const usizes_1 = try std.testing.allocator.alloc(usize, 2);
    @memcpy(usizes_1, &stack_usizes_1);
    const iter_1 = try OwningSliceIter(usize).fromOwnedSlice(std.testing.allocator, usizes_1);

    const stack_usizes_2 = [_]usize{ 2, 3 };
    const usizes_2 = try std.testing.allocator.alloc(usize, 2);
    @memcpy(usizes_2, &stack_usizes_2);
    const iter_2 = try OwningSliceIter(usize).fromOwnedSlice(std.testing.allocator, usizes_2);

    const stack_usizes_3 = [_]usize{ 4, 5 };
    const usizes_3 = try std.testing.allocator.alloc(usize, 2);
    @memcpy(usizes_3, &stack_usizes_3);
    const iter_3 = try OwningSliceIter(usize).fromOwnedSlice(std.testing.allocator, usizes_3);

    const stack_iters = [_]OwningIterator(usize){ iter_1, iter_2, iter_3 };
    const iters = try std.testing.allocator.alloc(OwningIterator(usize), 3);
    @memcpy(iters, &stack_iters);
    var chain = try ChainIter(usize).fromOwnedIters(std.testing.allocator, iters);
    defer chain.deinit(std.testing.allocator);

    try std.testing.expect(!chain.empty());
    try std.testing.expectEqual(0, chain.next());
    try std.testing.expectEqual(1, chain.next());
    try std.testing.expectEqual(2, chain.next());
    try std.testing.expectEqual(3, chain.next());
    try std.testing.expectEqual(4, chain.next());
    try std.testing.expectEqual(5, chain.next());
    try std.testing.expect(chain.empty());
    try std.testing.expectEqual(null, chain.next());
    try std.testing.expectEqual(null, chain.next());
    try std.testing.expect(chain.empty());
}

fn testChainIterUsizes(alloc: std.mem.Allocator) error{OutOfMemory}!OwningIterator(usize) {
    const stack_usizes_1 = [_]usize{ 0, 1 };
    const usizes_1 = try alloc.alloc(usize, 2);
    @memcpy(usizes_1, &stack_usizes_1);
    const iter_1 = try OwningSliceIter(usize).fromOwnedSlice(alloc, usizes_1);

    const stack_usizes_2 = [_]usize{ 2, 3 };
    const usizes_2 = try alloc.alloc(usize, 2);
    @memcpy(usizes_2, &stack_usizes_2);
    const iter_2 = try OwningSliceIter(usize).fromOwnedSlice(alloc, usizes_2);

    const stack_usizes_3 = [_]usize{ 4, 5 };
    const usizes_3 = try alloc.alloc(usize, 2);
    @memcpy(usizes_3, &stack_usizes_3);
    const iter_3 = try OwningSliceIter(usize).fromOwnedSlice(alloc, usizes_3);

    const stack_iters = [_]OwningIterator(usize){ iter_1, iter_2, iter_3 };
    const iters = try alloc.alloc(OwningIterator(usize), 3);
    @memcpy(iters, &stack_iters);
    const chain = try ChainIter(usize).fromOwnedIters(alloc, iters);
    return chain;
}

test "chained iters over usizes, returned from fn" {
    var chain = try testChainIterUsizes(std.testing.allocator);
    defer chain.deinit(std.testing.allocator);

    try std.testing.expect(!chain.empty());
    try std.testing.expectEqual(0, chain.next());
    try std.testing.expectEqual(1, chain.next());
    try std.testing.expectEqual(2, chain.next());
    try std.testing.expectEqual(3, chain.next());
    try std.testing.expectEqual(4, chain.next());
    try std.testing.expectEqual(5, chain.next());
    try std.testing.expect(chain.empty());
    try std.testing.expectEqual(null, chain.next());
    try std.testing.expectEqual(null, chain.next());
    try std.testing.expect(chain.empty());
}
