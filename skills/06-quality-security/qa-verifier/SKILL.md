---
name: qa-verifier
description: "Usar antes de abrir un Pull Request o cerrar una historia/épica para comprobar, criterio por criterio y con evidencia ejecutada, que se cumple la historia, y pasar la compuerta completa de calidad: análisis estático, Vitest, build de producción, tests E2E Playwright anti-flakiness (aislando salidas con context-mode), paridad local con los pasos deterministas del CI (checks de publicación, secretos en el historial, SAST) y verificación exploratoria en un navegador real (Playwright MCP o Claude in Chrome). Corre en un subagente aislado de la sesión que implementó."
argument-hint: "[US-XX o ruta de la historia] [rama base]"
model: sonnet
context: fork
agent: general-purpose
background: false
---

# QA Verifier — Pirámide de Testing, Playwright Anti-Flakiness y Gate Pre-PR

- **Modelo:** `Claude Sonnet` (fijado con `model: sonnet`; ejecución mecánica de compuertas y redacción de specs E2E estándar). Si descubre un fallo no trivial de lógica o concurrencia, **no parchear a ciegas**: derivar a `/systematic-debug` con `Claude Opus`.
- **Entorno:** **subagente con contexto aislado** (`context: fork`): quien implementó no certifica su propio trabajo. `background: false` conserva las herramientas del navegador. No puedes preguntar al usuario: las dudas van en el reporte.
- **Alcance solicitado:** `$ARGUMENTS` (si está vacío, dedúcelo de la rama y sus commits, y decláralo en el reporte).
- **Escritura:** solo specs E2E que falten y archivos temporales fuera del repositorio. **Prohibido** tocar código de producción o debilitar un test: eso se reporta como defecto.
- **Dependencias:** `context-mode` (obligatorio para capturar salidas extensas de Vitest, `next build` y Playwright sin inundar la ventana de contexto), **navegador real** (`Playwright MCP` o Claude in Chrome `/chrome`), `pnpm`, `Biome`, `Vitest`, `Playwright CLI`.
- **Referencia bajo demanda:** Leer [`references/playwright-and-qa-matrix.md`](references/playwright-and-qa-matrix.md) antes de escribir o corregir tests E2E en Playwright o configurar `playwright.config.ts`.

## Ley de Hierro
**PROHIBIDO dar un PR o historia por "verificada" asumiendo que un chequeo implica otro.** Un linter verde no prueba que TypeScript compile; TypeScript verde no prueba que el build de producción pase; los tests unitarios verdes no prueban que el flujo funcione en el navegador real. Cada compuerta debe ejecutarse en el mismo turno y retornar `exit code 0` real. **Y todas las compuertas verdes no prueban que se cumplió la historia:** eso se demuestra criterio por criterio (Paso 8). No confíes en resúmenes, casillas marcadas ni nombres de tests: compruébalo.

## Protocolo de Ejecución (8 Pasos Secuenciales)

### Paso 1: Alcance de la verificación
1. Identifica la rama actual y los archivos afectados en PowerShell (sin rama base en el pedido, usa la rama por defecto del repositorio):
   ```powershell
   git status --short
   git diff --stat <rama-base>...HEAD
   ```
2. Lee la historia en `docs/04-specs/stories/` y haz la **lista de lo prometido**: una fila por criterio (`CA-n`), por cada uno de los 6 bordes (`B1`–`B6`) y por cada mensaje exacto. Si un criterio nombra varias acciones ("crear, editar o borrar"), cada una es una fila: ahí se esconden los olvidos. Si la historia no numera, numera en orden y decláralo.
3. **Manda la historia**, no el plan ni los tests: pueden haberla entendido mal. Si es ambigua, no elijas: anota las dos lecturas y qué hace hoy el código. Si no hay historia, verifica contra lo que dicen los commits y decláralo.

### Paso 2: Compuerta Estática (Lint, Formato y Tipos)
Ejecuta en PowerShell (canalizando a `context-mode` si se esperan muchos errores):
```powershell
pnpm lint
pnpm typecheck
```
- **Regla:** Cero warnings silenciados con `@ts-ignore`, `@ts-expect-error` sin justificación o `biome-ignore` arbitrarios. Si aparecen en el diff, reportarlos como fallo de calidad.

