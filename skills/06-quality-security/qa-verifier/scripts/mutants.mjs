#!/usr/bin/env node
/*
 * Comprueba que los tests detectan errores: los ejecuta con Vitest contra versiones rotas del código.
 * La rotura se aplica en memoria, al transformar el módulo: los archivos del repositorio no se modifican.
 *
 *   node mutants.mjs <mutants.json>     desde la carpeta del paquete que tiene la configuración de Vitest
 *
 *   {
 *     "source": "src/modules/billing/domain/discount.ts",
 *     "tests": ["src/modules/billing/domain/discount.spec.ts"],
 *     "timeoutMs": 60000,
 *     "mutants": [{ "name": "límite exclusivo", "find": "total >= MIN", "replace": "total > MIN" }]
 *   }
 *
 * "find" debe aparecer exactamente una vez en "source". "timeoutMs" es opcional y se aplica a cada ejecución.
 *
 * DETECTADA   al menos un test falla (o la ejecución no termina a tiempo).
 * SOBREVIVE   todos los tests pasan con el código roto: falta un caso.
 * INVÁLIDA    el código roto no carga o usa un nombre que no existe: no demuestra nada, hay que reescribirla.
 *             Si el propio código captura ese error, no se puede distinguir: mira el mensaje del fallo.
 *
 * Salida 0: todas detectadas. 1: alguna sobrevive o es inválida. 2: entrada incorrecta o tests que ya fallaban.
 */
