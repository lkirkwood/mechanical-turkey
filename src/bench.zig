const std = @import("std");
const moves = @import("moves.zig");
const BoardMove = moves.BoardMove;
const Board = @import("Board.zig");

pub fn main(init: std.process.Init) !void {
    const alloc = init.arena.allocator();

    var args = try init.minimal.args.iterateAllocator(alloc);
    const progname = args.next();
    if (progname == null) {
        std.debug.panic("No command line arguments not even program name?\n", .{});
    }

    var depth: usize = 4;
    var expect_depth = false;
    while (args.next()) |arg| {
        if (expect_depth) {
            depth = std.fmt.parseUnsigned(usize, arg, 10) catch |err| {
                std.debug.print("Failed to parse depth argument \"{s}\" as integer.\n", .{arg});
                return err;
            };
            expect_depth = false;
        } else if (!expect_depth and std.mem.eql(u8, "--depth", arg) or std.mem.eql(u8, "-d", arg)) {
            expect_depth = true;
        } else {
            std.debug.print("Unexpected argument: {s}\n", .{arg});
            std.debug.print("Accepted arguments:\n", .{});
            std.debug.print(
                "--depth <uint> | -d <uint>  // optional depth to search move tree. default is 4.\n",
                .{},
            );
        }
    }

    if (expect_depth) {
        std.debug.panic("Expected depth since you gave one of `-d` or `--depth`.", .{});
    }

    // full search of tree up to `depth`
    var board = Board{};
    var current_level_board_moves: std.Deque(BoardMove) = .empty;
    try current_level_board_moves.pushBack(alloc, .{ .node = Board.startingBoard(), .move = .{ 'x', 'x', 'x', 'x' } });
    var next_level_board_moves: std.Deque(BoardMove) = .empty;

    var num_searched: usize = 0;
    var moves_arena = std.heap.ArenaAllocator.init(alloc);
    const moves_alloc = moves_arena.allocator();
    while (depth > 0) {
        while (current_level_board_moves.len > 0) {
            board = current_level_board_moves.popFront().?.node;

            const all_moves = try moves.allMoves(moves_alloc, board);
            while (all_moves.next()) |move_board| {
                try next_level_board_moves.pushBack(alloc, move_board);
                num_searched += 1;
            }
        }

        depth -= 1;
        current_level_board_moves.deinit(alloc);
        current_level_board_moves = next_level_board_moves;
        next_level_board_moves = .empty;

        if (!moves_arena.reset(.retain_capacity)) {
            std.debug.panic("Failed to reset move generation arena.", .{});
        }
    }

    std.debug.print("Searched {d} boards.", .{num_searched});
}
