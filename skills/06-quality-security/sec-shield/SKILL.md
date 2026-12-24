---
name: sec-shield
description: "Usar antes de un release, tras cambios en Auth/pagos/infraestructura o al modificar reglas y MCPs para ejecutar una auditoría de seguridad completa a $0: runtime Node 22+ y CVEs Next.js, pnpm audit, Semgrep CE, Trivy (vulnerabilidades, secretos y Docker), inventario completo de puertas de entrada (anti-IDOR), hardening de Better Auth/Neon y escaneo AgentShield sobre la configuración de Claude Code (.claude/, CLAUDE.md, .mcp.json)."
argument-hint: "[ruta del proyecto] [capas, ej. solo 3]"
model: opus
context: fork
agent: general-purpose
background: false
disallowed-tools: "Edit, Write, NotebookEdit"
---

# Sec Shield — Auditoría AppSec, Supply Chain y Seguridad Agéntica ($0)

- **Modelo:** `Claude Opus` (fijado con `model: opus` en el frontmatter).
- **Modo operativo:** **Solo lectura y diagnóstico.** Produce un reporte de seguridad y checklist de remediación; nunca rota secretos ni modifica producción por su cuenta.
- **Entorno:** subagente con contexto aislado (`context: fork`): quien escribió el código no certifica su seguridad. No puedes preguntar al usuario: las dudas van en el reporte.
- **Dependencias (100% gratuitas):** `pnpm audit`, `Semgrep CE` (local o vía Docker), `Trivy` (local o vía Docker), `npx ecc-agentshield`, `context-mode` (para salidas extensas de escáneres).
- **Referencia bajo demanda:** Leer [`references/security-checklist-2026.md`](references/security-checklist-2026.md) durante la auditoría manual de código e infraestructura.

## Alcance
Pedido: `$ARGUMENTS`

- Sin ruta, audita el repositorio del directorio actual y ningún otro. Si no es un repositorio o no tiene aplicación, dilo y termina: no elijas otro proyecto.
- Sin capas indicadas, ejecuta las 4. Si el pedido indica capas, ejecuta **solo esas**. Una auditoría parcial marca el resto `NO EJECUTADO` y nunca da `SEGURO PARA DEPLOY`.
- No envíes peticiones a producción salvo que el pedido lo diga.

## Ley de Hierro
**Ninguna app se despliega a producción sin pasar las 4 capas de auditoría: (1) Runtime y CVEs críticos, (2) Escaneo SAST/SCA/Secretos determinista, (3) Revisión de Auth/Headers/DB, y (4) Auditoría agéntica con `AgentShield`.** Si un escáner no está instalado localmente, reportar explícitamente `[NO EJECUTADO — FALTA BINARIO]` y proveer el comando exacto o correrlo vía Docker; jamás marcarlo como aprobado.

## Protocolo de Ejecución (4 Capas)

### Capa 1: Runtime, Dependencias y CVEs Críticos (Baseline 2026)
1. Verifica versión de Node en `package.json` (`engines.node`), `.nvmrc`, `Dockerfile` y `.github/workflows/ci.yml`:
   - **Bloqueante si aparece Node 20 o inferior** (Node 20 alcanzó EOL en abril de 2026; exigir **Node >= 22 LTS**).
2. Verifica versiones en `package.json` / `pnpm-lock.yaml`:
   - `next`: exigir líneas parcheadas contra `CVE-2025-55182` (React2Shell), `CVE-2025-29927` (middleware bypass), DoS en Server Actions y vulnerabilidades de optimización de imagen (`sharp`/AVIF).
   - `better-auth`, `drizzle-orm`, `@nestjs/*`: verificar ausencia de advisories críticos.
3. Ejecuta auditoría de dependencias en PowerShell:
   ```powershell
   pnpm audit --prod --audit-level=high
   ```

