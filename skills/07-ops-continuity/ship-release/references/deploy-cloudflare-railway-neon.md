# Referencia de Despliegue: Cloudflare Workers/Pages + Railway + Neon + PostHog

## 1. Next.js en Cloudflare (`$0` Comercial)

### Adaptador: `@opennextjs/cloudflare` vs `vinext`
- **Estándar de la suite:** `@opennextjs/cloudflare` (estabilidad productiva, soporte de App Router, Server Actions y `generateStaticParams`).
- **Cuándo evaluar `vinext`:** Solo mediante ADR dedicado para experimentos puros donde no se requiera pre-renderizado estático en build (`generateStaticParams`).

### Puntos críticos de `wrangler.jsonc`
- Activar `"compatibility_flags": ["nodejs_compat"]` y una `"compatibility_date"` reciente.
- Jamás commitear secretos en `"vars"`; usar `pnpm exec wrangler secret put NOMBRE_SECRETO` o Cloudflare Dashboard Secrets.
- **Presupuesto Free Tier:** 100,000 requests/día, **10 ms de tiempo de CPU** por invocación en Workers (el tiempo de espera de red hacia Neon/Resend NO cuenta como CPU, pero parseos masivos, bcrypt con rondas exageradas o procesamiento síncrono de imágenes SÍ queman esos 10 ms).
  - *Tip Auth en Edge/Workers:* En Better Auth sobre Cloudflare Free, usar hashing compatible con WebCrypto / scrypt calibrado dentro del presupuesto de CPU o delegar carga pesada al backend Docker (Perfil B).

## 2. Backend NestJS en Railway Free (`$0` MVP)
- **Limitaciones Free a recordar:** 1 proyecto (hasta 3 servicios), 1 vCPU / 0.5 GB RAM, contenedores entran en reposo (*sleep*) tras inactividad y despiertan en el siguiente request; sin dominio custom en Free (usar proxy desde Cloudflare Workers o upgrade a Hobby $5/mes / VPS Coolify al lanzar comercialmente).
- **Graceful Shutdown obligatorio en `main.ts`:**
  ```ts
  app.enableShutdownHooks();
  ```
  Combinado con `CMD ["node", "dist/main.js"]` en Dockerfile, `SIGTERM` de Railway drena requests activos y cierra pools de Postgres/Mongo limpiamente.
- **Healthcheck:** Configurar `GET /health` que responda `200 OK` rápido (`{ status: "ok", uptime }`) sin bloquear en consultas costosas.

## 3. Flujo de Migración Segura con Neon Branching
1. Crear rama temporal desde producción en Neon (vía CLI `neonctl branches create` o Neon Console) para probar DDL riesgoso.
2. Apuntar `DIRECT_URL` temporalmente a la rama de prueba y correr `pnpm db:migrate`.
3. Verificar plan y datos; eliminar la rama temporal.
4. Ejecutar `pnpm db:migrate` contra `DIRECT_URL` de producción **antes** del cambio de tráfico de la nueva versión.

## 4. Source Maps en PostHog (Error Tracking legible)
- Asegurar `productionBrowserSourceMaps: true` (o CLI `@posthog/cli sourcemap inject` & `upload`) en CI para que las trazas de frontend y servidor en PostHog muestren archivo y línea TypeScript reales en vez de chunks minificados.
- Configurar `POSTHOG_CLI_TOKEN` solo en CI (nunca en cliente).

## 5. Script de Smoke Test Post-Deploy (PowerShell)
```powershell
$BaseUrl = "https://tu-app.pages.dev"

Write-Host "==> 1. Verificando Home y Headers de Seguridad"
$HomeRes = Invoke-WebRequest -Uri "$BaseUrl/" -Method Get -UseBasicParsing -MaximumRedirection 5
Write-Host "HTTP $($HomeRes.StatusCode)"
foreach ($H in @("Strict-Transport-Security", "X-Content-Type-Options", "Referrer-Policy", "Content-Security-Policy")) {
    $Val = $HomeRes.Headers[$H]
    if ($Val) { Write-Host "  [OK]    $H" -ForegroundColor Green }
    else      { Write-Host "  [FALTA] $H" -ForegroundColor Yellow }
}

Write-Host "==> 2. Verificando Health Endpoint"
$Health = Invoke-RestMethod -Uri "$BaseUrl/api/health" -Method Get
$Health | ConvertTo-Json -Compress

Write-Host "==> 3. Verificando Auth Gate (debe rechazar sin sesion)"
try {
    Invoke-WebRequest -Uri "$BaseUrl/api/private/me" -Method Get -UseBasicParsing -MaximumRedirection 0 | Out-Null
    Write-Error "ALERTA: Ruta privada devolvio 200 sin sesion!"
} catch {
    $Code = $_.Exception.Response.StatusCode.value__
    Write-Host "  [OK] Ruta privada protegida -> HTTP $Code" -ForegroundColor Green
}
```
