// Run an offline parser oracle. Neither implementation loads a CLI config or calls an API.
import assert from "node:assert/strict";
import { isDeepStrictEqual } from "node:util";
import { spawnSync } from "node:child_process";
import { readFileSync } from "node:fs";
import { Command as V13 } from "commander13";
import { Command as V15 } from "commander15";

const binary = process.argv[2];
assert.ok(binary, "Pass the native parser executable as the first argument");
for (const version of ["13.1.0", "15.1.0"]) {
  const path = "./node_modules/commander" + version.slice(0, 2) + "/package.json";
  assert.equal(JSON.parse(readFileSync(new URL(path, import.meta.url))).version, version);
}

function register(program) {
  const activity = program.command("activity").description("Activity log operations");
  return activity.command("list")
    .description("List company activity log entries")
    .requiredOption("-C, --company-id <id>", "Company ID")
    .option("--agent-id <id>", "Filter by agent ID")
    .option("--entity-type <type>", "Filter by entity type")
    .option("--entity-id <id>", "Filter by entity ID")
    .option("-c, --config <path>", "Path to Paperclip config file")
    .option("-d, --data-dir <path>", "Paperclip data directory root (isolates state from ~/.paperclip)")
    .option("--context <path>", "Path to CLI context file")
    .option("--profile <name>", "CLI context profile name")
    .option("--api-base <url>", "Base URL for the Paperclip API")
    .option("--api-key <token>", "Bearer token for agent-authenticated calls")
    .option("--json", "Output raw JSON");
}

function reference(Command, sequence) {
  let out, err, calls;
  const program = new Command().name("paperclipai").version("0.0.0-test").exitOverride()
    .configureOutput({
      writeOut: text => { out += text; },
      writeErr: text => { err += text; },
      getOutHelpWidth: () => 80,
      getErrHelpWidth: () => 80,
      getOutHasColors: () => false,
      getErrHasColors: () => false,
    });
  const list = register(program).action(() => { calls++; });
  return sequence.map(argv => {
    calls = 0;
    out = err = "";
    let code = null, status = 0;
    try {
      program.parse(argv, { from: "user" });
    } catch (error) {
      if (!error.code?.startsWith("commander.")) throw error;
      code = error.code;
      status = error.exitCode;
    }
    const options = Object.entries(list.opts()).map(([key, value]) => {
      assert.ok(["boolean", "string"].includes(typeof value));
      return {
        key, source: list.getOptionValueSource(key),
        text: typeof value === "string" ? value : null,
        flag: typeof value === "boolean" ? value : null,
      };
    });
    return { calls, options, args: [...list.args], out, err, code, status };
  });
}

function native(sequence) {
  const args = sequence.flatMap((argv, i) => i ? ["::next::", ...argv] : argv);
  const result = spawnSync(binary, args, { encoding: "utf8", timeout: 5000 });
  assert.ifError(result.error);
  assert.equal(result.status, 0, result.stderr);
  assert.equal(result.stderr, "");
  return result.stdout.trimEnd().split("\n").map(line => JSON.parse(line));
}

const list = (...args) => ["activity", "list", ...args];
const vectors = [
  [], ["-C"], ["-C", "c1"], ["-Cc1", "-c", "cfg", "--json"], ["-C=c1"],
  ["--company-id="], ["--company-id", ""], ["-C", "a", "-C", "b"],
  ["-C", "c1", "--agent-id", "--json"], ["-C", "c1", "--agent-id", "-5"],
  ["-C", "c1", "--agent-id", "-V"], ["-C", "c1", "--agent-id"],
  ["--company", "c1"], ["--help"], ["-h"], ["-C", "c1", "--json=true"],
  ["-C", "c1", "extra"], ["-C", "c1", "--", "--json"], ["--", "-C", "c1"],
  ["-C", "c1", "-5"], ["-C", "c1", "--json", "--json"],
  ["--entity-id=42", "-C", "c1", "--entity-type", "A B", "--agent-id", "✨"],
  ["--profile", "demo", "-d", "demo data", "--context", "context.json",
    "--api-base", "https://example.invalid", "--api-key", "synthetic", "-Cc2", "--json"],
  ["-C", "c1", "--agent-ix", "foo"], ["--json", "-C", "c1", "--"],
  ["-C", "c1", "--profile", "a=b"], ["-C", "c1", "--config=one\ntwo"],
  ["-C", "c1", "--version"], ["--help", "-C"], ["-C", "--help"],
];
const sequences = vectors.map(args => [list(...args)]);
sequences.push(
  [["activity", "lsit"]], [["activity", "--help"]], [["-V"]],
  [list("-C", "a", "--agent-id", "x", "--json"), list("-C", "b")],
);
let count = 0;
const deltas = [];
for (const sequence of sequences) {
  const result = native(sequence);
  const current = reference(V15, sequence);
  const older = reference(V13, sequence);
  try {
    assert.deepEqual(result, current);
  } catch (error) {
    console.error("Parser difference", JSON.stringify(sequence), error.message.slice(0, 1100));
    process.exitCode = 1;
  }
  if (!isDeepStrictEqual(current, older)) {
    deltas.push({ sequence, fields: Object.keys(current[0]).filter(k =>
      current.some((row, i) => !isDeepStrictEqual(row[k], older[i][k]))) });
  }
  count += sequence.length;
}
assert.equal(count, 35);
assert.deepEqual(deltas, [
  { sequence: [list("-C", "c1", "extra")], fields: ["err"] },
  { sequence: [list("-C", "c1", "--", "--json")], fields: ["err"] },
  { sequence: [list("-C", "c1", "-5")], fields: ["err", "code"] },
]);
if (!process.exitCode) {
  console.log("Matched 35 Commander 15 parses and verified 3 differences from Commander 13");
}
