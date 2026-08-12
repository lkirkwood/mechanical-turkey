const std = @import("std");

const SearchPath = @import("../search.zig").SearchPath;
const generics = @import("../generics.zig");
const Tree = generics.Tree;
const OOM = generics.OOM;
const OwningIterator = generics.OwningIterator;
const OwningSliceIter = generics.OwningSliceIter;

pub fn minimaxSearch(
    alloc: std.mem.Allocator,
    cancel: *const std.atomic.Value(bool),
    comptime Node: type,
    comptime Move: type,
    tree: Tree(Node, Move),
    initial_move: Move, // TODO fix this hack
    max_depth: usize,
) SearchPath(Node, Move) {
    var stub_path = SearchPath(Node, Move).new(max_depth);
    const search_path = _minimaxSearch(
        alloc,
        cancel,
        Node,
        Move,
        tree,
        initial_move,
        max_depth,
        stub_path,
    );
    if (search_path == null) {
        return stub_path;
    }

    stub_path.deinit(alloc);
    return search_path.?;
}

fn _minimaxSearch(
    alloc: std.mem.Allocator,
    cancel: *const std.atomic.Value(bool),
    comptime Node: type,
    comptime Move: type,
    tree: Tree(Node, Move),
    move: Move,
    max_depth: usize,
    _path: SearchPath(Node, Move),
) ?SearchPath(Node, Move) {
    if (cancel.raw) {
        return null;
    }

    var path = _path.clone(alloc) catch {
        std.debug.print("OOM when cloning game tree path.\n", .{});
        return null;
    };

    path.push(alloc, .{ .node = tree.root, .move = move }) catch {
        std.debug.print("OOM when pushing new node move onto game tree path.\n", .{});
        path.deinit(alloc);
        return null;
    };

    path.evaluation = tree.eval_fn(alloc, tree.root) catch {
        std.debug.print("OOM when evaluating node in game tree.\n", .{});
        path.deinit(alloc);
        return null;
    };

    // reached max depth
    if (path.exploredDepth() == max_depth) {
        return path;
    }

    // consider children
    var children = tree.child_generator(alloc, tree.root) catch {
        std.debug.print("OOM during move generation.\n", .{});
        return path;
    };
    defer children.deinit(alloc);

    // node is leaf
    if (children.empty()) {
        return path;
    }

    var best_child_path = path.clone(alloc) catch {
        std.debug.print("OOM when cloning child path\n", .{});
        return path;
    };
    defer path.deinit(alloc);

    best_child_path.evaluation = std.math.floatMax(f64);
    if (tree.maximising) best_child_path.evaluation *= -1;

    while (children.next()) |child| {
        var child_path = _minimaxSearch(
            alloc,
            cancel,
            Node,
            Move,
            tree.subtree(child.node),
            child.move,
            max_depth,
            path,
        );

        if (child_path == null) {
            continue;
        }
        defer child_path.?.deinit(alloc);

        if (tree.maximising) {
            if (child_path.?.evaluation > best_child_path.evaluation) {
                // maximising, and new maximum
                std.mem.swap(SearchPath(Node, Move), &child_path.?, &best_child_path);
            }
        } else {
            if (child_path.?.evaluation < best_child_path.evaluation) {
                // minimising, and new minimum
                std.mem.swap(SearchPath(Node, Move), &child_path.?, &best_child_path);
            }
        }
    }

    return best_child_path;
}

// Float tree testing

// fn floatEval(_: std.mem.Allocator, node: f64) OOM(f64) {
//     return node;
// }

// fn floatTreeChildren1(alloc: std.mem.Allocator, node: f64) OOM(OwningIterator(f64)) {
//     const children: []const f64 = blk: {
//         if (node == 42) {
//             const children = try alloc.create([3]f64);
//             children.* = .{ 41, 44, 45 };
//             break :blk children;
//         } else {
//             break :blk try alloc.create([0]f64);
//         }
//     };

//     return OwningSliceIter(f64).fromOwnedSlice(alloc, children) catch {
//         std.debug.panic("OOM!", .{});
//     };
// }

// test "minimax search float tree 1" {
//     const cancel: std.atomic.Value(bool) = .init(false);
//     const tree: Tree(f64) = .{
//         .root = 42,
//         .child_generator = floatTreeChildren1,
//         .eval_fn = floatEval,
//         .maximising = true,
//     };
//     var path = minimaxSearch(std.testing.allocator, &cancel, f64, tree, 10);
//     defer path.deinit(std.testing.allocator);
//     try std.testing.expect(path.evaluation == 45);
// }

// fn floatTreeChildren2(alloc: std.mem.Allocator, node: f64) OOM(OwningIterator(f64)) {
//     const children: []const f64 = blk: {
//         if (node == 0) {
//             const children = try alloc.create([2]f64);
//             children.* = .{ -1, 1 };
//             break :blk children;
//         } else if (node == 1) {
//             const children = try alloc.create([2]f64);
//             children.* = .{ -1.5, -0.5 };
//             break :blk children;
//         } else if (node == -1) {
//             const children = try alloc.create([2]f64);
//             children.* = .{ 1.5, 0.5 };
//             break :blk children;
//         } else if (node == -1.5) {
//             const children = try alloc.create([2]f64);
//             children.* = .{ -2, 2 };
//             break :blk children;
//         } else {
//             break :blk try alloc.create([0]f64);
//         }
//     };

//     return OwningSliceIter(f64).fromOwnedSlice(alloc, children);
// }

