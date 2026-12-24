import assert from "node:assert/strict";
import { execFileSync, spawnSync } from "node:child_process";
import { mkdirSync, mkdtempSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { afterEach, beforeEach, test } from "node:test";
import { fileURLToPath } from "node:url";

const script = fileURLToPath(new URL("../skills/06-quality-security/qa-verifier/scripts/approvals.mjs", import.meta.url));

let repo;
const git = (...args) => execFileSync("git", args, { cwd: repo, encoding: "utf8", stdio: ["ignore", "pipe", "pipe"] }).trim();
const write = (path, content) => writeFileSync(join(repo, path), content);
const commit = (message) => {
  git("add", "--all");
  git("commit", "--quiet", "--message", message);
  return git("rev-parse", "HEAD");
};
/** Exit code of the script; the output is attached to the assertion message through `run.output`. */
const run = (args, cwd = repo) => {
  const result = spawnSync(process.execPath, [script, ...args], { cwd, encoding: "utf8" });
  run.output = result.stdout + result.stderr;
  return result.status;
};
const expectExit = (code, args, cwd) => assert.equal(run(args, cwd), code, run.output);

beforeEach(() => {
  repo = mkdtempSync(join(tmpdir(), "approvals-test-"));
  git("init", "--quiet", "--initial-branch=main");
  git("config", "user.name", "test");
  git("config", "user.email", "test@example.com");
  git("config", "commit.gpgsign", "false");
  mkdirSync(join(repo, "docs"));
  mkdirSync(join(repo, "src"));
  write("src/app.js", "export const limit = 1;\n");
  commit("feat: initial");
});
afterEach(() => rmSync(repo, { recursive: true, force: true, maxRetries: 5 }));

test("a gate without approval fails the check", () => {
  expectExit(1, ["check", "qa"]);
});

test("an approval covers uncommitted code and survives committing it", () => {
  write("src/app.js", "export const limit = 2;\n");
  expectExit(0, ["save", "qa"]);
  commit("feat: raise limit");
  expectExit(0, ["check", "qa"]);
});

test("changing a line, adding or deleting a file invalidates the approval", () => {
  expectExit(0, ["save", "qa"]);
  write("src/app.js", "export const limit = 3;\n");
  expectExit(1, ["check", "qa"]);
  expectExit(1, ["check", "qa"], join(repo, "src"));
  git("checkout", "--", "src/app.js");
  expectExit(0, ["check", "qa"]);
  write("src/new.js", "");
  expectExit(1, ["check", "qa"]);
  rmSync(join(repo, "src/new.js"));
  rmSync(join(repo, "src/app.js"));
  expectExit(1, ["check", "qa"]);
});

test("the session handoff does not invalidate the approval", () => {
  expectExit(0, ["save", "qa"]);
  write("docs/HANDOFF.md", "notes\n");
  expectExit(0, ["check", "qa"]);
});

test("every requested gate must be approved", () => {
  expectExit(0, ["save", "qa"]);
  expectExit(1, ["check", "qa", "security"]);
  expectExit(0, ["save", "security"]);
  expectExit(0, ["check", "qa", "security"]);
});

test("audit is only saved when the current code is the reviewed commit", () => {
  const reviewed = git("rev-parse", "HEAD");
  write("src/app.js", "export const limit = 4;\n");
  expectExit(1, ["save", "audit", reviewed]);
  const next = commit("feat: unreviewed");
  expectExit(1, ["save", "audit", reviewed]);
  expectExit(1, ["check", "audit"]);
  expectExit(0, ["save", "audit", next]);
  expectExit(0, ["check", "audit"]);
});

test("saving does not alter the index or the working tree", () => {
  write("src/app.js", "export const limit = 5;\n");
  write("src/new.js", "");
  const before = git("status", "--porcelain");
  expectExit(0, ["save", "qa"]);
  assert.equal(git("status", "--porcelain"), before);
});

test("invalid arguments and exposed credentials exit with 2", () => {
  for (const args of [[], ["save"], ["check"], ["save", "other"], ["save", "qa", "security"], ["save", "audit"], ["save", "audit", "HEAD"]]) expectExit(2, args);
  write(".env", "PLACEHOLDER=1\n");
  expectExit(2, ["save", "qa"]);
  write(".gitignore", ".env\n");
  expectExit(0, ["save", "qa"]);
});
