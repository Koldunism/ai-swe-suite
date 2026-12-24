import assert from "node:assert/strict";
import { execSync, spawnSync } from "node:child_process";
import { mkdtempSync, readFileSync, realpathSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { after, before, test } from "node:test";
import { fileURLToPath } from "node:url";

// Downloads Vitest to a temporary project: the script drives the Vitest installed in the project under test.
const VITEST = process.env.VITEST_VERSION ?? "5.1.2";
if (!/^\d+\.\d+\.\d+$/.test(VITEST)) throw new Error("VITEST_VERSION must be an exact version");
const script = fileURLToPath(new URL("../skills/06-quality-security/qa-verifier/scripts/mutants.mjs", import.meta.url));
const source = "export function discount(total) {\n  if (total >= 100) return 10;\n  return 0;\n}\n";

let project;
const run = (mutants, extra = {}) => {
  writeFileSync(join(project, "mutants.json"), JSON.stringify({ source: "discount.js", tests: ["discount.test.js"], mutants, ...extra }));
  const result = spawnSync(process.execPath, [script, "mutants.json"], { cwd: project, encoding: "utf8" });
  return { status: result.status, output: result.stdout + result.stderr };
};

before(() => {
  // Vitest finds no tests under a Windows 8.3 short path such as C:\Users\LONGNA~1.
  project = realpathSync.native(mkdtempSync(join(tmpdir(), "mutants-test-")));
  writeFileSync(join(project, "package.json"), '{ "private": true, "type": "module" }\n');
  writeFileSync(join(project, "discount.js"), source);
  writeFileSync(
    join(project, "discount.test.js"),
    'import { expect, test } from "vitest";\nimport { discount } from "./discount.js";\ntest("limit", () => expect(discount(100)).toBe(10));\n',
  );
  execSync(`npm install --save-dev --ignore-scripts --no-audit --no-fund vitest@${VITEST}`, { cwd: project, stdio: "pipe" });
});
after(() => rmSync(project, { recursive: true, force: true, maxRetries: 5 }));

test("all mutants detected exits with 0 and leaves the source untouched", () => {
  const { status, output } = run([{ name: "exclusive", find: "total >= 100", replace: "total > 100" }]);
  assert.equal(status, 0, output);
  assert.match(output, /^DETECTADA .*exclusive$/m);
  assert.equal(readFileSync(join(project, "discount.js"), "utf8"), source);
});

test("survivors and mutants that prove nothing exit with 1", () => {
  const { status, output } = run([
    { name: "below-limit", find: "return 0", replace: "return 5" },
    { name: "syntax", find: "return 10;", replace: "return (;" },
    { name: "unknown-name", find: "return 10;", replace: "return missing;" },
  ]);
  assert.equal(status, 1, output);
  assert.match(output, /^SOBREVIVE\s+below-limit$/m);
  assert.match(output, /^INVÁLIDA .*syntax$/m);
  assert.match(output, /^INVÁLIDA .*unknown-name$/m);
});

test("a mutant that never ends is detected by the timeout", () => {
  const { status, output } = run([{ name: "endless", find: "return 10;", replace: "for (;;);" }], { timeoutMs: 15_000 });
  assert.equal(status, 0, output);
  assert.match(output, /^DETECTADA \(no termina\)\s+endless$/m);
});

test("ambiguous or missing text exits with 2", () => {
  assert.equal(run([{ name: "ambiguous", find: "return", replace: "throw" }]).status, 2);
  assert.equal(run([{ name: "missing", find: "nope", replace: "x" }]).status, 2);
});