### Paso 3: Compuerta Unitaria e Integración (Vitest)
Ejecuta la suite afectada y luego la suite completa del workspace:
```powershell
pnpm test
```
- Verifica que exista cobertura real sobre:
  - Casos felices de negocio.
  - Fallos de validación Zod.
  - Escenarios anti-IDOR (`401`/`403`/`404`).
  - Integración contra PostgreSQL/Mongo real en Docker cuando la historia toque persistencia o migraciones.
- **¿Los tests detectan errores?** Obligatorio para las **reglas críticas** de la historia (dinero, permisos, fechas, estados o cantidades): rompe a propósito la línea que cumple cada regla y comprueba que algún test falla. Escribe la lista de roturas en una carpeta temporal y ejecuta desde el paquete con la configuración de Vitest (formato al inicio de [`scripts/mutants.mjs`](scripts/mutants.mjs); no modifica el repositorio):
  ```powershell
  node "${CLAUDE_SKILL_DIR}/scripts/mutants.mjs" "<carpeta-temporal>/mutants.json"
  ```
  **Una** rotura por regla crítica y por límite (`>=` por `>`, quitar una condición, omitir el filtro de propietario). No busques más allá: estilos, textos y roturas equivalentes o redundantes con otra regla no se prueban. Si una **sobrevive**, ese criterio no tiene test aunque exista uno con su nombre. Si es **inválida**, reescríbela: no demuestra nada.

### Paso 4: Compuerta de Build de Producción
Ejecuta el build real (descubre fallos de Server/Client boundaries, imports de servidor en cliente, rutas dinámicas y variables de entorno que `tsc` no siempre detecta):
```powershell
pnpm build
```
- Si el proyecto es Perfil Monorepo, verifica el build tanto de `apps/web` como de `apps/api`.

### Paso 5: Compuerta E2E en Playwright (Anti-Flakiness)
Si la historia incluye flujos críticos de usuario (registro/login, checkout, creación/edición principal, permisos visibles):
1. Lee [`references/playwright-and-qa-matrix.md`](references/playwright-and-qa-matrix.md) y verifica (o crea) el spec E2E cumpliendo sin excepciones:
   - Locators por accesibilidad: `getByRole` → `getByLabel` → `getByText` → `getByTestId` (cero selectores CSS/XPath frágiles).
   - **Cero `page.waitForTimeout(...)`**; solo aserciones *web-first* auto-reintentables.
   - Estado aislado por test creado vía API/seed (nunca encadenando tests dependientes).
   - Sesión reutilizada vía `storageState` desde `globalSetup`.
   - `page.route()` **únicamente** para APIs de terceros (pagos, emails, PostHog), jamás mockeando tu propio backend.
2. Ejecuta Playwright en PowerShell (usando `context-mode` para resumir reportes largos):
   ```powershell
   pnpm test:e2e
   ```

### Paso 6: Paridad con el CI (pasos deterministas del pipeline)
Los pasos 2–5 no cubren todo lo que el CI bloquea. Antes del push, corre en local **cada paso determinista** de los jobs que gatean el PR:
1. Lista los `run:` y `uses:` de `.github/workflows/*.yml` que se ejecutan en `pull_request` (lee el `if:` de cada job) y descarta solo los que no son reproducibles en local: los que usan secretos o cuestan dinero (evals contra un LLM de pago), los de deploy y los que suben artefactos.
2. Ejecuta el resto con el **mismo comando y la misma versión fijada** que el CI (usa la imagen Docker con su digest si el CI la usa). Ejemplos típicos:
   ```powershell
   node scripts/prepublish-check.ts              # datos personales / rutas privadas, si el repo lo tiene
   pnpm audit --prod --audit-level=high
   docker run --rm -v "${PWD}:/repo" <imagen-gitleaks-del-ci> detect --source /repo --redact --exit-code 1   # historial completo, después de commitear
   docker run --rm -v "${PWD}:/src" <imagen-semgrep-del-ci> semgrep scan <mismas --config del ci> --error /src
   ```
