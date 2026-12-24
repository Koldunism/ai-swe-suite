---
name: ship-release
description: "Usar cuando un Pull Request o release ya pasó QA, auditoría de código y seguridad y se necesita preparar o ejecutar un despliegue seguro a producción: validar variables de entorno, correr migraciones Neon sin pérdida de datos, construir/desplegar a Cloudflare Pages/Workers o Railway Docker, subir source maps a PostHog y verificar con smoke tests y plan de rollback."
argument-hint: "[vX.Y.Z | rollback]"
disable-model-invocation: true
---

# Ship Release — Despliegue Seguro, Migraciones Neon y Smoke Test

- **Modelo recomendado:** `Claude Sonnet` (releases rutinarios con infra estable) o `Claude Opus` (cambios en Dockerfile, `wrangler.jsonc`, CI/CD o migraciones DDL complejas). Hereda el modelo de la sesión.
- **Invocación:** solo manual con `/ship-release` (`disable-model-invocation: true`): Claude nunca inicia un despliegue por iniciativa propia.
- **Dependencias:** `git`, `gh`, `pnpm`, `wrangler` CLI (Cloudflare), `railway` CLI (solo Perfil Monorepo), `docker` (si hay imagen NestJS), `Neon MCP` (solo dev/branching).
- **Referencia bajo demanda:** Leer [`references/deploy-cloudflare-railway-neon.md`](references/deploy-cloudflare-railway-neon.md) antes de configurar por primera vez `@opennextjs/cloudflare`, `wrangler.jsonc`, Railway o subida de source maps a PostHog.

## Ley de Hierro
**PROHIBIDO desplegar a producción sin verificación previa de QA + Seguridad, PROHIBIDO ejecutar migraciones destructivas acopladas al arranque del servidor, y PROHIBIDO disparar un deploy o mutación de producción sin confirmación explícita del usuario.** Todo despliegue sale con plan de rollback verificado y *smoke test* real post-deploy.

## Protocolo de Ejecución (6 Pasos Bloqueantes)

### Paso 1: Pre-Flight Check (Estado del Repo y Entorno)
Ejecuta en PowerShell:
```powershell
git status --short
git branch --show-current
node -v
```
Verifica obligatoriamente:
1. Árbol de trabajo limpio (cero cambios sin commitear) y rama sincronizada con `origin/main` (o rama de release aprobada).
2. `/qa-verifier`, `/code-auditor` y `/sec-shield` aprobaron **este mismo código**, no una versión anterior:
   ```powershell
   node "${CLAUDE_SKILL_DIR}/../qa-verifier/scripts/approvals.mjs" check qa audit security
   ```
   Con salida distinta de 0, **detente** y muestra qué falta o qué archivos cambiaron: se repite la compuerta afectada. El registro es local a este clon; si las compuertas corrieron en otra máquina, repítelas aquí. Solo el usuario puede decidir seguir sin una aprobación, y queda escrito en el Resumen de Release.
3. **Paridad de variables de entorno:** Compara `.env.example` y `env.ts` contra la lista de variables requeridas en Cloudflare / Railway. Confirma que **ningún secreto** usa prefijo `NEXT_PUBLIC_` y que `BETTER_AUTH_URL` / `trustedOrigins` apuntan al dominio real de producción.
4. **Control de Runtime:** Confirmar Node 22+ LTS en `package.json`, CI y `Dockerfile` (prohibido Node 20 EOL).

