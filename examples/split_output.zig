const std = @import("std");
const assert = std.debug.assert;

/// Both split examples keep an omitted separator distinct from an empty one.
pub fn print_split(
    writer: *std.Io.Writer,
    text: []const u8,
    separator: ?[]const u8,
    limit: ?usize,
) std.Io.Writer.Error!void {
    var count: usize = 0;
    const count_max = limit orelse std.math.maxInt(usize);
    try writer.writeByte('[');
    if (separator) |separator_text| {
        if (separator_text.len == 0) {
            count = try write_units(writer, text, count_max);
        } else {
            var pieces = std.mem.splitSequence(u8, text, separator_text);
            while (pieces.next()) |piece| {
                if (count == count_max) {
                    break;
                }
                try write_list_item(writer, piece, count);
                count += 1;
            }
        }
    } else {
        if (count_max > 0) {
            try write_list_item(writer, text, count);
            count += 1;
        }
    }
    if (count > 0) {
        try writer.writeByte(' ');
    }
    try writer.writeAll("]\n");
    assert(count <= count_max);
}

//
// Writes one string of a JavaScript array as `console.log` shows it: quoted, and after a comma
// unless it is the first, whose position `index` gives.
//
pub fn write_list_item(
    writer: *std.Io.Writer,
    item: []const u8,
    index: usize,
) std.Io.Writer.Error!void {
    if (index > 0) {
        try writer.writeByte(',');
    }
    try writer.print(" '{s}'", .{item});
}

/// JavaScript splits at UTF-16 code units when the separator is empty. The
/// terminal needs escaped surrogate halves, not individual bytes of UTF-8.
fn write_units(writer: *std.Io.Writer, text: []const u8, limit: usize) std.Io.Writer.Error!usize {
    var count: usize = 0;
    var rest = text;
    while (rest.len != 0 and count < limit) {
        const size = std.unicode.utf8ByteSequenceLength(rest[0]) catch 0;
        const width = @min(size, rest.len);
        const scalar = if (width != 0 and width == size) std.unicode.utf8Decode(rest[0..width]) catch null else null;
        if (scalar) |point| {
            if (point <= 0xffff) {
                try write_list_item(writer, rest[0..width], count);
            } else {
                const offset = point - 0x10000;
                if (count > 0) try writer.writeByte(',');
                try writer.print(" '\\u{x:0>4}'", .{0xd800 + (offset >> 10)});
                if (count + 1 < limit) {
                    try writer.print(", '\\u{x:0>4}'", .{0xdc00 + (offset & 0x3ff)});
                    count += 1;
                }
            }
            rest = rest[width..];
        } else {
            try write_list_item(writer, "�", count);
            rest = rest[1..];
        }
        count += 1;
    }
    return count;
}
