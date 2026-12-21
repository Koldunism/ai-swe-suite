---
name: project-scaffold
description: "Usar cuando el repositorio todavía no tiene código de aplicación (sin package.json) y hay que crear el esqueleto ejecutable del perfil elegido en ADR-001 (mvp: Next.js App Router fullstack; monorepo: pnpm workspaces con apps/web, apps/api y packages/shared) con TypeScript strict, Biome, Vitest, Playwright, Zod y los scripts deterministas de AGENTS.md, verificado de punta a punta antes de la primera tarea de producto."
argument-hint: "[T-XX de bootstrap]"
model: sonnet
---

# Project Scaffold — Esqueleto Ejecutable Antes de la Primera Tarea

- **Modelo:** `Claude Sonnet` (fijado con `model: sonnet`: es mecánico si las decisiones ya están en los ADRs).
- **Dependencias:** `Context7 MCP` (versiones y comandos de creación vigentes), `context-mode` (salidas de instalación y build). Lectura de `AGENTS.md`, `docs/03-architecture/adrs/ADR-001*` y `.github/workflows/ci.yml` (plantilla de la suite).

## Ley de Hierro
**El esqueleto no contiene lógica de producto y no se declara listo sin que la cadena completa de comandos de `AGENTS.md` §2 termine con exit 0.** Si una decisión de stack no está en un ADR (bundler, CSS, router), se detiene y se pregunta: el scaffold no decide arquitectura.

## Protocolo de Ejecución

### Paso 1: Leer decisiones y estado
1. Confirma que no existe `package.json` (si existe, este skill no aplica: usa `/api-builder` o `/ui-builder`).
2. Lee el perfil (`mvp` | `monorepo`) y el hosting en `AGENTS.md` y ADR-001. Anota restricciones que afectan al esqueleto (render estático, runtime Node vs Edge, CSP).
3. Consulta Context7 para la versión estable y el comando de creación actual de Next.js (y NestJS si `monorepo`). Nunca fijes versiones de memoria.

### Paso 2: Crear el esqueleto del perfil
- **`mvp`:** Next.js App Router con `src/`, TypeScript, Tailwind, sin ESLint (lo sustituye Biome), alias `@/*`. Estructura vacía `src/modules/` y `src/shared/` (las capas las crean las tareas).
- **`monorepo`:** `pnpm-workspace.yaml` con `apps/web` (Next.js), `apps/api` (NestJS) y `packages/shared` (contratos Zod), cada uno con su `tsconfig` que extiende uno base.
- Comunes: `engines.node >=22` y `.nvmrc`, `packageManager` pnpm, `tsconfig` con `strict` y `noUncheckedIndexedAccess`, `biome.json` (ignora `docs/`, artefactos de build y migraciones), `vitest.config.ts`, `playwright.config.ts` (servidor `build && start`, proyectos de escritorio y 375 px), `.env.example` con las variables de `system-design.md` sin valores, Zod instalado y `ecc-agentshield` como devDependency con versión exacta (`pnpm add -D -E ecc-agentshield@<versión>`): el job Security del CI lo ejecuta con `pnpm exec agentshield` para que el lockfile fije todo su árbol.

### Paso 3: Alinear scripts y herramientas de la suite
1. Los scripts de `package.json` deben llamarse **exactamente** como en `AGENTS.md` §2 (`dev`, `build`, `typecheck`, `lint`, `test`, `test:e2e`, `db:generate`, `db:migrate`). Los de base de datos pueden quedar como `echo` explícito "pendiente de /db-modeler" solo si no hay ADR de persistencia todavía.
2. Comprueba que `lefthook.yml` y `.github/workflows/ci.yml` invocan esos mismos scripts; corrige el que no coincida.
3. Revisa la plantilla de CI: elimina variables y pasos de servicios que el proyecto no usa según sus ADRs (ej. `BETTER_AUTH_SECRET` sin Better Auth, `services: postgres` sin base de datos).

### Paso 4: Smoke tests mínimos
- Un test de Vitest que importe vía alias `@/` (valida la resolución de rutas).
- Un test de Playwright que pida `/` y compruebe HTTP 200 y `<html lang="…">` del idioma del producto.

## Tabla Anti-Racionalización

| Excusa común | Realidad / Regla obligatoria |
| :--- | :--- |
| "Aprovecho el scaffold para dejar hecho el layout y el primer componente." | Mezcla bootstrap con producto, rompe la trazabilidad de tareas y el diff deja de ser revisable. Solo esqueleto. |
| "Dejo ESLint y Prettier que vienen por defecto, además de Biome." | Dos linters con reglas distintas producen ruido en CI y hooks. Biome es el toolchain de la suite. |
| "El build pasa, los tests E2E los configuro después." | Si Playwright no corre desde el día 1, la primera historia de UI paga la configuración y su verificación queda a medias. |

## Stop Conditions
- **Éxito:** la cadena completa del gate termina con exit 0 y el diff solo contiene archivos de esqueleto y configuración.
- **Escalado:** una herramienta pide una decisión no cubierta por los ADRs (ej. Turbopack vs webpack por una restricción de CSP, Tailwind v3 vs v4) → presentar opciones con trade-offs y esperar.

## Verification-Before-Completion Gate
Ejecuta en el mismo turno y confirma exit 0 en cada paso (salidas largas vía `context-mode`):
```powershell
pnpm install; if ($?) { pnpm install --frozen-lockfile }; if ($?) { pnpm typecheck }; if ($?) { pnpm lint }; if ($?) { pnpm test }; if ($?) { pnpm build }; if ($?) { pnpm exec playwright install chromium }; if ($?) { pnpm test:e2e }
```
Recomienda `/qa-verifier` antes del PR y continuar con la primera tarea de producto en una sesión limpia.