### Paso 2: Migraciones Seguras en Neon PostgreSQL (Si hay cambios en `drizzle/` o `migrations/`)
1. Inspecciona los archivos `.sql` pendientes de aplicar desde el último release (`git diff <ultimo-tag>..HEAD -- "*migrations*" "*drizzle*"`).
2. Confirma que la migración es **compatible hacia atrás** con el código actualmente en producción (patrón *Expand-and-Contract*, `SET LOCAL lock_timeout = '2s'`, sin `DROP COLUMN` prematuro). Exige la clasificación de `/db-modeler` por sentencia; si falta, hazla antes de seguir. El rollback del Paso 5 solo vale si el código anterior funciona con el esquema ya migrado.
3. Si la migración altera tablas pobladas o índices: probar primero contra una **rama temporal de Neon (*Neon Branching*)** usando `DIRECT_URL`.
4. **Gate de confirmación humana:** Muestra el SQL exacto a aplicar y solicita autorización explícita antes de ejecutar migraciones contra la base de producción vía `DIRECT_URL` (nunca `-pooler`).

### Paso 3: Estrategia de Despliegue según Perfil

#### Camino A — Next.js Fullstack en Cloudflare Pages / Workers (`$0` comercial)
1. **Adaptador por defecto:** Usar **`@opennextjs/cloudflare`** para estabilidad y soporte de `generateStaticParams` y plugins Next.js. *(Tratar `vinext` únicamente como experimento bajo ADR explícito mientras no soporte pre-renderizado estático en build).*
2. Verifica `wrangler.jsonc` / `open-next.config.ts`:
   - `compatibility_flags` con `nodejs_compat`.
   - `compatibility_date` actualizada.
   - Separación estricta entre `vars` públicas (build) y secretos runtime (`wrangler secret put`).
   - Presupuesto de CPU del tier gratuito: asegurar que ningún Worker/Route Handler ejecute cómputo síncrono pesado que exceda **10 ms de CPU**.
3. Ejecuta build de verificación Cloudflare en local (`pnpm build:cf` o `opennextjs-cloudflare build`) antes de desplegar.

#### Camino B — Backend NestJS en Docker / Railway (`$0` MVP)
1. Verifica `Dockerfile`:
   - *Multi-stage build* sobre `node:22-alpine` (o `slim`).
   - Usuario **no-root** explícito (`USER nestjs`).
   - `.dockerignore` excluyendo `.env*`, `node_modules`, `.git`, `.claude`, `.mcp.json`, `docs`, `tests`.
   - `CMD ["node", "dist/main.js"]` en formato exec (sin shell intermedio) para que `SIGTERM` dispare `app.enableShutdownHooks()` limpiamente.
   - Endpoint `GET /health` liviano (sin queries pesadas) configurado como healthcheck.
2. Verifica build local de imagen si modificaste dependencias o Dockerfile:
   ```powershell
   docker build -t app-api:release-check -f apps/api/Dockerfile .
   ```

### Paso 4: Subida de Source Maps a PostHog (Para `/prod-triage`)
Verifica que el pipeline de build o despliegue suba los *source maps* asociados al SHA de release (`git rev-parse --short HEAD`) hacia PostHog Error Tracking, para evitar trazas minificadas ilegibles en producción.

**Analítica realmente activa (primer release con PostHog):** no des por hecho que la cuenta existe porque el código ya integra PostHog.
1. Confirma con el owner que el proyecto de PostHog existe en la región que espera el código (UE: `https://eu.i.posthog.com`).
2. Las variables `NEXT_PUBLIC_*` se incrustan **al compilar**: cargarlas en el hosting no cambia nada hasta el siguiente build y deploy. Comprueba en el JavaScript publicado que la clave `phc_` está presente, sin imprimirla entera.
3. Con `cookieless_mode` en el SDK, PostHog **descarta** los eventos si el proyecto no tiene activado *Settings → Project → Web analytics → Enable cookieless tracking*. Viene apagado y PostHog nunca lo activa solo.
4. Prueba desde un navegador sin bloqueador de anuncios ni Do Not Track. Los eventos pueden tardar unos minutos en aparecer: refresca antes de diagnosticar uno como perdido.

### Paso 5: Confirmación Humana y Ejecución del Deploy
Presenta el resumen compacto del release:
- Commit SHA + resumen de cambios.
- Migraciones SQL aplicadas/pendientes.
- Variables nuevas requeridas.
- **Plan de Rollback exacto** (ID de despliegue previo en Cloudflare/Railway y confirmación de compatibilidad DB).

