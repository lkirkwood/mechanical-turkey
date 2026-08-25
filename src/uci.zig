const std = @import("std");
const Board = @import("Board.zig");
const go = @import("uci/go.zig").go;

fn startsWith(string: []const u8, prefix: []const u8) bool {
    return string.len >= prefix.len and std.mem.eql(u8, prefix, string[0..prefix.len]);
}

fn skipSpaces(string: []const u8) []const u8 {
    var remaining = string;
    while (remaining.len > 0 and remaining[0] == ' ') {
        remaining = remaining[1..];
    }

    return remaining;
}

/// Return a Board from a position command.
fn boardPosition(position: []u8) !Board {
    var cmd = skipSpaces(position);
    var board = Board.startingBoard();
    if (startsWith(cmd, "startpos")) {
        cmd = position[8..];
    } else if (startsWith(cmd, "fen ")) {
        const board_from_pos = Board.fromUciPosition(cmd[4..]);
        board = board_from_pos.board;
        const remainder = board_from_pos.remaining_pos;

        if (remainder == null) {
            return board;
        }

        cmd = remainder.?;
    }

    cmd = skipSpaces(cmd);
    if (startsWith(cmd, "moves ")) {
        cmd = cmd[6..];
        while (cmd.len >= 4) {
            _ = try board.uciMove(cmd[0..4]);
            cmd = skipSpaces(cmd[4..]);
        }
    }

    return board;
}

/// Serve a UCI engine by receiving commands via `rx` and sending responses via `tx`.
/// Set `cancel` to stop the engine and return.
pub fn serve(
    alloc: std.mem.Allocator,
    rx: *std.Io.Reader,
    tx: *std.Io.Writer,
    cancel: *const std.atomic.Value(bool),
) !void {
    var input = try std.Io.Writer.Allocating.initCapacity(alloc, 1024);
    defer input.deinit();

    var board = Board.startingBoard();
    // 1GB for now
    const search_buf = try alloc.alloc(u8, 1024 * 1024 * 1024);
    defer alloc.free(search_buf);
    var search_fba = std.heap.FixedBufferAllocator.init(search_buf);
    var search_arena = std.heap.ArenaAllocator.init(search_fba.allocator());
    while (!cancel.load(std.builtin.AtomicOrder.monotonic)) {
        _ = rx.streamDelimiter(&input.writer, '\n') catch |err| switch (err) {
            std.Io.Reader.Error.EndOfStream => continue,
            else => return err,
        };
        rx.toss(1); // drop newline
        defer input.clearRetainingCapacity();
        const cmd = input.written();

        if (startsWith(cmd, "uci")) {
            try tx.writeAll("id name mechanical turkey\n");
            try tx.writeAll("uciok\n");
            try tx.flush();
        } else if (startsWith(cmd, "isready")) {
            try tx.writeAll("readyok\n");
            try tx.flush();
        } else if (startsWith(cmd, "position")) {
            if (boardPosition(cmd[9..])) |newBoard| {
                board = newBoard;
            } else |err| {
                std.debug.print("Invalid position command! {s}\n", .{@errorName(err)});
            }
        } else if (startsWith(cmd, "printboard")) {
            try tx.writeAll(&board.toString());
            try tx.writeAll("\n");
            try tx.flush();
        } else if (startsWith(cmd, "go")) {
            var path = go(search_arena.allocator(), cancel, board, 6) catch |err| {
                std.debug.print("Search hit an error: {s}\n", .{@errorName(err)});
                return;
            };
            defer path.deinit(search_arena.allocator());
            defer _ = search_arena.reset(.retain_capacity);

            std.debug.print(
                "Next move should be: {s}\n",
                .{path.node_moves.items[1].move},
            );
            std.debug.print(
                "Next board should be: \n{s}\n",
                .{path.node_moves.items[1].node.toString()},
            );

            try tx.writeAll("bestmove ");
            try tx.writeAll(&path.node_moves.items[1].move);
            try tx.writeAll("\n");
            try tx.flush();
        } else if (startsWith(cmd, "stop")) {
            return;
        }
    }
}

// Tests

const test_io = std.testing.io;
const test_alloc = std.testing.allocator;
const expectEq = std.testing.expectEqual;

