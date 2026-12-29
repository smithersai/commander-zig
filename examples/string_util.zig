//
// A program with two subcommands, `split` and `join`, with descriptions for the help. It is the
// Zig port of the commander.js example string-util.js, which the commander.js README uses for its
// Quick Start.
//
//   $ string_util
//   Usage: string-util [options] [command]
//
//   CLI to some JavaScript string utilities
//
//   Options:
//     -V, --version                output the version number
//     -h, --help                   display help for command
//
//   Commands:
//     split [options] <string>     Split a string into substrings and display as an
//                                  array.
//     join [options] <strings...>  Join the command-arguments into a single string
//     help [command]               display help for command
//
//   $ string_util help split
//   Usage: string-util split [options] <string>
//
//   Split a string into substrings and display as an array.
//
//   Arguments:
//     string                  string to split
//
//   Options:
//     --first                 display just the first substring
//     -s, --separator <char>  separator character (default: ",")
//     -h, --help              display help for command
//
//   $ string_util split --separator=- a-b-c
//   [ 'a', 'b', 'c' ]
//
//   $ string_util split --first a,b,c
//   [ 'a' ]
//
//   $ string_util join a b c d
//   a,b,c,d
//

const std = @import("std");
const commander = @import("commander");

const assert = std.debug.assert;

//
// Declares the program and its subcommands, parses the command line and exits with the code
// commander chose when the parse stops for help, the version or an error.
//
pub fn main(init: std.process.Init) !void {
    const gpa = init.gpa;
    const argv = try init.minimal.args.toSlice(init.arena.allocator());

    var stdout_buffer: [4096]u8 = undefined;
    var stdout_writer = std.Io.File.stdout().writerStreaming(init.io, &stdout_buffer);
    var stderr_buffer: [4096]u8 = undefined;
    var stderr_writer = std.Io.File.stderr().writerStreaming(init.io, &stderr_buffer);

    var program: commander.Command = .{};
    defer program.deinit(gpa);

    program.output = .{
        .out = &stdout_writer.interface,
        .err = &stderr_writer.interface,
    };
    _ = program
        .name("string-util")
        .description("CLI to some JavaScript string utilities")
        .version(gpa, "0.8.0", .{});

    _ = program.command(gpa, "split", .{})
        .description("Split a string into substrings and display as an array.")
        .argument(gpa, "<string>", "string to split", .{})
        .option(gpa, "--first", "display just the first substring", .{})
        .option(gpa, "-s, --separator <char>", "separator character", .{
            .default = .{
                .string = ",",
            },
        })
        .action(split_action);

    _ = program.command(gpa, "join", .{})
        .description("Join the command-arguments into a single string")
        .argument(gpa, "<strings...>", "one or more strings", .{})
        .option(gpa, "-s, --separator <char>", "separator character", .{
            .default = .{
                .string = ",",
            },
        })
        .action(join_action);

    _ = try program.parse(gpa, init.io, argv, .{});
}

//
// Runs `split`: prints the string argument split on `--separator`, keeping only the first
// substring when `--first` is given.
//
pub fn split_action(
    gpa: std.mem.Allocator,
    io: std.Io,
    command: *commander.Command,
) anyerror!void {
    _ = gpa;
    _ = io;
    assert(command.processed_args.items.len == 1);

    const text = command.processed_args.items[0].?.string;
    const separator = command.get_option_value("separator").?.string;
    var limit: ?usize = null;
    if (command.get_option_value("first")) |first| {
        if (first.boolean) {
            limit = 1;
        }
    }
    const writer = command.output.out.?;
    try print_split(writer, text, separator, limit);
    try writer.flush();
}

//
// Runs `join`: prints the string arguments joined with `--separator`.
//
pub fn join_action(
    gpa: std.mem.Allocator,
    io: std.Io,
    command: *commander.Command,
) anyerror!void {
    _ = gpa;
    _ = io;
    assert(command.processed_args.items.len == 1);

    const strings = command.processed_args.items[0].?.list;
    assert(strings.len > 0);
    const separator = command.get_option_value("separator").?.string;
    const writer = command.output.out.?;
    for (strings, 0..) |each_string, index| {
        if (index > 0) {
            try writer.writeAll(separator);
        }
        try writer.writeAll(each_string.string);
    }
    try writer.writeByte('\n');
    try writer.flush();
}

pub const print_split = @import("split_output.zig").print_split;
pub const write_list_item = @import("split_output.zig").write_list_item;

test {
    _ = @import("string_util.test.zig");
}
