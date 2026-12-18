# Constitución del Proyecto: {{PROJECT_NAME}}

## 1. Propósito y Perfil
- **Descripción:** [Completar tras `/idea-forge` en 2 líneas]
- **Perfil arquitectónico:** {{PROFILE}} (`mvp` = Next.js Fullstack | `monorepo` = Next.js + NestJS + packages/shared)
- **Almacenamiento activo:** PostgreSQL (Neon + Drizzle ORM + Better Auth){{MONGO_NOTE}}
- **Hosting objetivo:** Cloudflare Pages/Workers (y Railway si aplica backend Docker)

## 2. Comandos Deterministas del Repositorio
```powershell
pnpm install              # Instalar dependencias
pnpm dev                  # Levantar entorno local
pnpm typecheck            # Verificar tipos (tsc --noEmit)
pnpm lint                 # Biome check
pnpm test                 # Tests unitarios e integración (Vitest)
pnpm test:e2e             # Tests E2E (Playwright)
pnpm build                # Build de producción
pnpm db:generate          # Generar migración SQL con Drizzle Kit
pnpm db:migrate           # Aplicar migraciones vía DIRECT_URL
```

## 3. Mapa de Artefactos Fuente de Verdad
- Estado vivo de sesión: `docs/HANDOFF.md`
- Idea y mercado: `docs/01-discovery/idea-brief.md`, `market-research.md`, `PRD.md`
- UX y Design System: `docs/02-ux/user-flows.md`, `docs/02-ux/DESIGN.md`
- Arquitectura y ADRs: `docs/03-architecture/system-design.md`, `docs/03-architecture/adrs/`
- Historias y tareas: `docs/04-specs/stories/`, `docs/04-specs/tasks/`
- Plantillas de documentos: `assets/` de cada skill (`.claude/skills/<skill>/assets/*.template.md`)

## 4. Restricciones Específicas de Este Producto
- [Añadir reglas de dominio críticas, ej. "Todos los montos monetarios se guardan en centavos (integer), nunca float"]
- [Añadir integraciones externas activas, ej. "Emails vía Mailpit local / Resend en producción"]
