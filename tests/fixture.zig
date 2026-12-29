/// Generate long example descriptions and test inputs at compile time.
pub fn repeat(comptime text: []const u8, comptime count: usize) *const [text.len * count]u8 {
    return comptime blk: {
        const copies: [count][text.len]u8 = @splat(text[0..text.len].*);
        const bytes: [text.len * count]u8 = @bitCast(copies);
        break :blk &bytes;
    };
}
