//
// The smallest useful program: a boolean option, an option that takes a value and one
// command-argument, read after the parse instead of in an action. It is the Zig port of the
// commander.js example split.js, the first example in the commander.js README Quick Start.
//
//   $ split -s - --fits a-b-c
//   error: unknown option '--fits'
//   (Did you mean --first?)
//
//   $ split -s - --first a-b-c
//   [ 'a' ]
//
//   $ split --separator=, a,b,c
//   [ 'a', 'b', 'c' ]
//

const std = @import("std");
const commander = @import("commander");

const assert = std.debug.assert;

//
// Declares the options and the argument, parses the command line, then prints the argument split
// on the separator. Exits with the code commander chose when the parse stops for help or an error.
//
pub fn main(init: std.process.Init) !void {
    const gpa = init.gpa;
    const argv = try init.minimal.args.toSlice(init.arena.allocator());

    var stdout_buffer: [4096]u8 = undefined;
    var stdout_writer = std.Io.File.stdout().writerStreaming(init.io, &stdout_buffer);
    var stderr_buffer: [4096]u8 = undefined;
    var stderr_writer = std.Io.File.stderr().writerStreaming(init.io, &stderr_buffer);

    //
    // The commander.js example uses the `program` the package exports.
    //
    const program = &commander.program;
    defer program.deinit(gpa);

    program.output = .{
        .out = &stdout_writer.interface,
        .err = &stderr_writer.interface,
    };
    _ = program
        .option(gpa, "--first", "", .{})
        .option(gpa, "-s, --separator <char>", "", .{})
        .argument(gpa, "<string>", "", .{});

    _ = try program.parse(gpa, init.io, argv, .{});

    assert(program.args.items.len == 1);
    var limit: ?usize = null;
    if (program.get_option_value("first") != null) {
        limit = 1;
    }
    var separator: ?[]const u8 = null;
    if (program.get_option_value("separator")) |separator_value| {
        separator = separator_value.string;
    }
    const stdout = &stdout_writer.interface;
    try print_split(stdout, program.args.items[0], separator, limit);
    try stdout.flush();
}

pub const print_split = @import("split_output.zig").print_split;
pub const write_list_item = @import("split_output.zig").write_list_item;

test {
    _ = @import("split.test.zig");
}