3. **Secretos en el historial:** gitleaks escanea commits, no el working tree. Córrelo **después de commitear y antes del push**: un valor de prueba con alta entropía ya pusheado no se arregla con otro commit, solo con un `.gitleaksignore` por *fingerprint* (o reescribiendo una rama no compartida). En tests, usa secretos sintéticos de baja entropía (`"t".repeat(40)`).
4. Los falsos positivos se corrigen en el dato (IPs de documentación RFC 5737 cortas como `192.0.2.x`, valores construidos) antes que con excepciones; una excepción lleva motivo y alcance mínimo (archivo + regla, nunca un directorio entero sin justificar).

### Paso 7: Verificación Exploratoria en Navegador Real
Abre la app en `http://localhost:3000` (o puerto del proyecto) en el navegador (Playwright MCP con `browser_resize` para cada viewport, o Claude in Chrome) y valida (si Chrome no permite cambiar el tamaño de la ventana, comprueba los viewports con Playwright y decláralo):
1. **Responsive real:** Viewport Mobile (`375×812`) y Desktop (`1440×900`) — cero overflow horizontal, cero textos cortados ilegibles, botones primarios >= `44×44px` en móvil.
2. **Consola y Red:** **0 errores en consola** (especialmente *React hydration mismatches*), **0 peticiones 4xx/5xx inesperadas** en Network.
3. **Teclado y estados:** Recorre el formulario/flujo principal usando solo `Tab`, `Enter` y `Escape`; comprueba estado vacío, estado de error de validación y deshabilitación contra doble clic al enviar. Al cerrar un modal, *sheet* o menú con `Escape`, el foco debe volver a un control visible (si el botón que lo abrió ya no existe, el navegador lo deja en `body`); si falla, agrega un E2E de regresión con `toBeFocused()`.

### Paso 8: Evidencia por criterio y dictamen
Completa cada fila de la lista del Paso 1 con la evidencia más fuerte disponible:
1. **Ejecutado:** corriste el caso con los datos de la historia (navegador, petición o script) y viste el resultado.
2. **Test que protege:** leíste el test y comprobaste que falla al romper el código (Paso 3).
3. **Leído:** solo seguiste el código. **No alcanza** para "Cumple": el resultado es "Sin comprobar".

Busca también lo que **falta**: una acción de la lista que no usa la regla nueva, el servidor cuando la pantalla no envía lo esperado, los datos que ya existían y al menos un caso que **no** debía cambiar. Un fallo que ya ocurre en la rama base se informa aparte y no se atribuye al cambio.

**Dictamen:**
- **BLOQUEADO:** una compuerta en rojo o que aplica y no se pudo ejecutar, algo prometido que falta o difiere, un criterio "Sin comprobar" que podías ejecutar tú (ejecútalo antes de dictaminar), o una **regla crítica** (Paso 3) sin un test que la proteja en código que este cambio escribió o modificó.
- **APTO CON PENDIENTES:** nada bloquea, pero algo solo puede comprobarlo una persona (con sus pasos) o falta un test de algo no crítico (va en "Tests recomendados").
- **APTO:** cada fila tiene evidencia "Ejecutado" o "Test que protege" y no queda nada pendiente.

**Otra pasada tras un bloqueo:** repite todas las compuertas, lo rechazado y los criterios cuyo código cambió. No amplíes la lista de roturas sobre código que no cambió: una pasada nueva cierra hallazgos, no abre una búsqueda distinta. Clasifica de nuevo lo rechazado con las reglas de arriba: haber bloqueado antes no convierte en crítico algo que no lo es. Un defecto de comportamiento bloquea siempre, aparezca cuando aparezca.

Si no es BLOQUEADO, registra como último paso qué código aprobaste (cualquier cambio posterior invalida la aprobación):
```powershell
node "${CLAUDE_SKILL_DIR}/scripts/approvals.mjs" save qa
```

## Formato del Reporte QA Obligatorio

