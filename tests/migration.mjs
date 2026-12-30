// Follow the local installation in the README using only the Zig toolchain.
// No shell commands from the documentation are evaluated.
import assert from "node:assert/strict"
import {execFileSync} from "node:child_process"
import {mkdirSync, mkdtempSync, readFileSync, rmSync, symlinkSync, writeFileSync} from "node:fs"
import {tmpdir} from "node:os"
import {join, resolve} from "node:path"

const root = resolve(import.meta.dirname, "..")
const read = name => readFileSync(join(root, name), "utf8")
const readme = read("README.md")
const guide = read("docs/migrating.md")
const section = readme.split("\n## Use the library in a project\n")[1]?.split("\n## ")[0]
assert.ok(section, "Missing README installation instructions")
assert.ok(guide.includes("(../README.md#use-the-library-in-a-project)"), "Broken migration link")
const blocks = [...section.matchAll(/^`{3}zig\n([\s\S]*?)^`{3}$/gm)].map(match => match[1].trim())
const local = blocks.find(s => s.startsWith(".commander ="))
const imports = blocks.find(s => s.startsWith("const dep ="))
const program = blocks.find(s => s.includes("pub fn main"))
assert.ok(local && imports && program, "Missing installation example")
assert.ok(guide.includes(local), "The guide and README use different dependency entries")

const scratch = mkdtempSync(join(tmpdir(), "commander-guide-"))
try {
  const cwd = join(scratch, "greeting")
  mkdirSync(cwd)
  symlinkSync(root, join(scratch, "commander-zig"), "dir")
  const zig = (...args) => execFileSync("zig", args, {cwd, encoding: "utf8"})
  zig("init")
  function edit(file, pattern, replacement) {
    const path = join(cwd, file)
    const source = readFileSync(path, "utf8")
    assert.match(source, pattern)
    writeFileSync(path, source.replace(pattern, replacement))
  }
  edit("build.zig.zon", /^ +\.dependencies = \.\{(\},)?$/m, (_, closed) =>
    "    .dependencies = .{\n        " + local + (closed ? "\n    }," : ""))
  edit("build.zig", /^ +const exe = b\.addExecutable\(\.\{\n[\s\S]*?^    \}\);$/m,
    declaration => declaration + "\n    " + imports.replaceAll("\n", "\n    "))
  const main = join(cwd, "src/main.zig")
  writeFileSync(main, program + "\n")
  assert.equal(zig("build", "run", "--", "-n", "Ada"), "Hello, Ada!\n")
  writeFileSync(main, program.replace("Hello,", "Welcome,") + "\n")
  assert.equal(zig("build", "run", "--", "--name=Ada"), "Welcome, Ada!\n")
  writeFileSync(main, program + "\n")
  assert.equal(zig("build", "run", "--", "-n", "Ada"), "Hello, Ada!\n")
  console.log("Verified the migration link, local dependency, greeting and rollback")
} finally {
  rmSync(scratch, {recursive: true, force: true})
}
