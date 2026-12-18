# System Design — {{PROJECT_NAME}}

- **Fecha:** YYYY-MM-DD
- **Perfil arquitectónico:** `mvp` (Next.js Fullstack) | `monorepo` (Next.js + NestJS + packages/shared)
- **ADRs relacionados:** `docs/03-architecture/adrs/`

## 1. Arquitectura de Alto Nivel
```mermaid
flowchart LR
  User[Navegador / Cliente] --> Web[Next.js App Router - Cloudflare]
  Web --> Auth[Better Auth]
  Web --> DB[(Neon PostgreSQL - Pooler)]
  Web --> Email[Resend / Mailpit]
  Web --> Obs[PostHog]
```

## 2. Fronteras de Dominio y Módulos
| Módulo | Responsabilidad | Capas (`domain`/`app`/`infra`) | Persistencia |
| :--- | :--- | :--- | :--- |
| `auth` | Sesiones, registro, recuperación | Better Auth + Drizzle | Neon SQL |
| | | | |

## 3. Contratos Compartidos y Errores de Dominio
- **Validación:** Esquemas Zod en `packages/shared` (o `src/shared/contracts`).
- **Errores tipados:** `ValidationError (400)`, `UnauthorizedError (401)`, `ForbiddenError (403)`, `NotFoundError (404)`, `ConflictError (409)`.

## 4. Seguridad y Modelado de Amenazas (STRIDE Web)
| Amenaza | Vector probable | Mitigación obligatoria en código |
| :--- | :--- | :--- |
| IDOR / Broken Access | Acceso por ID ajeno | Chequeo de propiedad en DAL / caso de uso |
| Fuga de datos RSC | Objeto DB pasado a Client Component | Mapeo explícito a View DTO |
| Bypass de middleware | Confiar solo en `middleware.ts` | Autorización repetida en cada Server Action / Guard |
| Abuso de Auth / Emails | Brute force o spam de verificación | Rate limit en Better Auth + cuota controlada Resend |

## 5. Topología de Despliegue ($0 Inicial)
- **Web / Edge:** Cloudflare Pages/Workers (`@opennextjs/cloudflare`), presupuesto CPU <= 10 ms/req.
- **Base de datos:** Neon PostgreSQL (`DATABASE_URL` con `-pooler` + `DIRECT_URL` para migraciones).
- **Backend Docker (si Perfil B):** Railway Free (Node 22 LTS, non-root, `/health`, `SIGTERM`).
- **Observabilidad:** PostHog (eventos `objeto_verbo` + Error Tracking con source maps).

## 6. Resultado de Auditoría de Consistencia Cruzada (`/analyze`)
- **Hallazgos `[CRÍTICO]`:** 0
- **Hallazgos `[ADVERTENCIA]`:** [Listar si existen]
