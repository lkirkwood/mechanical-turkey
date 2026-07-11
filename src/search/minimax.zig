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
    comptime T: type,
    tree: Tree(T),
    max_depth: usize,
) OOM(SearchPath(T)) {
    return _minimaxSearch(alloc, cancel, T, tree, max_depth, 0, SearchPath(T).new(max_depth));
}

fn _minimaxSearch(
    alloc: std.mem.Allocator,
    cancel: *const std.atomic.Value(bool),
    comptime T: type,
    tree: Tree(T),
    max_depth: usize,
    depth: usize,
    _path: SearchPath(T, max_depth),
) OOM(SearchPath(T, max_depth)) {
    if (cancel.raw) {
        return _path;
    }

    var path = _path.clone(alloc) catch {
        std.debug.print("OOM when cloning game tree path (1).", .{});
        return _path;
    };

    path.push(alloc, tree.root) catch {
        std.debug.print("OOM when pushing new node onto game tree path.", .{});
        return path;
    };

    if (max_depth - depth == 1) {
        path.evaluation = tree.eval_fn(alloc, tree.root) catch {
            std.debug.print("OOM when evaluating node at max depth in game tree.", .{});
            _ = path.pop();
            return path;
        };
        return path;
    }

    var children = tree.child_generator(alloc, tree.root) catch {
        std.debug.print("OOM during move generation.", .{});
        return path;
    };
    defer children.deinit(alloc);

    if (children.empty()) {
        path.evaluation = tree.eval_fn(alloc, tree.root) catch {
            std.debug.print("OOM when evaluating leaf in game tree.", .{});
            _ = path.pop();
            return path;
        };
        return path;
    }

    path.evaluation = std.math.floatMax(f64);
    if (tree.maximising) path.evaluation *= -1;

    while (children.next()) |child| {
        var child_path = _minimaxSearch(
            alloc,
            cancel,
            T,
            tree.subtree(child),
            max_depth,
            depth + 1,
            path,
        ) catch {
            return path;
        };
        defer child_path.deinit(alloc);

        if (tree.maximising) {
            if (child_path.evaluation > path.evaluation) {
                // maximising, and new maximum
                std.mem.swap(SearchPath(T), &path, &child_path);
            }
        } else {
            if (child_path.evaluation < path.evaluation) {
                // minimising, and new minimum
                std.mem.swap(SearchPath(T), &path, &child_path);
            }
        }
    }

    return path;
}

// Float tree testing

fn floatEval(_: std.mem.Allocator, node: f64) OOM(f64) {
    return node;
}

fn floatTreeChildren1(alloc: std.mem.Allocator, node: f64) OOM(OwningIterator(f64)) {
    const children: []const f64 = blk: {
        if (node == 42) {
            const children = try alloc.create([3]f64);
            children.* = .{ 41, 44, 45 };
            break :blk children;
        } else {
            break :blk try alloc.create([0]f64);
        }
    };

    return OwningSliceIter(f64).fromOwnedSlice(alloc, children) catch {
        std.debug.panic("OOM!", .{});
    };
}

test "minimax search float tree 1" {
    const cancel: std.atomic.Value(bool) = .init(false);
    const tree: Tree(f64) = .{
        .root = 42,
        .child_generator = floatTreeChildren1,
        .eval_fn = floatEval,
        .maximising = true,
    };
    var path = try minimaxSearch(std.testing.allocator, &cancel, f64, tree, 10);
    defer path.deinit(std.testing.allocator);
    try std.testing.expect(path.evaluation == 45);
}

fn floatTreeChildren2(alloc: std.mem.Allocator, node: f64) OOM(OwningIterator(f64)) {
    const children: []const f64 = blk: {
        if (node == 0) {
            const children = try alloc.create([2]f64);
            children.* = .{ -1, 1 };
            break :blk children;
        } else if (node == 1) {
            const children = try alloc.create([2]f64);
            children.* = .{ -1.5, -0.5 };
            break :blk children;
        } else if (node == -1) {
            const children = try alloc.create([2]f64);
            children.* = .{ 1.5, 0.5 };
            break :blk children;
        } else if (node == -1.5) {
            const children = try alloc.create([2]f64);
            children.* = .{ -2, 2 };
            break :blk children;
        } else {
            break :blk try alloc.create([0]f64);
        }
    };

    return OwningSliceIter(f64).fromOwnedSlice(alloc, children);
}

//        ____0____
//       /         \
//     -1          _1_
//    /  \        /   \
//  1.5  0.5   -0.5  -1.5
//                    / \
//                  -2   2
test "minimax search float tree 2" {
    const cancel: std.atomic.Value(bool) = .init(false);
    const tree: Tree(f64) = .{
        .root = 0,
        .child_generator = floatTreeChildren2,
        .eval_fn = floatEval,
        .maximising = true,
    };
    var path = try minimaxSearch(std.testing.allocator, &cancel, f64, tree, 10);
    defer path.deinit(std.testing.allocator);
    try std.testing.expect(path.evaluation == 0.5);
}

