#!/bin/sh
# Multiple programs may inherit one seekable stdout from a shell group.
set -eu
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
bin=./zig-out/bin/split
{
    "$bin" --first -s - a-b
    "$bin" --first -s - c-d
} >"$tmp/out"
"$bin" --first -s - a-b >>"$tmp/out"
cat >"$tmp/expected" <<'EXPECTED'
[ 'a' ]
[ 'c' ]
[ 'a' ]
EXPECTED
diff -u "$tmp/expected" "$tmp/out"

# The diagnostic must also preserve a prior writer's bytes.
{
    echo 'previous diagnostic' >&2
    status=0
    "$bin" -s - --fits a-b >"$tmp/stdout" || status=$?
    test "$status" -eq 1
    test ! -s "$tmp/stdout"
} 2>"$tmp/err"
cat >"$tmp/expected-err" <<'EXPECTED'
previous diagnostic
error: unknown option '--fits'
(Did you mean --first?)
EXPECTED
diff -u "$tmp/expected-err" "$tmp/err"
