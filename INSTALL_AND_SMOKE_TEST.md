# Guía de Instalación y Smoke Test — Windows + Claude Code

Esta guía te lleva desde clonar/descomprimir `ai-swe-suite` hasta tener tu entorno de AI Software Engineer operando de punta a punta en **Claude Code** con **$0 adicional** sobre tu suscripción de Claude.

---

## Paso 1: Desbloquear y versionar el repositorio maestro (2 min)

1. Clona la suite en una carpeta fija, por ejemplo `C:\dev\ai-swe-suite`:
   ```powershell
   git clone https://github.com/Koldunism/ai-swe-suite.git C:\dev\ai-swe-suite
   ```
2. Si la descargaste como `.zip`, desbloquea los scripts (*Mark of the Web*):
   ```powershell
   Get-ChildItem -Path . -Recurse | Unblock-File
   ```
3. Si PowerShell bloquea scripts locales, habilítalos solo para tu usuario:
   ```powershell
   Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned
   ```

---

## Paso 2: Instalar prerequisitos en Windows (5–10 min)

```powershell
# 1. Claude Code (instalador nativo de Windows; ver https://code.claude.com) y login
claude --version

# 2. Node.js 22+ LTS (Node 20 prohibido por EOL abril 2026; el plugin context-mode pide Node >= 24.15)
winget install OpenJS.NodeJS.LTS

# 3. pnpm via Corepack
corepack enable
corepack prepare pnpm@10 --activate

# 4. Git (Claude Code en Windows usa Git Bash) y GitHub CLI
winget install Git.Git
winget install GitHub.cli
gh auth login

# 5. Docker Desktop o Rancher Desktop (Postgres 16 + Mailpit + Semgrep/Trivy local)
```

### Herramientas clave de la suite

1. **`codebase-memory-mcp`** (ahorro de tokens en lectura de código):
   - Descarga `codebase-memory-mcp.exe` desde los Releases de `DeusData/codebase-memory-mcp`.
   - Guárdalo en `%USERPROFILE%\.local\bin\` y añade esa carpeta al `PATH` de usuario:
     ```powershell
     New-Item -ItemType Directory -Path "$env:USERPROFILE\.local\bin" -Force | Out-Null
     $UserPath = [Environment]::GetEnvironmentVariable("Path", "User")
     if ($UserPath -notlike "*$env:USERPROFILE\.local\bin*") {
       [Environment]::SetEnvironmentVariable("Path", "$UserPath;$env:USERPROFILE\.local\bin", "User")
     }
     ```
   - Si no lo instalas, los skills recurren a `Grep`/`Glob` y al subagente `Explore`.
2. **`Context7`**: se ejecuta bajo demanda con `npx` y versión fijada, sin `cmd /c` (lo registra `sync-global.ps1`). Para actualizarlo, cambia la versión en `global\mcp.user.json` y vuelve a registrarlo con `.\scripts\sync-global.ps1 -Force`, que reemplaza **todos** los MCP de usuario de la suite (sin `-Force` se respeta lo ya registrado).
3. **`context-mode`**: se instala como **plugin** de Claude Code (lo hace `sync-global.ps1`; manual: `claude plugin marketplace add mksglu/context-mode` + `claude plugin install context-mode@context-mode`).
4. **`vtracer`** (opcional, fase `/web-assets`): binario Windows de `visioncortex/vtracer` en `%USERPROFILE%\.local\bin\vtracer.exe` (o `cargo install vtracer`).
5. **CLIs de despliegue y seguridad** (fases 6–7): `winget install AquaSecurity.Trivy`, `pnpm add -g wrangler`, `pnpm add -g @railway/cli` (solo Perfil Monorepo).

---

## Paso 3: Sincronizar configuración global

Desde `C:\dev\ai-swe-suite`:

```powershell
.\scripts\sync-global.ps1
```

Qué hace:
- Copia `global\CLAUDE.md` → `%USERPROFILE%\.claude\CLAUDE.md` (backup `.bak.<fecha>` si ya existía).
- Registra en **ámbito usuario** los MCP de `global\mcp.user.json` (`context7`, `codebase-memory-mcp`) con `claude mcp add --scope user`. Los ya registrados se respetan (pueden tener ajustes manuales); `-Force` los reemplaza. `~/.claude/CLAUDE.md` se respalda siempre antes de sobrescribirse. Termina con exit code 1 si alguno falla.
- Instala el plugin `context-mode` (omitible con `-SkipContextMode`).
- Audita binarios en `PATH` y versión de Node.

Luego audita la suite:

```powershell
.\scripts\audit-suite.ps1
```

Debes ver:
- Memoria siempre cargada muy por debajo de 6,000 tokens (`[SALUDABLE]`).
- 8 reglas en `[OK]` (1 siempre activa + 7 por `paths:`).
- Los **21 `SKILL.md`** en `[OK]` (frontmatter válido, `name` == carpeta, enlaces locales existentes, sin referencias heredadas).
- Informe de `AgentShield` revisado. Devuelve exit code distinto de 0 ante cualquier hallazgo, y `audit-suite` lo muestra como advertencia. Revisa los CRITICAL/HIGH: los de tipo *Missing prompt defense* son heurísticos (buscan frases en inglés y marcan cada regla por separado), y las defensas reales están en la sección 5 de `global/CLAUDE.md`.

---

## Paso 4: Verificar MCP en Claude Code

1. `claude mcp list` → deben aparecer `context7` y `codebase-memory-mcp` conectados.
2. **MCP por proyecto (`.mcp.json`)** — los crea `init-project.ps1`:
   - `playwright` (activo): verificación visual en navegador real para `/ui-builder` y `/qa-verifier`. Se lanza con `npx` y versión fijada (sin `cmd /c`) y solo navega a `http://localhost:3000` (`--allowed-origins`).
   - `neon-dev` (activo solo si `NEON_DEV_API_KEY` estaba definida al ejecutar `init-project.ps1`; si no, queda en `disabledMcpjsonServers`): servidor remoto oficial `https://mcp.neon.tech/mcp`; requiere una API key con alcance al proyecto de **desarrollo**.
   - `penpot` (desactivado): servidor remoto oficial de Penpot `https://design.penpot.app/mcp/stream`, con acceso por OAuth y sin claves en el repo (`/mcp` → `penpot` → Authenticate). Actívalo en la fase `/ux-system` y, con el archivo abierto en Penpot, activa **MCP → Connect** en su barra de herramientas. El repo `penpot/penpot-mcp` (servidor local) está archivado.
   - `posthog-readonly` (desactivado): servidor remoto oficial `https://mcp-eu.posthog.com/mcp`; actívalo al lanzar a producción con una Personal API Key **solo con scopes `:read`** en `POSTHOG_READONLY_PERSONAL_API_KEY`.
