---
name: prod-triage
description: "Usar cuando hay un incidente, pico de errores, caída de funnel o revisión periódica de salud en producción: consulta PostHog MCP estrictamente en modo solo lectura, verifica salud de ingesta y source maps, localiza el símbolo responsable con codebase-memory-mcp, crea el GitHub Issue priorizado y prepara un test de regresión listo para /systematic-debug."
model: opus
disallowed-tools: "Edit, Write, NotebookEdit"
---

# Prod Triage — Observabilidad PostHog (Solo Lectura) a Issue + Test

- **Modelo:** `Claude Opus` (fijado con `model: opus` en el frontmatter).
- **Modo operativo:** **ESTRICTAMENTE SOLO LECTURA en producción.** Consulta PostHog MCP (con una personal API key solo con scopes `:read`) y el código local. **Prohibido** editar código de producción, modificar *feature flags*, alterar reglas de agrupación o borrar eventos durante el triaje.
- **Dependencias:** `PostHog MCP` (solo lectura, en `.mcp.json`), `codebase-memory-mcp`, `git`, `gh` CLI (opcional para abrir Issues tras confirmación).
- **Referencia bajo demanda:** Leer [`references/posthog-triage-protocol.md`](references/posthog-triage-protocol.md) para clasificar severidad (`P0`–`P3`), auditar *ingestion warnings* y formatear el Issue de incidente.

## Ley de Hierro
**Nunca diagnostiques un error de producción a ciegas ni mezcles triaje con parcheo impulsivo.** Primero se mide el impacto real en usuarios y la salud de ingesta, luego se mapea al símbolo exacto en el repositorio con evidencia, y se cierra convirtiendo el incidente en un Issue priorizado + esqueleto de test reproducible para `/systematic-debug`.

## Contener antes de diagnosticar
En cuanto haya indicios de un `P0`, o de un `P1` que sigue creciendo, **interrumpe el protocolo** y propone cómo parar el daño. No hace falta conocer la causa para contener:

1. **Confirma en pocos minutos** que es real (usuarios afectados, inicio, ¿coincide con un deploy?) y guarda la evidencia que la contención pueda borrar: SHA desplegado, error exacto y hora.
2. **Propón la medida más reversible** que corte el daño, indicando qué detiene, qué deja sin funcionar y cómo se deshace:
   - volver al despliegue anterior (el usuario invoca `/ship-release rollback`), tras comprobar que la versión anterior es compatible con las migraciones ya aplicadas;
   - apagar la función con su *feature flag* o cerrar la ruta afectada;
   - rotar la credencial expuesta o cerrar las sesiones comprometidas.
3. **La ejecuta o confirma el usuario.** Este skill sigue siendo de solo lectura.
4. **Comprueba con datos** que el daño paró. Contenido no es resuelto: continúa con los 4 pasos.

Si no hay forma segura de contener (por ejemplo, el rollback corrompería datos), dilo y explica por qué.

## Protocolo de Ejecución (4 Pasos)

### Paso 1: Barrido de Errores y Salud de Ingesta (PostHog MCP Read-Only)
1. Confirma antes de consultar que el servidor MCP configurado es `posthog-readonly` (si detectas permisos de escritura activos, advierte al usuario inmediatamente).
2. Consulta en PostHog (ventana por defecto: últimas 24h o desde el último release):
   - **Top excepciones (`$exception`)** ordenadas por **usuarios únicos afectados** (no solo volumen total, para evitar que un bot distorsione la prioridad).
   - **Salud de ingesta (*Ingestion Warnings*):** Eventos descartados, fallos de `identify` / `merge` de usuarios anónimos, o propiedades mal tipadas.
   - **Métricas de guarda del `PRD.md`:** Si el usuario reporta caída de conversión o retención, revisa el funnel clave (`objeto_verbo`) segmentado por navegador/dispositivo y versión de release.

### Paso 2: Extracción de Stack Trace y Auditoría de Source Maps
Para el incidente prioritario seleccionado:
1. Extrae mensaje de error exacto, *stack trace* completo, URL/ruta afectada, código HTTP, navegador/OS, versión de release y frecuencia en el tiempo (¿empezó justo tras un deploy?).
2. **Chequeo de Source Maps:** Si el *stack trace* llega minificado (`chunk-a8f3.js:1:49212`), marca explícitamente un hallazgo **`[P1 Infra]`** indicando que faltan *source maps* en el pipeline `/ship-release`, e intenta correlacionar por ruta/endpoint y release SHA.

