//! Exercise the argument parser with a nested command. No handler contacts a server.
const std = @import("std");
const cli = @import("commander");

var calls: usize = 0;

fn capture(_: std.mem.Allocator, _: std.Io, _: *cli.Command) !void {
    calls += 1;
}

pub fn main(init: std.process.Init) !void {
    const gpa = init.gpa;
    const argv = try init.minimal.args.toSlice(init.arena.allocator());
    var output = std.Io.Writer.Allocating.init(gpa);
    defer output.deinit();
    var errors = std.Io.Writer.Allocating.init(gpa);
    defer errors.deinit();
    var program: cli.Command = .{
        .output = .{ .out = &output.writer, .err = &errors.writer },
    };
    defer program.deinit(gpa);
    _ = program.name("paperclipai").version(gpa, "0.0.0-test", .{}).exit_override(null);
    const activity = program.command(gpa, "activity", .{}).description("Activity log operations");
    const list = activity.command(gpa, "list", .{})
        .description("List company activity log entries")
        .required_option(gpa, "-C, --company-id <id>", "Company ID", .{})
        .option(gpa, "--agent-id <id>", "Filter by agent ID", .{})
        .option(gpa, "--entity-type <type>", "Filter by entity type", .{})
        .option(gpa, "--entity-id <id>", "Filter by entity ID", .{})
        .action(capture)
        .option(gpa, "-c, --config <path>", "Path to Paperclip config file", .{})
        .option(gpa, "-d, --data-dir <path>", "Paperclip data directory root (isolates state from ~/.paperclip)", .{})
        .option(gpa, "--context <path>", "Path to CLI context file", .{})
        .option(gpa, "--profile <name>", "CLI context profile name", .{})
        .option(gpa, "--api-base <url>", "Base URL for the Paperclip API", .{})
        .option(gpa, "--api-key <token>", "Bearer token for agent-authenticated calls", .{})
        .option(gpa, "--json", "Output raw JSON", .{});
    try program.check_definition();

    var buffer: [4096]u8 = undefined;
    var stdout = std.Io.File.stdout().writerStreaming(init.io, &buffer);
    const writer = &stdout.interface;
    var start: usize = 1;
    while (start <= argv.len) {
        var end = start;
        while (end < argv.len and !std.mem.eql(u8, argv[end], "::next::")) : (end += 1) {}
        calls = 0;
        output.writer.end = 0;
        errors.writer.end = 0;
        _ = program.parse(gpa, init.io, argv[start..end], .{ .from = .user }) catch |err| switch (err) {
            error.CommanderError => &program,
            else => return err,
        };
        const Entry = struct {
            key: []const u8,
            source: []const u8,
            text: ?[]const u8 = null,
            flag: ?bool = null,
        };
        const entries = try gpa.alloc(Entry, list.opts().count());
        defer gpa.free(entries);
        var options = list.opts().iterator();
        for (entries) |*entry| {
            const option = options.next().?;
            const key = option.key_ptr.*;
            entry.* = .{ .key = key, .source = @tagName(list.get_option_value_source(key).?) };
            switch (option.value_ptr.*) {
                .boolean => |value| entry.flag = value,
                .string => |value| entry.text = value,
                else => return error.UnexpectedOptionType,
            }
        }
        const stopped = program.exit_error;
        try std.json.Stringify.value(.{
            .calls = calls,
            .options = entries,
            .args = list.args.items,
            .out = output.written(),
            .err = errors.written(),
            .code = if (stopped) |reason| cli.code_text(reason.code) else null,
            .status = if (stopped) |reason| reason.exit_code else @as(u8, 0),
        }, .{}, writer);
        try writer.writeByte('\n');
        start = end + 1;
    }
    try writer.flush();
}
