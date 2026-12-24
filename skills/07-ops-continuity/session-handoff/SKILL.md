---
name: session-handoff
description: "Usar al terminar una jornada, completar un hito, cambiar de tarea, acercarse al 70-80% de la ventana de contexto o arrancar una sesión limpia tras /clear: ejecuta scripts PowerShell deterministas para crear, validar (sin secretos ni TODOs) o comprobar vigencia de docs/HANDOFF.md y preservar decisiones técnicas sin perder cuota."
argument-hint: "[create|resume]"
model: sonnet
---

# Session Handoff — Continuidad entre Sesiones Limpias y Anti-Context-Rot

- **Modelo:** `Claude Sonnet` (fijado con `model: sonnet` en el frontmatter).
- **Modo solicitado:** `$ARGUMENTS` (si está vacío, infiere `create` o `resume` según el contexto y confírmalo).
- **Dependencias:** Ningún MCP obligatorio. Scripts locales PowerShell en `${CLAUDE_SKILL_DIR}/scripts/` (carpeta de este skill, funciona tanto en `.claude/skills/` del proyecto como en `~/.claude/skills/`). Ejecútalos siempre desde la raíz del proyecto.
- **Regla de Caja Negra:** Ejecuta los scripts con `-Help` primero si necesitas ver sus parámetros; **NO** leas el código fuente completo de los scripts salvo que uno falle con error inesperado.

## Ley de Hierro
**Nunca cierres una sesión larga dejando decisiones técnicas solo en el historial del chat, y nunca retomes un `HANDOFF.md` viejo sin ejecutar `check-staleness.ps1` primero.** Un handoff válido nunca contiene secretos ni placeholders `TODO`/`TBD` y permite retomar el trabajo productivo en menos de 10 segundos tras `/clear`.

## Cuándo Invocar Este Skill
- **Modo `create`:** Al cerrar jornada, al completar una historia/tarea, al cambiar de contexto o proactivamente cuando el contexto del chat ronde el **70–80%** (antes de que ocurra degradación silenciosa).
- **Modo `resume`:** Al inicio de una conversación nueva tras `/clear` cuando el usuario dice "retomemos" o invoca `/session-handoff resume`.

---

## Protocolo — Modo `create` (Guardar Estado Antes de `/clear`)

### Paso 1: Generar esqueleto automático con metadata Git real
Ejecuta el script determinista en PowerShell (desde la raíz del proyecto):
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "${CLAUDE_SKILL_DIR}/scripts/create-handoff.ps1"
```
*(Si ya existía un `docs/HANDOFF.md` previo, el script lo archiva automáticamente en `docs/handoffs/HANDOFF-YYYYMMDD-HHMMSS.md` y enlaza la cadena `Continues-From` sin perder historial).*

### Paso 2: Completar las secciones semánticas de alto valor
Edita `docs/HANDOFF.md` reemplazando todos los marcadores `[COMPLETAR]` con información densa, concreta y libre de relleno:
1. **Objetivo actual:** Historia (`US-XX`) y tarea atómica (`T-XX`) en curso.
2. **Completado y verificado:** Lista exacta con comandos ejecutados y confirmados en verde.
3. **Decisiones tomadas y su "por qué":** Crucial para que el próximo agente no deshaga decisiones válidas ni reabra debates cerrados.
4. **Enfoques probados que FALLARON (Dead Ends):** Evita quemar tokens repitiendo hipótesis ya descartadas.
5. **Estado de bloqueos / riesgos abiertos:** Qué quedó a medias, migraciones pendientes, env vars faltantes o fallos conocidos. En un repositorio público, un fallo de seguridad aún explotable no se describe aquí: escribe solo "ver aviso privado".
6. **Siguientes 1 a 3 pasos exactos:** Cada paso con ruta de archivo exacta, skill recomendado (`/api-builder`, `/ui-builder`, etc.) y modelo sugerido (`[Opus]` o `[Sonnet]`).

### Paso 3: Validación determinista (Cero TODOs y Cero Secretos)
Ejecuta obligatoriamente el validador en PowerShell:
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "${CLAUDE_SKILL_DIR}/scripts/validate-handoff.ps1"
```
- Si retorna `exit code` distinto de `0`, corrige inmediatamente cualquier marcador sin completar, sección faltante o patrón de secreto detectado y vuelve a ejecutar hasta obtener `exit code 0`.

### Paso 4: Cierre limpio
Confirma al usuario que `docs/HANDOFF.md` está validado y sugiérele ejecutar **`/clear`** en Claude Code para liberar contexto y arrancar el siguiente bloque fresco.

---

## Protocolo — Modo `resume` (Retomar en Sesión Limpia)

### Paso 1: Comprobar vigencia (*Staleness Check*)
Ejecuta el script de vigencia antes de confiar en `docs/HANDOFF.md`:
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "${CLAUDE_SKILL_DIR}/scripts/check-staleness.ps1"
```
El script verifica:
- Si `docs/HANDOFF.md` existe y cuántas horas/días pasaron.
- Si la rama actual de Git coincide con la registrada en el handoff.
- Si hubo commits nuevos o cambios sin commitear desde el commit base del handoff.
- Si los archivos citados en el handoff siguen existiendo en disco.

### Paso 2: Resumen operativo y arranque
1. Lee `docs/HANDOFF.md`.
2. Si `check-staleness.ps1` reportó cambios externos (nueva rama, commits nuevos o archivos movidos), **informa la divergencia** antes de tocar código.
3. Entrega un resumen ultra-conciso de **máximo 5 líneas** (dónde estamos, qué no repetir y cuál es el Paso #1 exacto con su skill y modelo recomendado) y pide confirmación para ejecutarlo.

## Tabla Anti-Racionalización

| Excusa común | Realidad / Regla obligatoria |
| :--- | :--- |
| "Solo me falta un detalle, sigo en este hilo con el 85% de contexto lleno." | Por encima del 75–80% aumenta drásticamente la amnesia de reglas y la repetición de errores. Guardar handoff y correr `/clear` siempre es más rápido y barato. |
| "Escribo un resumen rápido en el chat sin crear `docs/HANDOFF.md`." | Al correr `/clear`, el resumen del chat desaparece. El estado vive siempre en el repositorio. |
| "Me salto `validate-handoff.ps1`, yo revisé a ojo que no dejé tokens." | Un token de Neon, Resend o PostHog pegado por accidente en un handoff termina commiteado en Git. El validador automático tarda 1 segundo y bloquea fugas. |
| "Retomo el handoff de hace 4 días sin correr `check-staleness.ps1`." | Si hubo commits intermedios o cambio de rama, actuar sobre un handoff desactualizado sobreescribe trabajo bueno. |

## Stop Conditions
- **Éxito (`create`):** `docs/HANDOFF.md` actualizado y `validate-handoff.ps1` con `exit code 0`.
- **Éxito (`resume`):** `check-staleness.ps1` ejecutado, estado resumido y siguiente acción exacta presentada al usuario.
- **Fallo de seguridad:** Si `validate-handoff.ps1` detecta un posible secreto, **no continuar** hasta redactarlo completamente y re-validar.

## Verification-Before-Completion Gate
En modo `create`, reporta la salida `exit code 0` de `validate-handoff.ps1`. En modo `resume`, reporta el estado devuelto por `check-staleness.ps1` (Vigente / Desfasado) junto al Paso #1 listo para ejecutar.
