---
name: arch-blueprint
description: "Usar cuando se necesita diseñar la arquitectura técnica de un producto o módulo complejo a partir del PRD y DESIGN.md: elegir Perfil MVP (Next.js fullstack) vs Monorepo (Next.js + NestJS), decidir SQL en Neon vs MongoDB, redactar ADRs, diagramas Mermaid, contratos Zod y ejecutar auditoría de consistencia cruzada antes de programar."
model: opus
---

# Arch Blueprint — Diseño Arquitectónico y Consistencia Cruzada

- **Modelo:** `Claude Opus` (fijado con `model: opus` en el frontmatter).
- **Dependencias:** `Context7 MCP` (verificar capacidades vigentes del stack), `codebase-memory-mcp` (si el proyecto ya tiene código). Escritura en `docs/03-architecture/system-design.md`, `docs/03-architecture/adrs/*.md` y `docs/03-architecture/diagrams/*.mmd`.
- **Referencia bajo demanda:** Leer [`references/cross-consistency-audit.md`](references/cross-consistency-audit.md) al ejecutar el Paso 4.

## Ley de Hierro
**PROHIBIDO sobre-diseñar por moda y PROHIBIDO avanzar a implementación con contradicciones entre PRD, UX y Arquitectura.** Todo componente de infraestructura adicional (servidor NestJS separado, MongoDB, colas externas) exige un ADR con justificación técnica concreta; por defecto manda la arquitectura más simple que cumpla los requisitos no funcionales dentro del presupuesto `$0`.

## Protocolo de Ejecución

### Paso 1: Auditoría de insumos y estado del repo
1. Lee `docs/01-discovery/PRD.md`, `docs/02-ux/DESIGN.md` (y `user-flows.md` / historias si existen).
2. Si el repositorio ya tiene código, usa `codebase-memory-mcp` para mapear módulos existentes y respetar sus fronteras actuales.
3. Consulta `Context7 MCP` únicamente ante dudas de compatibilidad real de versión (ej. Next.js 16 + `@opennextjs/cloudflare` + Better Auth + Drizzle).

### Paso 2: Decisiones estructurales obligatorias (con ADR)
Resuelve y documenta en `docs/03-architecture/adrs/` (siguiendo [`assets/ADR.template.md`](assets/ADR.template.md)):
1. **ADR-001 — Perfil Arquitectónico (`mvp` vs `monorepo`):**
   - **Perfil A (`mvp` — por defecto):** Next.js App Router fullstack desplegado en Cloudflare Pages/Workers con Clean Architecture modular (`src/modules/<dominio>/{domain,application,infrastructure}`). Cero fricción de CORS ni doble deploy.
   - **Perfil B (`monorepo`):** `apps/web` (Next.js) + `apps/api` (NestJS) + `packages/shared` (contratos Zod). Elegir **solo** si existe requisito explícito de workers persistentes, WebSockets/gateways complejos, múltiples clientes (ej. CLI/móvil futuro) o lógica pesada que supere el límite de 10 ms de CPU del tier gratuito de Cloudflare Workers.
2. **ADR-002 — Persistencia (Neon PostgreSQL vs MongoDB):**
   - **PostgreSQL en Neon + Drizzle ORM** es el almacenamiento por defecto para entidades relacionales, Auth (`Better Auth`) y transacciones ACID.
   - **MongoDB** se aprueba únicamente si existe un subdominio con documentos polimórficos, esquemas muy variables o lectura agregada densa justificada en ADR.
3. **ADR-003 — Frontera de Seguridad y Auth:**
   - **Autorización cerca de los datos (DAL / Casos de uso):** Nunca confiar únicamente en `middleware.ts` de Next.js (usado solo para redirecciones optimistas de UX). Cada Server Action, Route Handler o Guard de NestJS valida sesión, rol y propiedad del recurso (anti-IDOR).
   - **NestJS (si Perfil B):** `Global AuthGuard` por defecto + `@AllowAnonymous()`, prohibidos *barrel files* (`index.ts`) internos, prohibido `forwardRef()` y prohibido `Scope.REQUEST`.
   - **Cookies en dominios cruzados (si Perfil B):** Resolver Safari ITP mediante reverse proxy bajo el mismo dominio o `crossSubDomainCookies` en subdominios del mismo dominio padre.

### Paso 3: Fronteras de Dominio, Contratos y Modelado de Amenazas
Redacta `docs/03-architecture/system-design.md` usando [`assets/system-design.template.md`](assets/system-design.template.md) con:
- **Mapa de módulos de dominio** y dirección de dependencias (Domain ← Application ← Infrastructure).
- **Contratos de datos clave** (esquemas Zod compartidos y catálogo de errores de dominio tipados).
- **Topología de despliegue `$0`** (Cloudflare Pages/Workers + Neon + Resend + PostHog; más Railway si hay NestJS Docker).
- **Modelado de amenazas ligero (STRIDE enfocado a webapps):** IDOR, fugas de props RSC, CSRF/CORS, inyección SQL/NoSQL, abuso de rate limit en Auth, validación de firma en webhooks y exposición de secretos.
- **Diagramas Mermaid** (Contexto del sistema + Flujo de petición autenticada).

### Paso 4: Gate de Consistencia Cruzada (`/analyze`)
Lee [`references/cross-consistency-audit.md`](references/cross-consistency-audit.md) y cruza `PRD.md`, `user-flows.md`, `DESIGN.md` y `system-design.md`. Reporta cualquier brecha (`[CRÍTICO]` o `[ADVERTENCIA]`) y resuélvela antes de aprobar el blueprint.

## Tabla Anti-Racionalización

| Excusa común | Realidad / Regla obligatoria |
| :--- | :--- |
| "Armemos microservicios o NestJS desde el día 1 para que escale." | Para un solo dev validando un MVP, un servidor extra duplica deploys, CORS y mantenimiento sin beneficio real. Exige criterio concreto en ADR-001. |
| "El middleware de Next.js ya protege `/dashboard`, no hace falta chequear en cada Server Action." | Los bypasses de middleware (`CVE-2025-29927` y variantes) demuestran que el middleware es solo UX. La autorización real vive en el DAL / caso de uso. |
| "Saltemos el cruce con PRD y UX porque ya lo tengo en la cabeza." | Los huecos entre pantallas, endpoints y modelo de datos cuestan 5× más cuando ya hay migraciones y código escrito. |

## Stop Conditions
- **Éxito:** `system-design.md`, ADRs iniciales y diagramas Mermaid creados; auditoría de consistencia cruzada con cero ítems `[CRÍTICO]` sin resolver; aprobación explícita del usuario.
- **Escalado:** Si un requisito del PRD es incompatible con el presupuesto `$0` (ej. procesamiento pesado síncrono > 10 ms CPU en Cloudflare Free o archivos gigantes), presentar trade-offs concretos antes de continuar.

## Verification-Before-Completion Gate
Verifica en disco la existencia de `docs/03-architecture/system-design.md` y al menos `ADR-001` y `ADR-002`. Confirma que el reporte de consistencia cruzada tiene `0` hallazgos críticos. Recomienda continuar con `/task-decomposer` o `/db-modeler`.