fn floatTreeChildren3(alloc: std.mem.Allocator, node: f64) OOM(OwningIterator(f64)) {
    const children: []const f64 = blk: {
        if (node == 0) {
            const children = try alloc.create([2]f64);
            children.* = .{ 1, 2 };
            break :blk children;
        } else if (node == 1) {
            const children = try alloc.create([2]f64);
            children.* = .{ 3, 4 };
            break :blk children;
        } else if (node == 2) {
            const children = try alloc.create([2]f64);
            children.* = .{ 5, 6 };
            break :blk children;
        } else if (node == 4) {
            const children = try alloc.create([2]f64);
            children.* = .{ 7, 8 };
            break :blk children;
        } else if (node == 6) {
            const children = try alloc.create([2]f64);
            children.* = .{ 9, 10 };
            break :blk children;
        } else {
            break :blk try alloc.create([0]f64);
        }
    };

    return OwningSliceIter(f64).fromOwnedSlice(alloc, children);
}

//        ____0____
//       /         \
//      1           2
//     / \         / \
//    3   4       5   6
//       / \         / \
//      7   8       9   10
test "minimax search float tree 3" {
    const cancel: std.atomic.Value(bool) = .init(false);
    const tree: Tree(f64) = .{
        .root = 0,
        .child_generator = floatTreeChildren3,
        .eval_fn = floatEval,
        .maximising = true,
    };
    var path = try minimaxSearch(std.testing.allocator, &cancel, f64, tree, 10);
    defer path.deinit(std.testing.allocator);
    try std.testing.expect(path.evaluation == 5.0);
}

fn floatTreeChildren4(alloc: std.mem.Allocator, node: f64) OOM(OwningIterator(f64)) {
    const children: []const f64 = blk: {
        if (node == 0) {
            const children = try alloc.create([2]f64);
            children.* = .{ -10, 10 };
            break :blk children;
        } else if (node == -10) {
            const children = try alloc.create([2]f64);
            children.* = .{ -11, -12 };
            break :blk children;
        } else if (node == 10) {
            const children = try alloc.create([1]f64);
            children.* = .{11};
            break :blk children;
        } else if (node == -11) {
            const children = try alloc.create([2]f64);
            children.* = .{ -20, -21 };
            break :blk children;
        } else if (node == 11) {
            const children = try alloc.create([2]f64);
            children.* = .{ 20, 21 };
            break :blk children;
        } else if (node == 20) {
            const children = try alloc.create([2]f64);
            children.* = .{ 30, 31 };
            break :blk children;
        } else {
            break :blk try alloc.create([0]f64);
        }
    };

    return OwningSliceIter(f64).fromOwnedSlice(alloc, children);
}

//         ____0____
//        /         \
//      -10          10
//      /  \         |
//   -11   -12       11
//   /  \           /  \
// -20  -21        20  21
//                /  \
//               30  31
test "minimax search float tree 4" {
    const cancel: std.atomic.Value(bool) = .init(false);
    const tree: Tree(f64) = .{
        .root = 0,
        .child_generator = floatTreeChildren4,
        .eval_fn = floatEval,
        .maximising = true,
    };
    var path = try minimaxSearch(std.testing.allocator, &cancel, f64, tree, 10);
    defer path.deinit(std.testing.allocator);
    try std.testing.expect(path.evaluation == 30.0);
}

fn floatTreeChildren5(alloc: std.mem.Allocator, node: f64) OOM(OwningIterator(f64)) {
    const children: []const f64 = blk: {
        if (node == 0) {
            const children = try alloc.create([3]f64);
            children.* = .{ 1, 2, 3 };
            break :blk children;
        } else if (node == 1) {
            const children = try alloc.create([1]f64);
            children.* = .{4};
            break :blk children;
        } else if (node == 2) {
            const children = try alloc.create([3]f64);
            children.* = .{ 5, 6, 7 };
            break :blk children;
        } else if (node == 3) {
            const children = try alloc.create([2]f64);
            children.* = .{ 8, 9 };
            break :blk children;
        } else {
            break :blk try alloc.create([0]f64);
        }
    };

    return OwningSliceIter(f64).fromOwnedSlice(alloc, children);
}

//         _____ 0______
//        /      |      \
//       1       2       3
//       |     / | \    / \
//       4    5  6  7  8   9
test "minimax search float tree 5" {
    const cancel: std.atomic.Value(bool) = .init(false);
    const tree: Tree(f64) = .{
        .root = 0,
        .child_generator = floatTreeChildren5,
        .eval_fn = floatEval,
        .maximising = true,
    };
    var path = try minimaxSearch(std.testing.allocator, &cancel, f64, tree, 10);
    defer path.deinit(std.testing.allocator);
    try std.testing.expect(path.evaluation == 8.0);
}