```markdown
## Reporte QA — Rama `<nombre-rama>`
- **Historia / Tareas verificadas:** `US-XX` / `T-01..T-05`
- **Veredicto:** APTO | APTO CON PENDIENTES | BLOQUEADO
- **En breve:** qué funciona, qué no y qué hay que hacer, en 3 líneas sin jerga.

| Compuerta | Comando | Resultado | Evidencia / Notas |
| :--- | :--- | :--- | :--- |
| Lint & Formato | `pnpm lint` | PASS / FAIL (exit X) | |
| Tipos | `pnpm typecheck` | PASS / FAIL (exit X) | |
| Unit & Integración | `pnpm test` | PASS / FAIL (N passed) | |
| Build Producción | `pnpm build` | PASS / FAIL (exit X) | |
| E2E Playwright | `pnpm test:e2e` | PASS / FAIL / N/A | |
| Paridad CI | pasos deterministas de `.github/workflows/` | PASS / FAIL | Lista de pasos corridos y omitidos (con motivo) |
| Navegador real | 375px + 1440px | PASS / FAIL | Consola: 0 err · Red: 0 err |

### Cumplimiento de la historia
| ID | Qué promete | Evidencia | Resultado |
| :--- | :--- | :--- | :--- |
| CA-1 | | Ejecutado / Test que protege / Leído: comando o `archivo:línea` y qué devolvió | Cumple / No cumple / Sin comprobar |

### Roturas probadas
| Regla | Rotura | ¿Detectada? |
| :--- | :--- | :--- |

### Tests recomendados (no bloquean)
- [O "Ninguno"]

### Para probar a mano
1. [Entorno, paso exacto y resultado esperado, o "Nada"]

### Dudas y fallos anteriores al cambio
- [O "Ninguno"]

### Fallos Reproducibles (si los hay)
1. **[Archivo / Ruta]:** Pasos exactos, error real y siguiente acción (`/systematic-debug`).
```

## Tabla Anti-Racionalización

| Excusa común | Realidad / Regla obligatoria |
| :--- | :--- |
| "Solo cambié un texto en un componente, no hace falta correr `pnpm build`." | Cambios triviales rompen imports de Server/Client Components o linting con frecuencia. Correr la compuerta completa. |
| "El test de Playwright falla a veces por timing, le pongo `waitForTimeout(1500)`." | `waitForTimeout` introduce flakiness estructural y oculta race conditions reales de UI. Usa aserciones *web-first* o espera respuesta de red/DOM real. |
| "Mockeo mi propio endpoint `/api/orders` en E2E para que corra más rápido." | Si mockeas tu backend en E2E, solo estás haciendo un test unitario lento. El E2E existe para probar el contrato real frontend ↔ backend ↔ DB. |
| "Hay un test que se llama igual que el criterio, lo doy por cubierto." | El nombre no prueba nada. Rompe la regla con `mutants.mjs`: si el test sigue verde, el criterio está sin cubrir. |
| "Leí el código y se ve correcto." | Leer no es verificar. Ejecuta el caso o márcalo "Sin comprobar". |
| "Un test falló pero seguro es basura del entorno; pongo APTO con nota." | Prohibido aprobar con fallos rojos. Investiga y demuestra causa o marca `BLOQUEADO`. |
| "Lint, tests, build y E2E pasan en local; el resto lo ve el CI." | El CI también bloquea por checks de publicación, secretos en el historial y SAST. Un fallo ahí cuesta un ciclo de CI y, si es un secreto ya pusheado, no se borra con otro commit. Corre la paridad (Paso 6) antes del push. |

## Stop Conditions
- **Éxito:** Todas las compuertas aplicables en `exit code 0` (paridad con el CI incluida), 0 errores en el navegador real, reporte QA completo y aprobación registrada. Recomendar ejecutar `/code-auditor` (corre en un subagente con contexto aislado).
- **Fallo de test o build:** No encadenar más de 2 ajustes triviales de spec; si el fallo apunta a código de producción, detener y derivar a `/systematic-debug`.

## Verification-Before-Completion Gate
Verifica que (1) cada compuerta refleje comandos realmente ejecutados en este turno con su conteo real de tests y código de salida exacto, (2) cada promesa de la historia tenga su fila, sin ninguna marcada "Cumple" solo por lectura, y (3) `git status --short` no muestre cambios tuyos fuera de specs E2E.
