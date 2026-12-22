# Referencia QA: Reglas Playwright 2026 y Matriz de Cobertura

## 1. Configuración Base Recomendada (`playwright.config.ts`)
- `fullyParallel: true` (garantiza que los tests son verdaderamente independientes).
- `forbidOnly: !!process.env.CI` (impide mergear `.only` olvidados).
- `retries: process.env.CI ? 2 : 0` (en local `0` para detectar flakiness de inmediato; en CI `2` para absorber micro-variaciones de red).
- `trace: 'on-first-retry'` y `screenshot: 'only-on-failure'`.
- `webServer`: arranca el build o dev server determinista apuntando a la base de pruebas local (nunca producción).
- **Servidor viejo reutilizado:** con `reuseExistingServer: !process.env.CI`, si ya hay algo escuchando en el puerto (p. ej. un `next start` huérfano que dejó un `pnpm start` en segundo plano al detenerlo: el wrapper muere y el proceso hijo no), Playwright **no compila** y prueba el build anterior sin avisar. Antes de correr E2E tras un cambio de código, comprueba que el puerto está libre (Windows: `Get-NetTCPConnection -LocalPort <puerto> -State Listen`) y detén solo el proceso que lanzaste tú. Señal de alarma: una corrida que incluye `next build` y termina en segundos.
- **Ver el rojo antes del fix también en E2E:** si el test de regresión pasa contra un build que no debería tenerlo, el servidor no es el que crees.

## 2. Jerarquía Obligatoria de Locators (De Mejor a Último Recurso)
1. `page.getByRole('button', { name: 'Crear proyecto' })` — valida accesibilidad y semántica ARIA simultáneamente.
2. `page.getByLabel('Correo electrónico')` — garantiza `<label htmlFor>` correcto.
3. `page.getByPlaceholder(...)` / `page.getByText(...)` — solo para contenido estable no ambiguo.
4. `page.getByTestId('billing-plan-card')` — únicamente cuando no exista rol/texto accesible único (ej. contenedores dinámicos repetidos).
5. **PROHIBIDOS:** `page.locator('.btn-primary')`, `page.locator('div > ul > li:nth-child(2)')`, XPath posicionales.

## 3. Patrones Correctos vs. Anti-Patrones Comunes de Agentes IA

| Anti-patrón (Rechazar) | Patrón Correcto (Exigir) |
| :--- | :--- |
| `await page.waitForTimeout(2000)` | `await expect(page.getByRole('status')).toHaveText('Guardado')` |
| `expect(await loc.isVisible()).toBe(true)` (no reintenta) | `await expect(loc).toBeVisible()` (web-first auto-retry) |
| Login vía formulario UI al inicio de cada `test()` | `globalSetup` guarda `.auth/user.json` y se carga con `storageState` |
| Test 2 edita el registro creado por Test 1 | Cada test crea su fixture único (por API/seed con sufijo aleatorio) |
| `page.route('**/api/invoices', ...)` (backend propio) | `page.route('https://api.stripe.com/**', ...)` (solo terceros) |

## 4. Qué Probar en Cada Capa (Pirámide Pragmática)
- **Unitarios (Vitest, milisegundos):** Reglas de dominio puras, cálculos monetarios en centavos, esquemas Zod, mappers DTO, parsers.
- **Integración (Vitest + Postgres/Mongo en Docker):** Casos de uso reales + repositorios Drizzle/Mongo, transacciones, constraints SQL (`UNIQUE`, `FK`), permisos anti-IDOR, verificación de firma de webhooks.
- **E2E (Playwright, pocos pero de alto valor):** Los 3–6 *critical user journeys* que si se rompen matan el negocio (registro/login, acción núcleo del MVP, pago/suscripción, borrado/permisos).