const TestCtx = struct {
    expected_content: []u8,
    input_file: std.Io.File,
    input_read_buf: []u8,
    input_reader: std.Io.File.Reader,
    input_write_buf: []u8,
    input_writer: std.Io.File.Writer,
    output_file: std.Io.File,
    output_read_buf: []u8,
    output_reader: std.Io.File.Reader,
    output_write_buf: []u8,
    output_writer: std.Io.File.Writer,
    output: std.Io.Writer.Allocating,
    cancel: std.atomic.Value(bool),
    thread: std.Thread,

    const ThisCtx = @This();

    fn sendCmd(self: *ThisCtx, cmd: []const u8) !void {
        try std.Io.sleep(test_io, std.Io.Duration.fromMilliseconds(10), std.Io.Clock.real);
        try self.input_writer.interface.writeAll(cmd);
        try self.input_writer.interface.writeAll("\n");
        try self.input_writer.interface.flush();
    }

    fn assertOutput(self: *ThisCtx) !void {
        self.thread.join();
        _ = try self.output_reader.interface.stream(&self.output.writer, .unlimited);

        defer self.output.clearRetainingCapacity();
        try std.testing.expect(std.mem.eql(u8, self.expected_content, self.output.written()));
    }

    fn cleanup(self: *ThisCtx) void {
        test_alloc.free(self.expected_content);
        self.input_file.close(test_io);
        test_alloc.free(self.input_read_buf);
        test_alloc.free(self.input_write_buf);
        self.output_file.close(test_io);
        test_alloc.free(self.output_read_buf);
        test_alloc.free(self.output_write_buf);
        self.output.deinit();
        test_alloc.destroy(self);
    }
};

fn testCtx(test_name: []const u8) !*TestCtx {
    const expected_path = try std.fmt.allocPrint(test_alloc, "test/{s}", .{test_name});
    defer test_alloc.free(expected_path);
    const expected_content = try std.Io.Dir.cwd().readFileAlloc(
        test_io,
        expected_path,
        test_alloc,
        .unlimited,
    );

    const input_path = try std.fmt.allocPrint(test_alloc, "test/{s}_in", .{test_name});
    defer test_alloc.free(input_path);
    var input_file = try std.Io.Dir.cwd().createFile(test_io, input_path, .{ .read = true });

    const input_read_buf = try test_alloc.alloc(u8, 1024);
    const input_reader = input_file.reader(test_io, input_read_buf);

    const input_write_buf = try std.testing.allocator.alloc(u8, 1024);
    const input_writer = input_file.writer(test_io, input_write_buf);

    const output_path = try std.fmt.allocPrint(test_alloc, "test/{s}_out", .{test_name});
    defer test_alloc.free(output_path);
    var output_file = try std.Io.Dir.cwd().createFile(
        test_io,
        output_path,
        .{ .read = true },
    );

    const output_read_buf = try std.testing.allocator.alloc(u8, 1024);
    const output_reader = output_file.reader(test_io, output_read_buf);
    const output = try std.Io.Writer.Allocating.initCapacity(test_alloc, 1024);

    const output_write_buf = try std.testing.allocator.alloc(u8, 1024);
    const output_writer = output_file.writer(test_io, output_write_buf);

    const cancel = std.atomic.Value(bool).init(false);

    var ctx: *TestCtx = try std.testing.allocator.create(TestCtx);
    ctx.* = .{
        .expected_content = expected_content,
        .input_file = input_file,
        .input_read_buf = input_read_buf,
        .input_reader = input_reader,
        .input_write_buf = input_write_buf,
        .input_writer = input_writer,
        .output_file = output_file,
        .output_read_buf = output_read_buf,
        .output_reader = output_reader,
        .output = output,
        .output_write_buf = output_write_buf,
        .output_writer = output_writer,
        .cancel = cancel,
        .thread = undefined,
    };

    const thread = try std.Thread.spawn(.{}, serve, .{
        test_alloc,
        &ctx.input_reader.interface,
        &ctx.output_writer.interface,
        &ctx.cancel,
    });
    ctx.thread = thread;

    return ctx;
}

test "uci serve" {
    var ctx = try testCtx("uci_serve");
    defer ctx.cleanup();

    try ctx.sendCmd("uci");
    try ctx.sendCmd("isready");
    try ctx.sendCmd("position startpos");
    try ctx.sendCmd("printboard");
    try ctx.sendCmd("stop");

    try ctx.assertOutput();
}

test "uci startpos e2e4" {
    var ctx = try testCtx("uci_startpos_e2e4");
    defer ctx.cleanup();

    try ctx.sendCmd("uci");
    try ctx.sendCmd("isready");
    try ctx.sendCmd("position startpos moves e2e4");
    try ctx.sendCmd("printboard");
    try ctx.sendCmd("stop");

    try ctx.assertOutput();
}

test "uci bongcloud fen" {
    var ctx = try testCtx("uci_bongcloud_fen");
    defer ctx.cleanup();

    try ctx.sendCmd("uci");
    try ctx.sendCmd("isready");
    try ctx.sendCmd("position fen rnbqkbnr/pppp1ppp/8/4p3/4P3/8/PPPPKPPP/RNBQ1BNR b kq - 0 1");
    try ctx.sendCmd("printboard");
    try ctx.sendCmd("stop");

    try ctx.assertOutput();
}
