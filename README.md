# Commander for Zig

Declare options, arguments and nested commands, then parse them in a native program. Help, validation and error messages follow Commander.js 15.1.0. The library has no runtime dependency on Node or npm.

This is a Zig 0.17.1 fork of [Ashley Davis’s port](https://github.com/ashleydavis/commander-zig/tree/737cf11a3d529780b93e222eb275fd82b35e0d23). The [changelog](CHANGELOG.md) covers the changes. The supported test environment is x86-64 Linux. Start with Git and Zig 0.17.1. The JavaScript comparison also needs Node 24.22.2 and npm.

## Try the parser

In an empty working directory, run the following commands.

```sh
git clone https://github.com/smithersai/commander-zig.git
cd commander-zig
zig version
zig build run-example-split -- -s - --first a-b-c
```

Expect Zig `0.17.1` and one line of output from the example.

```text
[ 'a' ]
```

The first `--` tells Zig where the program arguments begin. The command also installs the example, so you can check a bad option without another build.

```sh
./zig-out/bin/split -s - --fits a-b-c
```

Expect exit status 1, empty stdout and this diagnostic on stderr.

```text
error: unknown option '--fits'
(Did you mean --first?)
```

Confirm recovery with `./zig-out/bin/split --separator=, a,b,c`. It should exit successfully and print `[ 'a', 'b', 'c' ]`.

## Use the library in a project

Create a sibling directory for the consumer. Keep this clone in place while building it.

```sh
cd ..
mkdir greeting
cd greeting
zig init
```

Add the following entry to the `.dependencies` block in the consumer's `build.zig.zon`.

```zig
.commander = .{ .path = "../commander-zig" },
```

In `build.zig`, insert these lines immediately after the declaration of `exe`.

```zig
const dep = b.dependency("commander", .{ .target = target, .optimize = optimize });
exe.root_module.addImport("commander", dep.module("commander"));
```

Replace `src/main.zig` with this program.

```zig
const std = @import("std");
const cli = @import("commander");

pub fn main(init: std.process.Init) !void {
    const argv = try init.minimal.args.toSlice(init.arena.allocator());
    var out_buffer: [1024]u8 = undefined;
    var err_buffer: [1024]u8 = undefined;
    var out = std.Io.File.stdout().writerStreaming(init.io, &out_buffer);
    var err = std.Io.File.stderr().writerStreaming(init.io, &err_buffer);
    var app: cli.Command = .{};
    defer app.deinit(init.gpa);
    app.output = .{ .out = &out.interface, .err = &err.interface };
    _ = app.required_option(init.gpa, "-n, --name <person>", "Who to greet", .{});
    _ = try app.parse(init.gpa, init.io, argv, .{});
    try out.interface.print("Hello, {s}!\n", .{app.get_option_value("name").?.string});
    try out.interface.flush();
}
```

Run `zig build run -- -n Ada` and expect `Hello, Ada!` on stdout. Change `Hello,` to `Welcome,` in the program and run `zig build run -- --name=Ada`. Expect `Welcome, Ada!`. Restore the original source and repeat the first command to verify the rollback.

### Pin the dependency

A local path follows uncommitted changes. To share a reproducible build, first ensure the sibling checkout is clean and its commit is published in `smithersai/commander-zig`. From `greeting`, remove the local `.commander` entry from `build.zig.zon`, leaving the `.dependencies` block in place. Then run these commands.

```sh
rev=$(git -C ../commander-zig rev-parse HEAD)
zig fetch --save=commander "https://github.com/smithersai/commander-zig/archive/$rev.tar.gz"
zig build run -- -n Ada
```

Expect `Hello, Ada!` again. Review and commit the new URL and hash in the consumer’s `build.zig.zon`. The `build.zig` import stays the same. To resume local development, replace the URL and hash entry with the earlier `.path` entry and rebuild.

If Zig cannot find the module, check the sibling directory and the module name in both build files. A change of compiler can also require rebuilding the executable. To remove this example, leave the scratch project, remove only the `greeting` directory you created, and return to `commander-zig`.

## Compatibility

The [comparison](tests/parity/compare.mjs) exercises a nested activity-list command. It checks option values, their order and source, action counts, arguments, both output streams, error codes and exit status. It includes a second parse on the same program. Commander 13.1.0 differs on excess arguments and the treatment of a trailing `-5`. Keep older callers on their existing parser until those differences are resolved.

Actions and hooks are synchronous. Standalone executable subcommands are unsupported. See [API mapping and limits](docs/faithfulness.md) before porting a handler. The comparisons exercise parsing only. They never contact an application server.

## Example walkthroughs

You write code to describe your command line interface.
Commander looks after parsing the arguments into options and command-arguments,
displays usage errors for problems and implements a help system.

Commander is strict and displays an error for unrecognised options.
The two most used option types are a boolean option and an option which takes its value from the following argument.

Example file: [split.zig](examples/split.zig)

```zig
const std = @import("std");
const commander = @import("commander");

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
        .option(gpa, "--first", "", .{})
        .option(gpa, "-s, --separator <char>", "", .{})
        .argument(gpa, "<string>", "", .{});

    _ = try program.parse(gpa, init.io, argv, .{});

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

// ...print_split, which prints the substrings as a JavaScript array, is in examples/split_output.zig...
```

```console
$ split -s - --fits a-b-c
error: unknown option '--fits'
(Did you mean --first?)
$ split -s - --first a-b-c
[ 'a' ]
```

The output writers, `deinit` and the `try` on `parse` appear in every program. [Declaring _program_ variable](docs/guide.md#declaring-program-variable) explains them.

Here is a more complete program using a subcommand and with descriptions for the help. In a multi-command program, you have an action handler for each command.

Example file: [string_util.zig](examples/string_util.zig)

```zig
    // ...writers and program as in split.zig...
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

    _ = try program.parse(gpa, init.io, argv, .{});
}

pub fn split_action(
    gpa: std.mem.Allocator,
    io: std.Io,
    command: *commander.Command,
) anyerror!void {
    _ = gpa;
    _ = io;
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
```

```console
$ string_util help split
Usage: string-util split [options] <string>

Split a string into substrings and display as an array.

Arguments:
  string                  string to split

Options:
  --first                 display just the first substring
  -s, --separator <char>  separator character (default: ",")
  -h, --help              display help for command

$ string_util split --separator=- a-b-c
[ 'a', 'b', 'c' ]
```

More samples can be found in the [examples](examples/) directory. `zig build examples` builds them into `zig-out/bin`. `zig build run-example-<name> -- <arguments>` builds one and runs it, for example `zig build run-example-split -- --separator=, a,b,c`.

## Documentation

- [User guide](docs/guide.md): every feature, from "Declaring _program_ variable" to the end of the commander.js README.
- [Faithfulness](docs/faithfulness.md): how closely this port follows commander.js, how its API maps to Zig and what it does not support.
- [Options in depth](docs/options-in-depth.md): options taking varying arguments.
- [Help in depth](docs/help-in-depth.md): configuring help output.
- [Parsing and hooks](docs/parsing-and-hooks.md): the parsing life cycle and hooks.
- [Terminology](docs/terminology.md): the terms these docs use.
- [Deprecated](docs/deprecated.md): the features commander.js deprecates and their Zig form, where the port has one.
- [Release policy](docs/release-policy.md): how this port is versioned.
- [Migrating from another commander port](docs/migrating.md): moving a program from a hand-written port or a commander.js translation onto this library.
- [Upgrading from commander.js](docs/upgrading.md): the commander.js commit this port follows and how to bring in later changes.
- [Development](docs/development.md): the layout of the repository, running the tests and measuring coverage.
- [Coverage](docs/coverage.md): measuring coverage with kcov and the 100% check.
- [Examples](examples/): a runnable program for each feature.

## Testing

From the repository root, run the native suite, the migration walkthrough and the independent parser comparison. The walkthrough creates a temporary sibling checkout layout, builds the README example and tests the edit and rollback.

```sh
zig build test --summary all
zig build test -Doptimize=ReleaseSafe --summary all
node tests/migration.mjs
npm ci --prefix tests/parity --ignore-scripts --no-fund --no-audit
zig build parity
```

Expect 608 tests to pass without skips in each mode on x86-64 Linux. The comparison prints the following line.

```text
Matched 35 Commander 15 parses and verified 3 differences from Commander 13
```

[Maintainer instructions](docs/development.md) include the optional [kcov check](docs/coverage.md). To clean up after the walkthrough in a fresh clone, remove `tests/parity/node_modules`, `.zig-cache` and `zig-out`. Check that `git status --short` is empty.

## License

[MIT](LICENSE). This fork retains the original license and commit history.