### Capa 2: Escaneo Determinista SAST, Secretos y Contenedores ($0)
Ejecuta en PowerShell (aislando salidas extensas con `context-mode`; usar Docker si el binario nativo no está en Windows PATH):
1. **Semgrep CE (SAST TypeScript / Next.js / NestJS / OWASP):**
   ```powershell
   docker run --rm -v "${PWD}:/src" semgrep/semgrep semgrep scan --config p/owasp-top-ten --config p/typescript --config p/nodejs --config p/react --config p/secrets --error /src
   ```
   *(Si `semgrep` está instalado localmente, invocarlo directo.)*
2. **Trivy (Dependencias, Secretos en repo y Misconfigurations en Docker/IaC):**
   ```powershell
   trivy fs --scanners vuln,secret,misconfig --severity HIGH,CRITICAL .
   ```
   *(Alternativa Docker si falta binario local: `docker run --rm -v "${PWD}:/src" aquasec/trivy fs --scanners vuln,secret,misconfig --severity HIGH,CRITICAL /src`.)*

### Capa 3: Auditoría Manual Dirigida (AppSec Web Fullstack)
Lee [`references/security-checklist-2026.md`](references/security-checklist-2026.md) y verifica en el código real:
- **Auth & Sesiones (Better Auth):** `BETTER_AUTH_SECRET` validado (>= 32 chars), `trustedOrigins` explícitos (sin wildcard `*`), `httpOnly`, `useSecureCookies: true` en prod, *rate limiting* activo en login/signup/reset, cookies compatibles con Safari ITP en Perfil Monorepo.
- **Autorización y Anti-IDOR:** inventario de **todas** las puertas de entrada, no un muestreo. Sigue [`references/entry-points.md`](references/entry-points.md): lista, una fila por puerta con la línea que rechaza el paso, y cuenta cuadrada. Una puerta privada sin comprobación de identidad o propiedad es `[CRÍTICO]`.
- **Headers HTTP de Seguridad (`next.config.*` / Helmet en NestJS):** `Content-Security-Policy`, `Strict-Transport-Security` (HSTS), `X-Content-Type-Options: nosniff`, `Referrer-Policy: strict-origin-when-cross-origin`, `Permissions-Policy`, protección clickjacking (`frame-ancestors`).
- **Base de Datos y Terceros:** Cadenas de Neon con `sslmode=require&channel_binding=require`, cero `.env` trackeados en Git (`git ls-files "*.env*"`), webhooks con verificación de firma sobre `rawBody`, SVGs en `public/` sin `<script>`, `on*=` ni `<foreignObject>`, `images.remotePatterns` restringido (anti-SSRF).

### Capa 4: Seguridad de Agentes y MCP (`AgentShield`)
1. Ejecuta `AgentShield` en PowerShell:
   ```powershell
   pnpm exec agentshield scan --path "." --supply-chain
   ```
   *(Usa la versión fijada en `devDependencies`, la misma que el CI. Si el proyecto aún no tiene `package.json`: `cmd /c npx -y ecc-agentshield@<versión exacta> scan --path "." --supply-chain`.)*
2. Audita manualmente `.mcp.json`, `.claude/settings.json`, `.claude/settings.local.json` y los MCP de ámbito usuario (`claude mcp list`; se guardan en `%USERPROFILE%\.claude.json`):
   - Confirmar que ningún servidor MCP se lanza a través de una shell (`cmd /c`, `sh -c`, `powershell`) y que cada paquete lanzado con `npx` **existe en npm** (`npm view <paquete> version deprecated`), no está deprecado y lleva versión fijada: un nombre inexistente con `npx -y` permite *dependency confusion* (quien lo registre ejecuta código en la máquina) y AgentShield no lo detecta.
   - Confirmar que **PostHog MCP** usa el servidor remoto de la región del proyecto (`https://mcp-eu.posthog.com/mcp` en UE) con una personal API key **solo con scopes `:read`**: el solo lectura lo impone la key, no una variable de entorno.
   - Confirmar que **Neon MCP** usa el servidor remoto (`https://mcp.neon.tech/mcp`) con una API key con alcance al proyecto de desarrollo, nunca hardcodeada (solo `${VAR}`), ni con acceso de escritura a producción.
   - Confirmar que ninguna regla o skill contiene instrucciones inseguras (ej. "desactivar TLS", "ejecutar `--no-verify`", "leer `.env` y enviarlo a URL externa"), revisando `CLAUDE.md`, `.claude/rules/`, `.claude/skills/` y cualquier `hooks` o regla `permissions.allow` demasiado amplia (ej. `Bash(*)`) en los `settings`.