3. **Activar/desactivar servidores del proyecto:** edita `.claude/settings.local.json` (no se versiona) moviendo el nombre entre `enabledMcpjsonServers` y `disabledMcpjsonServers`, y reinicia Claude Code. Revisa el estado con `/mcp`.
4. Alternativa a Playwright MCP: **Claude in Chrome** (`/chrome`).

### Variables de entorno sin commitear secretos
```powershell
[Environment]::SetEnvironmentVariable("NEON_DEV_API_KEY", "tu_key_dev_aqui", "User")
[Environment]::SetEnvironmentVariable("POSTHOG_READONLY_PERSONAL_API_KEY", "phx_tu_key_readonly_aqui", "User")
```
*(Abre una terminal nueva antes de ejecutar `claude` para que herede los valores. `.mcp.json` solo contiene referencias `${VAR}`.)*

---

## Paso 5: Smoke Test End-to-End (10 minutos)

### 1. Inicializar proyecto sandbox
```powershell
.\scripts\init-project.ps1 -TargetPath "C:\dev\smoke-test-app" -Profile "mvp"
.\scripts\audit-suite.ps1 -TargetPath "C:\dev\smoke-test-app"
```
Comprueba que `C:\dev\smoke-test-app` contiene:
- `AGENTS.md` (constitución del proyecto) y `CLAUDE.md` (importa `@AGENTS.md` + notas de Claude Code)
- `.claude\rules\` (6 reglas en Perfil MVP; 7 en Monorepo; +1 con `-IncludeMongo`)
- `.claude\skills\` (21 carpetas con `SKILL.md`, cada una con sus `assets/`, `references/` y `scripts/`)
- `.mcp.json`, `.claude\settings.json` (permisos versionados para Bash y PowerShell: deniega la herramienta `Read` sobre `.env*`, `.dev.vars` y claves en cualquier subcarpeta, y `Get-Content` de esos archivos en PowerShell, y los comandos `git push --force`, `drizzle-kit push`, `ssh`; pide confirmación en push, merge, migraciones, `Remove-Item` y deploys de `wrangler`/`railway` (también vía `npx`, `pnpm exec` y `pnpm dlx`). Es una barrera de permisos, no un sandbox: un comando de shell arbitrario aún podría leer `.env`; para aislamiento a nivel de SO activa el sandbox de Claude Code) y `.claude\settings.local.json`
- `lefthook.yml`, `infra\docker-compose.dev.yml`, `.github\workflows\ci.yml`

> **Proyectos creados con la versión Antigravity:** ejecuta `init-project.ps1 ... -Force` (o `-RefreshSuiteOnly` para solo reglas/skills). `-Force` guarda antes cada archivo que sobrescribe como `<archivo>.bak.<timestamp>`: compara y recupera tus personalizaciones de `AGENTS.md`, CI o `.gitignore` antes de borrar los `.bak`. El script avisa si encuentra `.agents\`; bórralo manualmente cuando confirmes la migración.

### 2. Abrir el proyecto en Claude Code y probar 5 flujos
```powershell
cd C:\dev\smoke-test-app
claude
```
1. **Descubrimiento de skills:** `/skills` → deben listarse los 21. Aprueba los MCP de `.mcp.json` cuando Claude Code lo pida.
2. **Criterio crítico (`/idea-forge`):**
   `/idea-forge Quiero hacer un SaaS de gestion de facturas para freelancers en España`
   - *Esperado:* corre en Opus (frontmatter), no halaga ni escribe código; hace 1–2 preguntas de *The Mom Test* / *Shape Up* antes de redactar `docs/01-discovery/idea-brief.md` desde `assets/idea-brief.template.md`.
3. **Context7 sin ensuciar el hilo:**
   `/btw ¿Cómo se configura el adaptador Drizzle en Better Auth? Usa Context7`
4. **Continuidad (`/session-handoff`):**
   - `/session-handoff create` → *Esperado:* corre en Sonnet, ejecuta `create-handoff.ps1` desde `${CLAUDE_SKILL_DIR}`, completa `docs/HANDOFF.md`, `validate-handoff.ps1` con `exit code 0` y sugiere `/clear`.
   - `/clear` y luego `/session-handoff resume` → `check-staleness.ps1` (`[VIGENTE]`) + resumen en ≤ 5 líneas.
5. **Docker local (Postgres 16 + Mailpit):**
   ```powershell
   docker compose -f infra\docker-compose.dev.yml up -d
   docker compose -f infra\docker-compose.dev.yml ps
   ```
   - `postgres` en `healthy` y bandeja de **Mailpit** en `http://localhost:8025`.
   - Al terminar: `docker compose -f infra\docker-compose.dev.yml down -v`.