// //        ____0____
// //       /         \
// //     -1          _1_
// //    /  \        /   \
// //  1.5  0.5   -0.5  -1.5
// //                    / \
// //                  -2   2
// test "minimax search float tree 2" {
//     const cancel: std.atomic.Value(bool) = .init(false);
//     const tree: Tree(f64) = .{
//         .root = 0,
//         .child_generator = floatTreeChildren2,
//         .eval_fn = floatEval,
//         .maximising = true,
//     };
//     var path = minimaxSearch(std.testing.allocator, &cancel, f64, tree, 10);
//     defer path.deinit(std.testing.allocator);
//     try std.testing.expect(path.evaluation == 0.5);
// }

// fn floatTreeChildren3(alloc: std.mem.Allocator, node: f64) OOM(OwningIterator(f64)) {
//     const children: []const f64 = blk: {
//         if (node == 0) {
//             const children = try alloc.create([2]f64);
//             children.* = .{ 1, 2 };
//             break :blk children;
//         } else if (node == 1) {
//             const children = try alloc.create([2]f64);
//             children.* = .{ 3, 4 };
//             break :blk children;
//         } else if (node == 2) {
//             const children = try alloc.create([2]f64);
//             children.* = .{ 5, 6 };
//             break :blk children;
//         } else if (node == 4) {
//             const children = try alloc.create([2]f64);
//             children.* = .{ 7, 8 };
//             break :blk children;
//         } else if (node == 6) {
//             const children = try alloc.create([2]f64);
//             children.* = .{ 9, 10 };
//             break :blk children;
//         } else {
//             break :blk try alloc.create([0]f64);
//         }
//     };

//     return OwningSliceIter(f64).fromOwnedSlice(alloc, children);
// }

// //        ____0____
// //       /         \
// //      1           2
// //     / \         / \
// //    3   4       5   6
// //       / \         / \
// //      7   8       9   10
// test "minimax search float tree 3" {
//     const cancel: std.atomic.Value(bool) = .init(false);
//     const tree: Tree(f64) = .{
//         .root = 0,
//         .child_generator = floatTreeChildren3,
//         .eval_fn = floatEval,
//         .maximising = true,
//     };
//     var path = minimaxSearch(std.testing.allocator, &cancel, f64, tree, 10);
//     defer path.deinit(std.testing.allocator);
//     try std.testing.expect(path.evaluation == 5.0);
// }

// fn floatTreeChildren4(alloc: std.mem.Allocator, node: f64) OOM(OwningIterator(f64)) {
//     const children: []const f64 = blk: {
//         if (node == 0) {
//             const children = try alloc.create([2]f64);
//             children.* = .{ -10, 10 };
//             break :blk children;
//         } else if (node == -10) {
//             const children = try alloc.create([2]f64);
//             children.* = .{ -11, -12 };
//             break :blk children;
//         } else if (node == 10) {
//             const children = try alloc.create([1]f64);
//             children.* = .{11};
//             break :blk children;
//         } else if (node == -11) {
//             const children = try alloc.create([2]f64);
//             children.* = .{ -20, -21 };
//             break :blk children;
//         } else if (node == 11) {
//             const children = try alloc.create([2]f64);
//             children.* = .{ 20, 21 };
//             break :blk children;
//         } else if (node == 20) {
//             const children = try alloc.create([2]f64);
//             children.* = .{ 30, 31 };
//             break :blk children;
//         } else {
//             break :blk try alloc.create([0]f64);
//         }
//     };

//     return OwningSliceIter(f64).fromOwnedSlice(alloc, children);
// }

// //         ____0____
// //        /         \
// //      -10          10
// //      /  \         |
// //   -11   -12       11
// //   /  \           /  \
// // -20  -21        20  21
// //                /  \
// //               30  31
// test "minimax search float tree 4" {
//     const cancel: std.atomic.Value(bool) = .init(false);
//     const tree: Tree(f64) = .{
//         .root = 0,
//         .child_generator = floatTreeChildren4,
//         .eval_fn = floatEval,
//         .maximising = true,
//     };
//     var path = minimaxSearch(std.testing.allocator, &cancel, f64, tree, 10);
//     defer path.deinit(std.testing.allocator);
//     try std.testing.expect(path.evaluation == 30.0);
// }

// fn floatTreeChildren5(alloc: std.mem.Allocator, node: f64) OOM(OwningIterator(f64)) {
//     const children: []const f64 = blk: {
//         if (node == 0) {
//             const children = try alloc.create([3]f64);
//             children.* = .{ 1, 2, 3 };
//             break :blk children;
//         } else if (node == 1) {
//             const children = try alloc.create([1]f64);
//             children.* = .{4};
//             break :blk children;
//         } else if (node == 2) {
//             const children = try alloc.create([3]f64);
//             children.* = .{ 5, 6, 7 };
//             break :blk children;
//         } else if (node == 3) {
//             const children = try alloc.create([2]f64);
//             children.* = .{ 8, 9 };
//             break :blk children;
//         } else {
//             break :blk try alloc.create([0]f64);
//         }
//     };

//     return OwningSliceIter(f64).fromOwnedSlice(alloc, children);
// }

// //         _____ 0______
// //        /      |      \
// //       1       2       3
// //       |     / | \    / \
// //       4    5  6  7  8   9
// test "minimax search float tree 5" {
//     const cancel: std.atomic.Value(bool) = .init(false);
//     const tree: Tree(f64) = .{
//         .root = 0,
//         .child_generator = floatTreeChildren5,
//         .eval_fn = floatEval,
//         .maximising = true,
//     };
//     var path = minimaxSearch(std.testing.allocator, &cancel, f64, tree, 10);
//     defer path.deinit(std.testing.allocator);
//     try std.testing.expect(path.evaluation == 8.0);
// }
