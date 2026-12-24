---
name: db-modeler
description: "Usar cuando se necesita modelar tablas PostgreSQL en Neon con Drizzle ORM, crear migraciones zero-downtime, configurar Better Auth y Resend/Mailpit, o modelar colecciones e índices ESR en MongoDB (solo si existe ADR) verificando todo contra Docker local antes de tocar Neon."
argument-hint: "[T-XX]"
model: opus
---

# DB Modeler — Neon PostgreSQL, Drizzle, Better Auth y MongoDB

- **Modelo:** `Claude Opus` (fijado con `model: opus` en el frontmatter).
- **Dependencias:** `Context7 MCP` (syntax vigente de `drizzle-orm`, `drizzle-kit`, `better-auth`), `Neon MCP` (solo entorno dev/branching), `Docker` local (`infra/docker-compose.dev.yml`) y CLI `pnpm`.
- **Referencia bajo demanda:** Leer [`references/neon-zero-downtime-and-mongo.md`](references/neon-zero-downtime-and-mongo.md) antes de escribir migraciones en tablas con datos o modelar MongoDB.

## Ley de Hierro
**PROHIBIDO usar `drizzle-kit push` en producción, PROHIBIDO ejecutar migraciones DDL sin `DIRECT_URL` ni `lock_timeout`, y PROHIBIDO inventar criptografía o sesiones de autenticación a mano.** Toda evolución de esquema debe versionarse como migración SQL verificada en Docker local (o una rama de Neon).

## Protocolo de Ejecución

### Paso 1: Verificar contexto, ADR y entorno local
1. Lee `docs/03-architecture/system-design.md` y la tarea atómica en `docs/04-specs/tasks/`.
2. Consulta `Context7 MCP` para las versiones exactas de `drizzle-orm`, `drizzle-kit` y `better-auth` instaladas en `package.json`.
3. Verifica en `.env.example` / `env.ts` que existen separadas:
   - `DATABASE_URL` → conexión con `-pooler` y `?sslmode=require&channel_binding=require` (runtime app).
   - `DIRECT_URL` → conexión directa sin `-pooler` y `?sslmode=require&channel_binding=require` (migraciones DDL y `drizzle.config.ts`).

### Paso 2: Diseño de Esquema SQL (Neon + Drizzle ORM)
Aplica sin excepciones:
- Claves primarias consistentes (UUIDv7 / `uuid().defaultRandom()` o `text` compatible con Better Auth).
- Fechas siempre en `timestamp({ withTimezone: true })` (`timestamptz` UTC).
- Valores monetarios siempre en `integer` (centavos) o `numeric`, jamás `real`/`doublePrecision`.
- Toda clave foránea (`references(...)`) lleva **índice explícito** en la columna hija y política clara de `onDelete` (`cascade`, `restrict` o `set null`).
- Consultas de listado preparadas para paginación por cursor o `limit` estricto con índices compuestos adecuados.
- Si es una tabla nueva o alteración sobre un producto ya en producción, leer [`references/neon-zero-downtime-and-mongo.md`](references/neon-zero-downtime-and-mongo.md) y aplicar **Expand-and-Contract**, `SET LOCAL lock_timeout = '2s'`, `NOT VALID` para `NOT NULL` y `CREATE INDEX CONCURRENTLY`.

### Paso 3: Integración de Better Auth + Resend / Mailpit (si la tarea incluye Auth)
1. Configura Better Auth con el adaptador oficial de Drizzle apuntando a tu instancia `db`.
2. Genera el esquema de tablas de Auth (`user`, `session`, `account`, `verification`) usando el CLI de Better Auth y conviértelo en una migración Drizzle versionada.
3. Configura endurecimiento obligatorio:
   - `BETTER_AUTH_SECRET` validado con longitud mínima de 32 caracteres en `env.ts`.
   - `trustedOrigins` explícitos (localhost + dominio productivo + previews si aplica).
   - `httpOnly: true`, `useSecureCookies: process.env.NODE_ENV === "production"`, y *rate limiting* activado en login, registro y recuperación de contraseña.
   - Adaptador de email desacoplado por puerto: **Mailpit** (`SMTP localhost:1025`, UI `http://localhost:8025`) en desarrollo local y **Resend** en producción.

### Paso 4: Modelado MongoDB (SOLO si existe ADR aprobado)
Si el proyecto incluye MongoDB por ADR:
1. Lee la sección MongoDB de [`references/neon-zero-downtime-and-mongo.md`](references/neon-zero-downtime-and-mongo.md).
2. Documenta los 3 patrones de consulta principales, valida con esquema Zod en la frontera, prohíbe arrays sin cota (*unbounded arrays*), crea índices compuestos en orden **ESR** (*Equality → Sort → Range*) y fija `maxTimeMS`.

### Paso 5: Generación, Migración y Verificación en Local
Ejecuta en PowerShell contra el Postgres local en Docker (o rama dev de Neon):
```powershell
pnpm db:generate
pnpm db:migrate
pnpm typecheck
```
Si hay seeds de desarrollo, verifica que sean **idempotentes** (`onConflictDoNothing()` / `upsert`) ejecutándolos 2 veces seguidas sin fallo.

**Si el producto ya está en producción,** clasifica cada sentencia con la tabla "Compatibilidad con la versión desplegada" de [`references/neon-zero-downtime-and-mongo.md`](references/neon-zero-downtime-and-mongo.md) y declara en la tarea: **Compatible** (con la prueba ejecutada o la fila que lo justifica) o **Necesita varios releases** (cuáles y en qué orden). Di también si se puede volver al código anterior sin deshacer la migración.

## Tabla Anti-Racionalización

| Excusa común | Realidad / Regla obligatoria |
| :--- | :--- |
| "Corro `drizzle-kit push` rápido para no crear archivos de migración." | `db push` destruye trazabilidad, impide rollbacks controlados y falla en CI/CD. Usa siempre `drizzle-kit generate` + `migrate`. |
| "Uso la misma `DATABASE_URL` con `-pooler` para migrar, suele andar." | PgBouncer en modo `transaction` rompe locks de sesión, migraciones complejas y `CREATE INDEX CONCURRENTLY`. Usa siempre `DIRECT_URL`. |
| "Agrego `NOT NULL` directo en la tabla `users`, total es una línea SQL." | En PostgreSQL con tráfico adquiere `ACCESS EXCLUSIVE` y escanea toda la tabla, bloqueando lecturas y escrituras. Usa `CHECK ... NOT VALID` → `VALIDATE` → `SET NOT NULL`. |
| "Guardo los eventos dentro de un array en el documento de usuario en Mongo." | Un array sin cota rompe el límite BSON de 16 MB y dispara el costo de re-indexación. Usa patrón *Bucket* o colección separada. |

## Stop Conditions
- **Éxito:** Esquemas Drizzle/Mongo tipados, migración SQL inspeccionada y aplicada con `exit code 0` en local/rama dev, seeds idempotentes y `pnpm typecheck` en verde.
- **Escalado destructivo:** Si una migración requiere `DROP COLUMN`, `DROP TABLE` o `ALTER COLUMN TYPE` sobre datos existentes en producción, detener y pedir confirmación explícita del plan *Expand-and-Contract* antes de aplicar.

## Verification-Before-Completion Gate
Inspecciona el archivo `.sql` generado por `drizzle-kit generate` línea por línea (verificando que no haya drops inesperados y que exista `lock_timeout` si es DDL en producción), confirma `pnpm db:migrate` y `pnpm typecheck` con `exit code 0` en el mismo turno.