import { spawn, spawnSync } from "node:child_process";
import { existsSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { createRequire } from "node:module";
import { tmpdir } from "node:os";
import { join, resolve } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";

const normalize = (path) => {
  const posix = path.replace(/\\/g, "/");
  return process.platform === "win32" ? posix.toLowerCase() : posix;
};

if (process.argv[2] === "--run") await runOnce(process.argv[3]);
else await main(process.argv[2]);

/** Proceso hijo: una ejecución de Vitest con el código recibido en lugar del original. */
async function runOnce(jobFile) {
  const { source, tests, code, resultFile } = JSON.parse(readFileSync(jobFile, "utf8"));
  const requireFromProject = createRequire(join(process.cwd(), "package.json"));
  const { startVitest } = await import(pathToFileURL(requireFromProject.resolve("vitest/node")).href);

  let loaded = false;
  const plugin = {
    name: "mutants",
    enforce: "pre",
    transform(_code, id) {
      if (normalize(id.split("?")[0]) !== normalize(source)) return null;
      loaded = true;
      return { code, map: null };
    },
  };
  const vitest = await startVitest(
    "test",
    tests.map((test) => test.replace(/\\/g, "/")),
    // Sin caché en disco: con ella Vitest reutiliza el módulo original y toda rotura parece sobrevivir.
    { watch: false, reporters: [{}], coverage: { enabled: false }, fsModuleCache: false, experimental: { fsModuleCache: false } },
    { plugins: [plugin] },
  );

  const modules = vitest.state.getTestModules();
  const cases = modules.flatMap((module) => [...module.children.allTests()]);
  const count = (state) => cases.filter((test) => test.result().state === state).length;
  const failures = cases.flatMap((test) => test.result().errors ?? []);
  const errors = [...modules.flatMap((module) => module.errors()), ...vitest.state.getUnhandledErrors()];
  const result = {
    loaded,
    passed: count("passed"),
    failed: count("failed"),
    failure: failures[0] ? String(failures[0].message ?? "").split("\n")[0].slice(0, 120) : null,
    undefinedName: failures.map((error) => /[\w$]+ is not defined/.exec([error.message, error.cause?.message, error.actual?.message ?? error.actual, error.diff].join("\n"))?.[0]).find(Boolean) ?? null,
    error: errors[0] ? String(errors[0].message ?? errors[0]).split("\n")[0] : null,
  };
  writeFileSync(resultFile, JSON.stringify(result));
  await vitest.close();
  process.exit(0);
}

async function main(configFile) {
  if (!configFile) fail("uso: node mutants.mjs <mutants.json>");
  const config = readConfig(configFile);
  const source = resolve(config.source ?? "");
  const tests = (config.tests ?? []).map((test) => resolve(test));
  const mutants = config.mutants ?? [];
  if (!config.source || !tests.length || !mutants.length) fail('"source", "tests" y "mutants" son obligatorios.');
  for (const file of [source, ...tests]) if (!existsSync(file)) fail(`no existe: ${file}`);

  const original = readFileSync(source, "utf8").replace(/\r\n/g, "\n");
  const broken = mutants.map(({ name, find, replace }) => {
    if (!name || !find || typeof replace !== "string") fail('cada rotura necesita "name", "find" y "replace".');
    const target = find.replace(/\r\n/g, "\n");
    const times = original.split(target).length - 1;
    if (times !== 1) fail(`"${name}": "find" aparece ${times} veces en el código; debe aparecer exactamente una.`);
    if (target === replace) fail(`"${name}": "replace" es igual a "find".`);
    return { name, code: original.replace(target, () => replace) };
  });

  const folder = mkdtempSync(join(tmpdir(), "mutants-"));
  const run = (code) => execute(folder, { source, tests, code }, config.timeoutMs ?? 60_000);
  let pending = 0;
  try {
    const base = await run(original);
    const problem = baselineProblem(base);
    if (problem) {
      console.error(`ERROR: ${problem}`);
      process.exitCode = 2;
      return;
    }
    console.log(`Código original: ${base.passed} tests en verde.`);

    for (const { name, code } of broken) {
      const verdict = judge(await run(code));
      if (!verdict.startsWith("DETECTADA")) pending++;
      console.log(`${verdict}  ${name}`);
    }
  } finally {
    rmSync(folder, { recursive: true, force: true, maxRetries: 5 });
  }
  console.log(`\n${broken.length - pending} de ${broken.length} roturas detectadas.`);
  process.exitCode = pending ? 1 : 0;
}

function baselineProblem(base) {
  if (base.timeout) return "los tests no terminan a tiempo con el código original.";
  if (base.crash) return `Vitest no pudo ejecutarse: ${base.crash}`;
  if (base.failed || base.error) return `los tests deben pasar antes de empezar (${base.failed} fallan). ${base.error ?? ""}`;
  if (!base.passed) return "no se ejecutó ningún test: revisa las rutas de \"tests\" y la configuración de Vitest.";
  if (!base.loaded) return 'los tests no cargan "source": está simulado, o la configuración usa "projects" y hay que ejecutar desde el paquete.';
  return null;
}

function judge(result) {
  if (result.timeout) return "DETECTADA (no termina)";
  if (!result.crash && !result.loaded) return "INVÁLIDA (Vitest no cargó el código roto)";
  if (result.failed && result.undefinedName) return `INVÁLIDA (la rotura usa algo que no existe: ${result.undefinedName})`;
  if (result.failed) return `DETECTADA (${result.failed} fallan: ${result.failure})`;
  if (result.crash || result.error || !result.passed) return `INVÁLIDA (${result.crash ?? result.error ?? "ningún test llegó a ejecutarse"})`;
  return "SOBREVIVE";
}

function execute(folder, job, timeoutMs) {
  const jobFile = join(folder, "job.json");
  const resultFile = join(folder, "result.json");
  rmSync(resultFile, { force: true });
  writeFileSync(jobFile, JSON.stringify({ ...job, resultFile }));
  return new Promise((done) => {
    const child = spawn(process.execPath, [fileURLToPath(import.meta.url), "--run", jobFile], {
      stdio: ["ignore", "ignore", "pipe"],
      detached: process.platform !== "win32",
    });
    let stderr = "";
    let timeout = false;
    child.stderr.on("data", (chunk) => { stderr += chunk; });
    const timer = setTimeout(() => { timeout = true; killTree(child.pid); }, timeoutMs);
    child.on("close", () => {
      clearTimeout(timer);
      if (timeout) return done({ timeout });
      if (!existsSync(resultFile)) return done({ crash: stderr.trim().split("\n").find((line) => /error/i.test(line)) ?? "sin resultado" });
      done(JSON.parse(readFileSync(resultFile, "utf8")));
    });
  });
}

/** Los workers de Vitest son procesos aparte: terminar solo el padre los dejaría en marcha. */
function killTree(pid) {
  if (process.platform === "win32") spawnSync("taskkill", ["/pid", String(pid), "/T", "/F"], { stdio: "ignore" });
  else process.kill(-pid, "SIGKILL");
}

function readConfig(file) {
  try {
    return JSON.parse(readFileSync(file, "utf8").replace(/^\uFEFF/, ""));
  } catch (error) {
    return fail(`no se pudo leer ${file}: ${error.message}`);
  }
}

function fail(message) {
  console.error(`ERROR: ${message}`);
  process.exit(2);
}
