# Guía de Instalación y Smoke Test — Windows + Google Antigravity

Esta guía te lleva desde descomprimir `ai-swe-suite.zip` hasta tener tu entorno de AI Software Engineer operando de punta a punta en **Google Antigravity** con **$0 adicional**.

---

## Paso 1: Desbloquear y versionar el repositorio maestro (2 min)

Windows marca los scripts `.ps1` descargados en un `.zip` como externos (*Mark of the Web*).

1. Descomprime `ai-swe-suite.zip` en una carpeta fija, por ejemplo `C:\dev\ai-swe-suite`.
2. Abre **PowerShell** en `C:\dev\ai-swe-suite` y ejecuta:
   ```powershell
   Get-ChildItem -Path . -Recurse | Unblock-File
   ```
3. (Recomendado) Inicializa Git y súbelo a un repositorio privado en tu GitHub para versionar tus futuras mejoras:
   ```powershell
   git init
   git add .
   git commit -m "chore: initial ai-swe-suite setup"
   ```
4. Si PowerShell bloquea la ejecución de scripts locales por política de usuario, habilítala solo para tu usuario (no requiere Administrador):
   ```powershell
   Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned
   ```

---

## Paso 2: Instalar prerequisitos locales en Windows (5–10 min)

Ejecuta en PowerShell lo que te falte de la lista base:

```powershell
# 1. Node.js 22+ LTS (Node 20 esta prohibido por EOL abril 2026)
winget install OpenJS.NodeJS.LTS

# 2. Activar pnpm via Corepack
corepack enable
corepack prepare pnpm@10 --activate

# 3. Git y GitHub CLI (para crear Issues/PRs desde skills)
winget install Git.Git
winget install GitHub.cli
gh auth login

# 4. uv / uvx (para ejecutar Fetch MCP sin friccion)
winget install astral-sh.uv

# 5. Docker Desktop o Rancher Desktop (para Postgres 16 + Mailpit + Semgrep/Trivy local)
#    Descargar e instalar si aun no lo tienes activo.
```

### Herramientas clave de la suite (Ahorro de tokens y Assets SVG)

1. **`codebase-memory-mcp` (Binario local en C — Ahorro de tokens en lectura de código):**
   - Descarga el binario precompilado para Windows (`codebase-memory-mcp.exe`) desde los Releases oficiales en GitHub (`DeusData/codebase-memory-mcp`).
   - Guárdalo en `%USERPROFILE%\.local\bin\codebase-memory-mcp.exe` y añade `%USERPROFILE%\.local\bin` a tu variable de entorno `PATH` de usuario:
     ```powershell
     New-Item -ItemType Directory -Path "$env:USERPROFILE\.local\bin" -Force | Out-Null
     $UserPath = [Environment]::GetEnvironmentVariable("Path", "User")
     if ($UserPath -notlike "*$env:USERPROFILE\.local\bin*") {
       [Environment]::SetEnvironmentVariable("Path", "$UserPath;$env:USERPROFILE\.local\bin", "User")
     }
     ```
   - Cierra y reabre PowerShell y verifica: `codebase-memory-mcp --help`.
2. **`context-mode` y `Context7`:** Se ejecutan automáticamente bajo demanda vía `cmd /c npx` configurado en `global/mcp_config.global.json` (no requieren instalación manual previa).
3. **`vtracer` (Opcional, para fase `/web-assets` — PNG a SVG comercial a $0):**
   - Descarga el ejecutable Windows desde los Releases oficiales de `visioncortex/vtracer` y cópialo a `%USERPROFILE%\.local\bin\vtracer.exe` (o `cargo install vtracer` si tienes Rust).
4. **CLIs opcionales de despliegue y seguridad (cuando llegues a Fases 6–7):**
   - `winget install AquaSecurity.Trivy` (o usar Trivy vía Docker incluido en `/sec-shield`).
   - `pnpm add -g wrangler` (Cloudflare) y `pnpm add -g @railway/cli` (solo si usas Perfil Monorepo).

---

## Paso 3: Sincronizar configuración global en Google Antigravity

