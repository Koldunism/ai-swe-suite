# Referencia de Seguridad Web Fullstack (Baseline 2026)

## 1. Runtime y Framework (Bloqueantes)
- **Node.js:** Exigir `>= 22.x` LTS (Node 20 alcanzó EOL en abril 2026). Verificar en `engines`, `Dockerfile` y CI.
- **Next.js:** Confirmar versión parcheada contra:
  - RCE en React Server Components (`CVE-2025-55182` / React2Shell).
  - Bypass de autorización en Middleware (`CVE-2025-29927` y variantes).
  - Denegación de servicio en Server Actions y procesamiento de imágenes (`sharp`/AVIF).
- **SSRF en `next/image`:** `images.remotePatterns` debe enumerar exclusivamente dominios propios o CDNs explícitos (nunca `hostname: "**"`).

## 2. Autenticación (Better Auth sobre Neon) y Sesiones
- `BETTER_AUTH_SECRET`: mínimo 32 bytes de entropía criptográfica, inyectado por secreto de entorno.
- `trustedOrigins`: lista cerrada (desarrollo + dominio productivo exacto).
- Cookies de sesión: `httpOnly: true`, `secure: true` en producción, `sameSite: "lax"` (o `"none"` + `secure` solo si hay justificación estricta y protección CSRF).
- Rate limiting en: `/api/auth/sign-in`, `/api/auth/sign-up`, `/api/auth/forget-password`, `/api/auth/verify-email` (protege también tu cuota gratuita de 100 emails/día en Resend).
- Prevención de enumeración de cuentas: mensajes homogéneos en login fallido y recuperación de contraseña.

## 3. Headers HTTP Obligatorios (Producción)
- `Strict-Transport-Security: max-age=31536000; includeSubDomains`
- `X-Content-Type-Options: nosniff`
- `Referrer-Policy: strict-origin-when-cross-origin`
- `Permissions-Policy: camera=(), microphone=(), geolocation=()`
- `Content-Security-Policy`: restringir `default-src 'self'`, `object-src 'none'`, `base-uri 'self'`, `frame-ancestors 'none'` (y permitir explícitamente el host de PostHog EU/US si se usa en cliente).

## 4. Base de Datos, Webhooks y Assets
- **Neon:** Cadenas de conexión siempre con `sslmode=require&channel_binding=require`.
- **SQL / NoSQL Injection:** Cero interpolación de strings en `sql.raw(...)` o consultas Mongo (`$where`, operadores `$` sin sanitizar desde `req.body` — Zod rechaza claves inesperadas).
- **Webhooks (Stripe, Resend, etc.):** Verificar firma HMAC con comparación en tiempo constante (`crypto.timingSafeEqual`) sobre el `rawBody` intacto antes de parsear JSON; validar timestamp para evitar *replay attacks*.
- **SVGs subidos o vectorizados:** Sin `<script>`, `javascript:`, manejadores `onload`/`onerror` ni `<foreignObject>`.

## 5. Seguridad del Entorno Agéntico (`AgentShield`)
- `.mcp.json` con principio de mínimo privilegio: PostHog estrictamente `read-only`, Neon solo rama dev/staging.
- Cero secretos en texto plano en `CLAUDE.md`, `AGENTS.md`, `SKILL.md`, `HANDOFF.md`, `.mcp.json` o `.claude/settings*.json` (usar siempre `${VAR}`).
- `.gitignore` incluye obligatoriamente: `.env`, `.env.*` (excepto `.env.example`), `*.pem`, `*.key`, `.auth/`.
