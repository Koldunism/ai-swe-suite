#!/usr/bin/env node
/*
 * Registra qué código aprobó cada compuerta y comprueba que el actual siga siendo el mismo.
 *
 *   node approvals.mjs save <qa|security>                  al aprobar, desde la propia compuerta
 *   node approvals.mjs save audit <SHA completo auditado>  la auditoría no escribe: la registra otra sesión
 *   node approvals.mjs check <qa|audit|security> [...]     antes del PR o del despliegue
 *
 * Compara contenido, no commits: commitear no invalida una aprobación; cambiar una línea, sí. Incluye los
 * cambios sin commitear y los archivos nuevos, respeta .gitignore e ignora el handoff de sesión (docs/HANDOFF.md).
 *
 * "audit" exige el commit que leyó el auditor y se niega si el código actual ya no es ese.
 *
 * El registro queda dentro de .git: es local, no se versiona y no viaja a otro clon. Es una ayuda contra
 * descuidos, no un control de seguridad: quien puede escribir en el repositorio puede escribir el registro.
 *
 * Salida 0: todo aprobado y sin cambios. 1: falta una aprobación o el código cambió. 2: no se pudo comprobar.
 */
import { execFileSync } from "node:child_process";
import { copyFileSync, existsSync, mkdtempSync, readFileSync, rmSync, statSync, utimesSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join, resolve } from "node:path";

const GATES = ["qa", "audit", "security"];
const IGNORED = [":(exclude)docs/HANDOFF.md", ":(exclude)docs/handoffs"];
const SENSITIVE = /(^|\/)(\.env(\.(?!example$)[^/]+)?|\.dev\.vars|[^/]+\.(pem|key|p12))$/i;
const KEEP = 20;

const [action, ...rest] = process.argv.slice(2);
const reviewed = action === "save" && rest[0] === "audit" ? rest[1] : null;
const gates = reviewed ? [rest[0], ...rest.slice(2)] : rest;
if (!["save", "check"].includes(action) || !gates.length || gates.some((gate) => !GATES.includes(gate)) || (action === "save" && (gates.length > 1 || (gates[0] === "audit" && !/^[0-9a-f]{40}$/.test(reviewed ?? ""))))) {
  console.error("uso: approvals.mjs save <qa|security>  |  approvals.mjs save audit <commit auditado>  |  approvals.mjs check <qa|audit|security> [...]");
  process.exit(2);
}

let root = process.cwd();
const git = (args, env) => execFileSync("git", ["-c", "core.quotepath=off", ...args], {
  cwd: root,
  encoding: "utf8",
  maxBuffer: 1e9,
  stdio: ["ignore", "pipe", "pipe"],
  env: { ...process.env, ...env },
}).trim();

try {
  root = git(["rev-parse", "--show-toplevel"]);
  const store = join(resolve(root, git(["rev-parse", "--git-common-dir"])), "ai-swe-approvals.json");
  const approvals = existsSync(store) ? JSON.parse(readFileSync(store, "utf8")) : {};
  const tree = snapshot();
  if (action === "save" && (!reviewed || isReviewed(tree))) save(store, approvals, tree, gates[0]);
  else if (action === "save") process.exitCode = 1;
  else process.exitCode = gates.map((gate) => check(approvals[gate] ?? [], tree, gate)).every(Boolean) ? 0 : 1;
} catch (error) {
  console.error(`ERROR: ${String(error.stderr || error.message).trim().split("\n")[0]}`);
  process.exitCode = 2;
}

/** Hash del árbol de trabajo completo, calculado con un índice temporal: no altera el índice real. */
function snapshot() {
  const exposed = git(["ls-files", "--others", "--exclude-standard"]).split("\n").filter((file) => SENSITIVE.test(file));
  if (exposed.length) throw new Error(`archivos con posibles credenciales fuera de .gitignore: ${exposed.join(", ")}`);
  const folder = mkdtempSync(join(tmpdir(), "approvals-"));
  try {
    const index = join(folder, "index");
    const current = resolve(root, git(["rev-parse", "--git-path", "index"]));
    if (existsSync(current)) {
      const { atime, mtime } = statSync(current);
      copyFileSync(current, index);
      // Git relee los archivos tan recientes como el índice: con una fecha nueva daría por iguales cambios que no lo son.
      utimesSync(index, atime, mtime);
    }
    git(["add", "--all"], { GIT_INDEX_FILE: index });
    return git(["write-tree"], { GIT_INDEX_FILE: index });
  } finally {
    rmSync(folder, { recursive: true, force: true });
  }
}

/** El código actual es exactamente el del commit que leyó el auditor. */
function isReviewed(tree) {
  const commit = git(["rev-parse", "--verify", "--end-of-options", `${reviewed}^{commit}`]);
  const files = changes(commit, tree);
  if (files?.length === 0) return true;
  console.log(`[NO REGISTRADA] audit: el código actual no es el auditado (${commit.slice(0, 10)}). Repite la auditoría.`);
  for (const file of (files ?? []).slice(0, 40)) console.log(`  ${file.replace("\t", "  ")}`);
  return false;
}

function save(store, approvals, tree, gate) {
  const entry = { tree, date: new Date().toISOString(), branch: git(["branch", "--show-current"]) || "(detached)" };
  approvals[gate] = [entry, ...(approvals[gate] ?? [])].slice(0, KEEP);
  writeFileSync(store, `${JSON.stringify(approvals, null, 2)}\n`);
  console.log(`Aprobación "${gate}" registrada (árbol ${tree.slice(0, 10)}).`);
}

function check(entries, tree, gate) {
  if (!entries.length) {
    console.log(`[FALTA]  ${gate}: ninguna aprobación registrada en este clon.`);
    return false;
  }
  const match = entries.find((entry) => changes(entry.tree, tree)?.length === 0);
  if (match) {
    console.log(`[OK]     ${gate}: aprobado el ${match.date} en ${match.branch}.`);
    return true;
  }
  const files = changes(entries[0].tree, tree);
  console.log(`[CAMBIÓ] ${gate}: el código es distinto del aprobado el ${entries[0].date} en ${entries[0].branch}.`);
  if (!files) console.log("  (Git ya no conserva el contenido aprobado; no se puede mostrar la diferencia)");
  else for (const file of files.slice(0, 40)) console.log(`  ${file.replace("\t", "  ")}`);
  if (files?.length > 40) console.log(`  ... y ${files.length - 40} más`);
  return false;
}

/** Archivos distintos entre dos árboles, o null si Git ya eliminó el árbol aprobado. */
function changes(from, to) {
  try {
    return git(["diff", "--name-status", "--no-renames", from, to, "--", ".", ...IGNORED]).split("\n").filter(Boolean);
  } catch {
    return null;
  }
}
