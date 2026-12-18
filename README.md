# ai-swe-suite

Suite personal de ingeniería de software **AI-First** para **Google Antigravity + Gemini** en **Windows (PowerShell)**, diseñada para llevar ideas de negocio desde el descubrimiento hasta producción a **$0 adicional** sobre tu suscripción actual de Google AI.

## Stack Consolidado ($0 adicional)
- **Núcleo IA:** Google Antigravity (`Gemini 4 Argon` + `Gemini 4 Hydrogen`) + `AGENTS.md` + `.agents/rules/` + `.agents/skills/`.
- **Ahorro de Tokens:** Controles nativos (`/compact`, `/btw`, `/rewind`, `/clear`, `/context`) + `codebase-memory-mcp` + `context-mode`.
- **Negocio & Docs:** GitHub Issues/Projects (`gh` CLI) + Markdown en Git + `Fetch MCP` + `Context7 MCP`.
- **UX/UI & Assets:** `Penpot MCP` + `DESIGN.md` + **Nano Banana 3** (nativo) + `VTracer` CLI + `lucide-react` + CSS/Motion/Remotion.
- **Stack Técnico:** TypeScript (`strict`), Node.js 22+ LTS, `pnpm`, Next.js (App Router) + React 19, NestJS (Perfil Monorepo), **Neon PostgreSQL** + **Drizzle ORM** + **Better Auth** + **Resend/Mailpit**, MongoDB condicional (por ADR).
- **Calidad & Seguridad:** Navegador integrado de Antigravity, `Biome`, `Vitest`, `Playwright`, `Lefthook`, GitHub Actions, `Semgrep CE`, `Trivy`, `AgentShield`.
- **Deploy & Producción:** Cloudflare Pages/Workers (`@opennextjs/cloudflare`), Railway Free (Docker NestJS), **PostHog Free** (MCP estrictamente solo lectura).

## Estructura del Repositorio Maestro
- `global/`: Constitución global (`AGENTS.md`) y MCPs globales (`mcp_config.global.json`).
- `rules/`: 7 reglas pasivas con carga contextual (`.agents/rules/*.md`).
- `skills/`: 18 skills en 7 fases (estándar `agentskills.io`) + `references/` + scripts deterministas PowerShell.
- `templates/`: Plantillas de proyecto, 9 plantillas de docs, CI/CD, Docker y `lefthook.yml`.
- `scripts/`: Scripts nativos PowerShell para Windows (`sync-global.ps1`, `init-project.ps1`, `audit-suite.ps1`).
- `INSTALL_AND_SMOKE_TEST.md`: Guía completa paso a paso de instalación en Windows y verificación E2E en Antigravity.

## Arranque Rápido en Windows (PowerShell)

> **Importante si descargaste el `.zip`:** Antes o después de descomprimir, desbloquea los scripts de Windows:
> ```powershell
> Get-ChildItem -Path . -Recurse | Unblock-File
> ```

1. Sincronizar configuración global hacia `%USERPROFILE%\.gemini\`:
   ```powershell
   .\scripts\sync-global.ps1
   ```
2. Auditar la suite (presupuesto de tokens, frontmatter YAML y `AgentShield`):
   ```powershell
   .\scripts\audit-suite.ps1
   ```
3. Inicializar un producto nuevo:
   ```powershell
   # Perfil A (MVP Next.js Fullstack + Neon)
   .\scripts\init-project.ps1 -TargetPath "C:\dev\mi-mvp" -Profile "mvp"

   # Perfil B (Monorepo Next.js + NestJS + packages/shared + Neon + MongoDB opcional)
   .\scripts\init-project.ps1 -TargetPath "C:\dev\mi-plataforma" -Profile "monorepo" -IncludeMongo
   ```

Consulta `INSTALL_AND_SMOKE_TEST.md` para la guía detallada de instalación de binarios, MCPs y prueba de humo en Google Antigravity.