### Paso 3: Correlación con el Código Local (`codebase-memory-mcp`)
1. Usa `codebase-memory-mcp` para ubicar el archivo, función/caso de uso y cadena de llamadas responsables del error sin leer el repositorio completo.
2. Verifica cambios recientes en ese archivo en PowerShell:
   ```powershell
   git log -n 5 --oneline -- <ruta-del-archivo>
   ```
3. Evalúa si existe fuga de PII en las propiedades capturadas por PostHog (emails en crudo no deseados, tokens, payloads sensibles) y repórtalo si aparece.

### Paso 4: Priorización, GitHub Issue y Handoff a `/systematic-debug`
1. Asigna severidad según [`references/posthog-triage-protocol.md`](references/posthog-triage-protocol.md) (`P0` Auth/Pagos/Caída total, `P1` Flujo núcleo roto, `P2` Degradación parcial, `P3` Ruido/edge cosmético).
2. Presenta el **Reporte de Triaje** con:
   - Impacto exacto (usuarios afectados, ocurrencias, primera y última aparición, enlace directo a PostHog).
   - Archivo y símbolo sospechoso (`archivo:línea`) + último commit que lo tocó.
   - **Confianza en la causa:** `Probable` (la evidencia encaja y descartaste al menos una alternativa: di cuál) o `Hipótesis` (encaja, sin descartar otras), y qué dato la confirmaría. Aquí nunca es `Demostrada`: eso exige reproducirla en `/systematic-debug`. Que un commit sea reciente no prueba que sea el culpable.
   - **Contención:** medida aplicada y comprobada, propuesta, o no necesaria.
   - **Borrador del test de regresión** (archivo `*.spec.ts` sugerido + caso *Given-When-Then* exacto que reproducirá el fallo).
3. **Fallo de seguridad aún explotable:** si el repositorio es público (`gh repo view --json visibility`; en la duda, trátalo como público), no lo escribas en Issues, PR, commits ni `docs/`. Propón un aviso privado (*New draft security advisory* en la pestaña de seguridad de GitHub) y publica los detalles solo con producción ya corregida.
4. En los demás casos, pregunta al usuario si desea crear el Issue en GitHub. Solo tras confirmación, ejecuta `gh issue create` con etiquetas de prioridad y entrega el enlace para arrancar `/systematic-debug` en una sesión limpia.

## Tabla Anti-Racionalización

| Excusa común | Realidad / Regla obligatoria |
| :--- | :--- |
| "El error se ve obvio en el stack trace, lo arreglo directo acá mismo." | Mezclar triaje con implementación salta la priorización, pierde la trazabilidad del incidente y omite revisar si hay otros errores P0 más graves o fallos de ingesta. |
| "Primero encuentro la causa y luego decido si revertir." | Cada minuto de diagnóstico lo pagan los usuarios. Contén, guarda la evidencia y diagnostica después. |
| "Hay 400 errores de una sola IP; es P0 urgente." | Prioriza siempre por **usuarios únicos afectados** y criticidad del flujo (Auth/Pagos/Core), no por ruido bruto de un bot o crawler. |
| "Los source maps no están subidos, así que adivino qué función falló." | No adivines sobre chunks minificados sin evidencia. Reporta la falta de source maps como `[P1]` y acota por endpoint, release SHA y logs correlacionados. |

## Stop Conditions
- **Éxito:** Reporte de triaje completo con impacto medido, correlación de código real, Issue creado (si el usuario confirmó) y objetivo de test de regresión listo para `/systematic-debug`.
- **Fallo de conexión PostHog MCP:** Si la key expiró o el MCP está deshabilitado (listado en `disabledMcpjsonServers` de `.claude/settings.local.json`), informar paso exacto para activarlo en solo lectura sin reintentar en bucle.

## Verification-Before-Completion Gate
Verifica que: (1) no se ejecutó ninguna operación de escritura en PostHog ni modificaciones en código fuente, (2) cada cifra de impacto proviene de una consulta real en esta sesión, y (3) el handoff hacia `/systematic-debug` incluye archivo, símbolo y condición exacta de reproducción.