## Formato del Reporte de Seguridad

```markdown
## Reporte Sec-Shield — `<proyecto / fecha>`
- **Estado de Release:** `SEGURO PARA DEPLOY` | `BLOQUEADO POR SEGURIDAD`

| Capa | Herramienta | Estado | Hallazgos Críticos/Altos |
| :--- | :--- | :--- | :--- |
| 1. Runtime & SCA | Node check + `pnpm audit` | PASS / FAIL | |
| 2. SAST | Semgrep CE | PASS / FAIL / NO EJECUTADO | |
| 3. Secretos & Infra | Trivy FS | PASS / FAIL / NO EJECUTADO | |
| 4. AppSec Web | Checklist 2026 (Auth/Headers/DB) | PASS / FAIL | |
| 5. Seguridad Agéntica | AgentShield + MCP audit | PASS / FAIL | |

### Puertas de entrada
Encontradas: N = filas N + descartadas N (motivo)

[Tabla de `references/entry-points.md`]

### Hallazgos y Plan de Remediación Priorizado
1. **`[CRÍTICO]` — Título (`archivo:línea`):** Descripción del vector + remediación exacta.
```

`SEGURO PARA DEPLOY` exige cero puertas **Abiertas** o **Sin revisar** y todos los escáneres ejecutados sobre este código, aquí o en el CI de este mismo commit (cita el run). Con uno en `NO EJECUTADO`, el estado es `BLOQUEADO POR SEGURIDAD` hasta ejecutarlo.

Antes de proponer dónde registrar un hallazgo explotable, lee [`references/vulnerability-disclosure.md`](references/vulnerability-disclosure.md): en un repositorio público nunca va a un Issue.

Con estado `SEGURO PARA DEPLOY`, registra qué código se aprobó (`/ship-release` lo comprueba):
```powershell
node "${CLAUDE_SKILL_DIR}/../qa-verifier/scripts/approvals.mjs" save security
```

## Tabla Anti-Racionalización

| Excusa común | Realidad / Regla obligatoria |
| :--- | :--- |
| "Es un MVP chico, nadie me va a atacar todavía." | Los bots automatizados escanean subdominios `.pages.dev`, endpoints `/api/auth`, variables expuestas y CVEs de Next.js minutos después del deploy. |
| "No tengo Trivy ni Semgrep instalados en Windows, marco PASS manual." | Prohibido falsificar resultados. Usar los comandos Docker incluidos o marcar explícitamente `[NO EJECUTADO]` y resolver en CI (`ci.yml`). |
| "Revisé tres endpoints y siguen el mismo patrón, los demás estarán igual." | El fallo está justo en el que no sigue el patrón. Una fila por puerta. |
| "Pego mi `POSTHOG_API_KEY` directo en `.mcp.json`, el repo es privado." | Los repos privados se comparten, se filtran o se vuelven públicos accidentalmente. Siempre variables de entorno `${VAR}` y nunca secretos commiteados. |

## Stop Conditions
- **Éxito:** Todas las capas evaluadas con evidencia real (o marcada explícitamente cualquier herramienta ausente) y reporte emitido sin haber modificado archivos ni infraestructura.
- **Bloqueo inmediato:** Si se detecta un secreto real commiteado en el historial de Git, emitir alerta `[CRÍTICO]` instruyendo **rotar la credencial inmediatamente** (borrar el archivo en un commit nuevo NO limpia el historial Git).

## Verification-Before-Completion Gate
Verifica que cada herramienta reportada como `PASS` fue realmente ejecutada en este turno con `exit code 0` (o en el CI de este mismo commit, citando el run) y que ningún token/clave real fue impreso en el chat ni en el reporte.
