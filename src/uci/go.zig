const std = @import("std");
const Board = @import("../Board.zig");
const search = @import("../search.zig");
const SearchPath = search.SearchPath;
const eval = @import("../eval.zig");
const moves = @import("../moves.zig");
const generics = @import("../generics.zig");
const Tree = generics.Tree;

const DEFAULT_MAX_DEPTH: usize = 10;

pub const SearchError = error{NoMovesFound};

/// A simple implementation of UCI's go command, with no concept of time.
/// Will return a search path starting at the given board and with at least
/// one more board. If the search couldn't find /any/ more boards, the
/// function will throw a NoMovesFound error.
///
/// TODO add ponder and searchmoves
pub fn go(
    alloc: std.mem.Allocator,
    cancel: *const std.atomic.Value(bool),
    board: Board,
    depth: ?usize,
) !SearchPath(Board, moves.UciMove) {
    var tree: Tree(Board, moves.UciMove) = .{
        .root = board,
        .child_generator = moves.allMoves,
        .eval_fn = eval.shannon,
        .maximising = board.white_active,
    };

    var path = search.minimaxSearch(
        alloc,
        cancel,
        Board,
        moves.UciMove,
        tree,
        [4]u8{ 'x', 'x', 'x', 'x' },
        depth orelse DEFAULT_MAX_DEPTH,
    );

    var last_depth = path.exploredDepth();
    while (!cancel.raw and (depth == null or depth.? > path.exploredDepth())) {
        const end = path.end();
        if (end == null) {
            std.debug.panic("Search path has no elements?", .{});
        }

        tree = tree.subtree(end.?.node);
        var pathExtension = search.minimaxSearch(
            alloc,
            cancel,
            Board,
            moves.UciMove,
            tree,
            end.?.move,
            depth orelse DEFAULT_MAX_DEPTH,
        );
        defer pathExtension.deinit(alloc);
        try path.extend(alloc, pathExtension);

        if (path.exploredDepth() == last_depth) {
            std.debug.print(
                "Unable to explore deeper than {d} with current memory constraints.\n",
                .{last_depth},
            );
            break;
        } else {
            last_depth = path.exploredDepth();
        }
    }

    if (path.node_moves.items.len < 2) {
        return SearchError.NoMovesFound;
    } else {
        return path;
    }
}

test "go depth 6 with 100MB from starting board" {
    const buf = try std.testing.allocator.alloc(u8, 100 * 1024 * 1024);
    defer std.testing.allocator.free(buf);
    var fba = std.heap.FixedBufferAllocator.init(buf);
    var arena = std.heap.ArenaAllocator.init(fba.allocator());

    const cancel = std.atomic.Value(bool).init(false);
    _ = try go(arena.allocator(), &cancel, Board.startingBoard(), 6);
}

// . . . . . . . .
// p . . p . . . .
// . . . . Q . . .
// . . . . . . . .
// . . . . . . . .
// . . . . . . . .
// . . . . . . . .
// . . . . . . . .
test "go depth 2 about to lose queen" {
    const buf = try std.testing.allocator.alloc(u8, 100 * 1024 * 1024);
    defer std.testing.allocator.free(buf);
    var fba = std.heap.FixedBufferAllocator.init(buf);
    var arena = std.heap.ArenaAllocator.init(fba.allocator());

    const cancel = std.atomic.Value(bool).init(false);
    const board = Board{
        .black_pawn = 0x900,
        .black_occupied = 0x900,
        .white_queen = 0x100000,
        .white_occupied = 0x100000,
    };
    std.debug.print("starting board:\n{s}", .{board.toString()});
    const path = try go(arena.allocator(), &cancel, board, 2);

    for (path.node_moves.items) |board_move| {
        std.debug.print("---------------", .{});
        std.debug.print("\n{s}", .{board_move.node.toString()});
        std.debug.print("{s}\n", .{board_move.move});
    }
}