Desde `C:\dev\ai-swe-suite`, ejecuta:

```powershell
.\scripts\sync-global.ps1
```

Qué hace este script:
- Copia `global\AGENTS.md` → `%USERPROFILE%\.gemini\AGENTS.md` (creando backup automático si ya tenías uno).
- Copia `global\mcp_config.global.json` → `%USERPROFILE%\.gemini\config\mcp_config.json`.
- Audita todos tus binarios en `PATH` y te alerta si tu versión de Node es inferior a 22.

Luego ejecuta la auditoría de salud y seguridad de la propia suite:

```powershell
.\scripts\audit-suite.ps1
```

Debes ver:
- Presupuesto de reglas muy por debajo de `20,000` tokens (`[SALUDABLE]`).
- Los **18 `SKILL.md`** en `[OK]` con `description` <= 1,024 caracteres.
- Escaneo limpio de `AgentShield`.

---

## Paso 4: Verificar servidores MCP dentro de Google Antigravity

1. Abre **Google Antigravity** (o reinícialo si ya estaba abierto para que recargue `mcp_config.json`).
2. En el panel lateral del agente, abre **`…` → `MCP Servers` → `Manage MCP Servers`**.
3. Confirma que aparecen y conectan los **4 MCP globales**:
   - `context7`
   - `codebase-memory-mcp`
   - `context-mode`
   - `fetch` *(Nota: si no instalaste `uvx`, cambia el comando de `fetch` en `mcp_config.global.json` por `"command": "cmd", "args": ["/c", "npx", "-y", "@modelcontextprotocol/server-fetch"]` y vuelve a correr `sync-global.ps1`.)*
4. **MCPs por proyecto (`.agents/mcp_config.json`):** No los configures a nivel global. Cada proyecto tiene su propio archivo con:
   - `neon-dev` (requiere variable de entorno `NEON_DEV_API_KEY` de un proyecto/rama de desarrollo).
   - `penpot` (`disabled: true` por defecto; actívalo solo cuando trabajes en `/ux-system` o `/ui-builder` con el plugin de Penpot abierto).
   - `posthog-readonly` (`disabled: true` por defecto; actívalo al lanzar a producción con un Personal API Key de PostHog con permisos **Read-Only** en `POSTHOG_READONLY_PERSONAL_API_KEY`).

### Cómo definir las variables de entorno en Windows sin commitear secretos
```powershell
[Environment]::SetEnvironmentVariable("NEON_DEV_API_KEY", "tu_key_dev_aqui", "User")
[Environment]::SetEnvironmentVariable("POSTHOG_READONLY_PERSONAL_API_KEY", "phx_tu_key_readonly_aqui", "User")
```
*(Reinicia Antigravity tras definir nuevas variables de entorno de usuario para que herede los valores.)*

---

## Paso 5: Smoke Test End-to-End (10 minutos)

Antes de arrancar tu primer producto real, valida que el circuito completo funciona sobre un proyecto sandbox temporal:

### 1. Inicializar proyecto sandbox
```powershell
.\scripts\init-project.ps1 -TargetPath "C:\dev\smoke-test-app" -Profile "mvp"
.\scripts\audit-suite.ps1 -TargetPath "C:\dev\smoke-test-app"
```
Comprueba que `C:\dev\smoke-test-app` contiene:
- `AGENTS.md`
- `.agents\rules\` (5 reglas planas en Perfil MVP; 6 en Monorepo; +1 con `-IncludeMongo`)
- `.agents\skills\` (18 carpetas con `SKILL.md` descubribles por Antigravity)
- `.agents\templates\docs\` (9 plantillas Markdown)
- `.agents\mcp_config.json`
- `lefthook.yml`, `infra\docker-compose.dev.yml`, `.github\workflows\ci.yml`

### 2. Abrir `C:\dev\smoke-test-app` en Google Antigravity y probar 5 comandos
1. **Prueba de descubrimiento de skills y criterio crítico (`/idea-forge`):**
   - En el chat con **Gemini 4 Argon**, escribe:
     `/idea-forge Quiero hacer un SaaS de gestion de facturas para freelancers en España`
   - *Resultado esperado:* No te halaga ni escribe código; hace 1–2 preguntas incisivas de *The Mom Test* / *Shape Up* antes de redactar `docs/01-discovery/idea-brief.md`.
2. **Prueba de `Context7 MCP`:**
   - Escribe: `/btw Consulta en Context7 como se configura el adaptador Drizzle en Better Auth`
   - *Resultado esperado:* Invoca `context7` en una consulta lateral sin contaminar el hilo de `/idea-forge`.
3. **Prueba de `codebase-memory-mcp` + `context-mode`:**
   - Abre cualquier repo tuyo existente o el sandbox y pide: `"Indexa este repo con codebase-memory-mcp y lista los archivos principales"` y `"Ejecuta un comando de prueba a traves de context-mode"`.
4. **Prueba de continuidad (`/session-handoff`):**
   - Cambia el selector de modelo a **Gemini 4 Hydrogen** y escribe:
     `/session-handoff create`
   - *Resultado esperado:* Ejecuta `create-handoff.ps1`, redacta `docs/HANDOFF.md`, corre `validate-handoff.ps1` obteniendo `exit code 0` y te sugiere correr `/clear`.
   - Corre `/clear`, y luego escribe: `/session-handoff resume`
   - *Resultado esperado:* Ejecuta `check-staleness.ps1` (`[VIGENTE]`) y te presenta el resumen en <= 5 líneas con el siguiente paso exacto.
5. **Prueba de Docker local (Postgres 16 + Mailpit):**
   ```powershell
   cd C:\dev\smoke-test-app
   docker compose -f infra\docker-compose.dev.yml up -d
   docker compose -f infra\docker-compose.dev.yml ps
   ```
   - Verifica `postgres` (`healthy`) y abre `http://localhost:8025` para confirmar la bandeja de **Mailpit**.
   - Al terminar el smoke test, apaga los contenedores: `docker compose -f infra\docker-compose.dev.yml down -v`.

---

## Ciclo Operativo Diario (Chuleta Rápida)

| Fase | Comando en Antigravity | Modelo sugerido | Cuándo correr `/clear` |
| :--- | :--- | :--- | :--- |
| 1. Descubrimiento | `/idea-forge` → `/market-scout` | `4 Argon` | Tras aprobar `market-research.md` |
| 2. Producto & Tareas | `/prd-architect` → `/story-refiner` → `/task-decomposer` | `4 Argon` | Tras generar `tasks/*.md` |
| 3. UX & Assets | `/ux-system` → `/web-assets` | `4 Argon` / `4 Hydrogen` | Tras cerrar `DESIGN.md` y assets |
| 4. Arquitectura | `/arch-blueprint` | `4 Argon` | Tras pasar `/analyze` con 0 críticos |
| 5. Implementación | `/db-modeler`, `/api-builder`, `/ui-builder`, `/systematic-debug` | Según etiqueta tarea | **Después de cada tarea atómica** (previo `/session-handoff`) |
| 6. QA & Auditoría | `/qa-verifier` → `/code-auditor` *(sesión nueva paralela)* → `/sec-shield` | `4 Hydrogen` / `4 Argon` | Siempre sesión fresca para `/code-auditor` |
| 7. Deploy & Prod | `/ship-release` → `/prod-triage` | `4 Hydrogen` / `4 Argon` | Tras confirmar smoke test post-deploy |

### Cómo actualizar tus proyectos cuando mejores la suite
Edita tus reglas o skills **siempre en `C:\dev\ai-swe-suite`**, corre `.\scripts\audit-suite.ps1` y propaga a cualquier producto existente con:
```powershell
.\scripts\init-project.ps1 -TargetPath "C:\dev\mi-producto" -Profile "mvp" -Force
```
*(No sobreescribe `docs/` ni tu código fuente; solo refresca `.agents/rules/`, `.agents/skills/`, `.agents/templates/docs/` y plantillas si pasas `-Force` — si quieres preservar tu `AGENTS.md` o `.agents/mcp_config.json` personalizados del proyecto, usa `-RefreshSuiteOnly`.)*
