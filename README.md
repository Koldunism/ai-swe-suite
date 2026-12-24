# ai-swe-suite

Suite personal de ingeniería de software **AI-First** para **Claude Code** en **Windows (PowerShell)**, diseñada para llevar ideas de negocio desde el descubrimiento hasta producción a **$0 adicional** sobre tu suscripción de Claude.

## Stack Consolidado ($0 adicional)
- **Núcleo IA:** Claude Code (`Claude Opus` + `Claude Sonnet`) + `CLAUDE.md` / `AGENTS.md` + `.claude/rules/` + `.claude/skills/`.
- **Ahorro de Tokens:** Controles nativos (`/compact`, `/btw`, `/rewind`, `/clear`, `/context`), subagente `Explore` + `codebase-memory-mcp` + plugin `context-mode`.
- **Negocio & Docs:** GitHub Issues/Projects (`gh` CLI) + Markdown en Git + `WebSearch`/`WebFetch` nativos + `Context7 MCP`.
- **UX/UI & Assets:** `Penpot MCP` + `DESIGN.md` + SVG escrito por Claude + `VTracer` CLI + `lucide-react` + CSS/Motion/Remotion (raster rico: generador externo con licencia comercial).
- **Stack Técnico:** TypeScript (`strict`), Node.js 22+ LTS, `pnpm`, Next.js (App Router) + React 19, NestJS (Perfil Monorepo), **Neon PostgreSQL** + **Drizzle ORM** + **Better Auth** + **Resend/Mailpit**, MongoDB condicional (por ADR).
- **Calidad & Seguridad:** `Playwright MCP` / Claude in Chrome para verificación en navegador real, `Biome`, `Vitest`, `Playwright`, `Lefthook`, GitHub Actions, `Semgrep CE`, `Trivy`, `AgentShield`.
- **Deploy & Producción:** Cloudflare Pages/Workers (`@opennextjs/cloudflare`), Railway Free (Docker NestJS), **PostHog Free** (MCP estrictamente solo lectura).

## Estructura del Repositorio Maestro
- `global/`: Constitución global (`CLAUDE.md` → `~/.claude/CLAUDE.md`) y MCPs de ámbito usuario (`mcp.user.json`).
- `rules/`: 8 reglas con formato `.claude/rules/` (1 siempre activa + 7 cargadas por `paths:`).
- `skills/`: 21 skills de Claude Code en 7 fases: 20 propios y `frontend-design`, copiado sin cambios de [`anthropics/skills`](https://github.com/anthropics/skills) (Apache 2.0, ver su `NOTICE.md`). Cada skill contiene: `SKILL.md` + `references/` (detalle bajo demanda), `assets/` (plantillas de docs) y `scripts/` (PowerShell o Node deterministas, invocados vía `${CLAUDE_SKILL_DIR}`). Algunos usan archivos de `qa-verifier` y `sec-shield`: instálalos juntos.
- `templates/`: Plantillas de proyecto (`project-AGENTS`, `project-CLAUDE`, `.mcp.json`, `.claude/settings.json` con permisos, `.claude/settings.local.json`), CI/CD, Docker y `lefthook.yml`.
- `scripts/`: Scripts PowerShell (`sync-global.ps1`, `init-project.ps1`, `audit-suite.ps1`).
- `tests/`: Tests de los scripts que deciden las compuertas: `node --test "tests/*.test.mjs"` (descarga Vitest a una carpeta temporal).
- `INSTALL_AND_SMOKE_TEST.md`: Guía de instalación en Windows y verificación E2E en Claude Code.

## Frontmatter de los skills (Claude Code)
| Skill | Campos clave |
| :--- | :--- |
| Fases de razonamiento profundo (`idea-forge`, `market-scout`, `prd-architect`, `story-refiner`, `task-decomposer`, `ux-system`, `arch-blueprint`, `db-modeler`, `systematic-debug`) | `model: opus` |
| Mecánicos (`project-scaffold`, `web-assets`, `qa-verifier`, `session-handoff`) | `model: sonnet` |
| Mixtos (`api-builder`, `ui-builder`, `open-pr`, `ship-release`) | heredan el modelo de la sesión |
| `qa-verifier` | `context: fork` + `background: false` (quien implementa no certifica su propio trabajo; conserva el navegador) |
| `code-auditor`, `sec-shield` | `context: fork` (subagente aislado, sin sesgo de la sesión implementadora) + `disallowed-tools` de escritura |
| `prod-triage` | `disallowed-tools: Edit, Write, NotebookEdit` (solo lectura) |
| `ship-release` | `disable-model-invocation: true` (solo manual: Claude nunca despliega por iniciativa propia) |

> Estos campos son específicos de Claude Code. Para subir un skill a claude.ai o a la Skills API, deja solo `name`, `description`, `license`, `compatibility`, `metadata` y `allowed-tools`.

## Arranque Rápido en Windows (PowerShell)

> **Si descargaste el `.zip`:** desbloquea los scripts de Windows:
> ```powershell
> Get-ChildItem -Path . -Recurse | Unblock-File
> ```

1. Sincronizar configuración global hacia `%USERPROFILE%\.claude\` (CLAUDE.md, MCP de usuario y plugin `context-mode`):
   ```powershell
   .\scripts\sync-global.ps1
   ```
2. Auditar la suite (presupuesto de contexto, formato de reglas/skills y `AgentShield`):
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
4. Abrir el proyecto con `claude` y arrancar con `/idea-forge`.

Consulta `INSTALL_AND_SMOKE_TEST.md` para la guía detallada.

## Licencia
[MIT](LICENSE), salvo `skills/03-ux-assets/frontend-design/` (Apache 2.0, de Anthropic).