Solo tras aprobación explícita del usuario, dispara el deploy (vía `git push origin main` / GitHub Actions, `wrangler deploy` o `railway up`).

### Paso 6: Smoke Test Automatizado Post-Deploy
Una vez activo el despliegue, ejecuta en PowerShell contra la URL real de producción (ver [`references/deploy-cloudflare-railway-neon.md`](references/deploy-cloudflare-railway-neon.md)):
1. Verificar `HTTP 200` en landing/home y `/health`.
2. Verificar presencia de headers de seguridad (`Strict-Transport-Security`, `X-Content-Type-Options`, `Content-Security-Policy`, `Referrer-Policy`).
3. Verificar que una ruta privada devuelva `401`/`302` sin sesión (confirmando que Auth está activa en producción).
4. Etiquetar release en Git si corresponde (`git tag -a vX.Y.Z -m "..."`).

## Modo rollback (`/ship-release rollback`)
Para contener un incidente. **No pasa por los Pasos 1 a 5:** vuelve a una versión que ya estuvo en producción, así que no exige aprobaciones, árbol limpio ni sincronizar con `main`.
1. Identifica la versión activa y la anterior sana (Cloudflare Workers: `wrangler deployments list`; en Pages, Railway u otra plataforma, la lista de despliegues de su panel).
2. Comprueba si entre ambas hubo migraciones y si el código anterior funciona con el esquema actual. Si no, dilo: volver puede empeorar el daño.
3. Muestra versión de destino, qué se pierde y cómo deshacerlo. **Espera un sí explícito.**
4. Ejecuta (Cloudflare Workers: `wrangler rollback <version-id>`; en las demás, la opción de rollback o redeploy de su panel) y corre el *smoke test* del Paso 6.
5. Avisa de que `main` sigue teniendo el código defectuoso: hasta revertirlo o corregirlo, el próximo deploy lo vuelve a publicar.

## Tabla Anti-Racionalización

| Excusa común | Realidad / Regla obligatoria |
| :--- | :--- |
| "Meto `pnpm db:migrate` en el `ENTRYPOINT` de Docker para que corra solo al arrancar." | Si escalan 2 contenedores simultáneos o una migración falla a mitad, rompes el arranque y dejas el servicio en crash-loop. Separa migración (via `DIRECT_URL`) del despliegue de código. |
| "Ya pasó el build de Next.js normal, seguro corre en Cloudflare Workers." | `@opennextjs/cloudflare` tiene restricciones de módulos Node nativos y tamaño de bundle. Correr siempre el build del adaptador antes de desplegar. |
| "El deploy dijo 'Success' en el panel, ya terminamos." | Un deploy exitoso puede fallar en runtime por una env var faltante o header roto. El *smoke test* contra la URL viva es obligatorio. |
| "No hace falta plan de rollback, es un cambio chico." | Los cambios "chicos" que rompen Auth o una env var son los que más rápido necesitan revertirse en 60 segundos. Documentar siempre el comando/ID de rollback. |

## Stop Conditions
- **Éxito:** Migraciones aplicadas limpiamente (si hubo), despliegue vivo en producción, *smoke test* con `exit code 0` (status + headers + auth gate) y plan de rollback registrado.
- **Fallo en Smoke Test:** Detener inmediatamente, no improvisar hotfixes directos en producción; proponer ejecutar rollback al despliegue anterior y abrir `/prod-triage` o `/systematic-debug`.

## Verification-Before-Completion Gate
Entrega el **Resumen de Release** con: (1) Commit SHA y URL desplegada, (2) resultado exacto del *smoke test* PowerShell (códigos HTTP y headers verificados), (3) estado de migraciones y source maps, y (4) comando/paso exacto de rollback listo por si surge un incidente.