---

## Ciclo Operativo Diario (Chuleta Rápida)

| Fase | Comando en Claude Code | Modelo | Cuándo correr `/clear` |
| :--- | :--- | :--- | :--- |
| 1. Descubrimiento | `/idea-forge` → `/market-scout` | `Opus` (fijado) | Tras aprobar `market-research.md` |
| 2. Producto & Tareas | `/prd-architect` → `/story-refiner` → `/task-decomposer` | `Opus` (fijado) | Tras generar `tasks/*.md` |
| 3. UX & Assets | `/ux-system` → `/web-assets` | `Opus` / `Sonnet` (fijados) | Tras cerrar `DESIGN.md` y assets |
| 4. Arquitectura | `/arch-blueprint` | `Opus` (fijado) | Tras la auditoría cruzada con 0 críticos |
| 5. Implementación | `/db-modeler`, `/api-builder`, `/ui-builder`, `/systematic-debug` | Según etiqueta `[Opus]`/`[Sonnet]` de la tarea (`/model`) | **Después de cada tarea atómica** (previo `/session-handoff`) |
| 6. QA & Auditoría | `/qa-verifier` → `/code-auditor` → `/sec-shield` → `/open-pr` | `Sonnet` / `Opus` | Los tres primeros corren en subagentes aislados |
| 7. Deploy & Prod | `/ship-release` (solo manual) → `/prod-triage` | Sesión / `Opus` | Tras confirmar smoke test post-deploy |

### Cómo propagar mejoras de la suite a tus proyectos
Edita reglas y skills **siempre en `C:\dev\ai-swe-suite`**, corre `.\scripts\audit-suite.ps1` (y `node --test "tests/*.test.mjs"` si tocaste los scripts de `qa-verifier`) y propaga con:
```powershell
.\scripts\init-project.ps1 -TargetPath "C:\dev\mi-producto" -RefreshSuiteOnly
```
*(`-RefreshSuiteOnly` solo reemplaza `.claude/rules/` y `.claude/skills/`. `-Force` además regenera `AGENTS.md`, `CLAUDE.md`, `.mcp.json`, `.claude/settings.json` y plantillas de infra (con backup `.bak.<timestamp>` de cada archivo reemplazado); `.claude/settings.local.json` nunca se sobrescribe. No toca `docs/` ni tu código.)*
