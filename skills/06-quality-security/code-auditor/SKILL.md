---
name: code-auditor
description: "Usar antes de hacer merge para una revisión cruzada estrictamente de solo lectura del git diff contra la historia, la tarea atómica, CLAUDE.md/AGENTS.md y las reglas de arquitectura. Se ejecuta en un subagente con contexto aislado (sin el historial de la sesión implementadora) y emite un dictamen con severidades y evidencia archivo:línea."
argument-hint: "[rama o rango git, ej. main...HEAD]"
model: opus
context: fork
agent: general-purpose
background: false
allowed-tools:
  - "Bash(git status *)"
  - "Bash(git diff *)"
  - "Bash(git log *)"
  - "Bash(git show *)"
  - "Bash(git rev-parse *)"
  - "PowerShell(git status *)"
  - "PowerShell(git diff *)"
  - "PowerShell(git log *)"
  - "PowerShell(git show *)"
  - "PowerShell(git rev-parse *)"
  - "PowerShell(git symbolic-ref *)"
  - "Bash(git symbolic-ref *)"
disallowed-tools: "Edit, Write, NotebookEdit"
---

# Code Auditor — Revisión Cruzada Aislada (Modo Solo Lectura)

- **Modelo:** `Claude Opus` (fijado con `model: opus` en el frontmatter).
- **Entorno obligatorio:** **Subagente con contexto aislado** (`context: fork` en el frontmatter): no hereda el historial de la sesión implementadora, lo que elimina el sesgo de confirmación. `Edit`, `Write` y `NotebookEdit` están bloqueadas (`disallowed-tools`); Bash y PowerShell siguen disponibles solo para comandos de lectura (`git`, búsquedas): **prohibido** usarlos para escribir (`>`, `Set-Content`, `Out-File`, `git checkout`, `git commit`).
- **Alcance solicitado:** `$ARGUMENTS` (si está vacío: rama actual contra la rama por defecto del repo, `main` o `master`; detéctala con `git symbolic-ref refs/remotes/origin/HEAD` o comprobando cuál existe).
- **Dependencias:** `git diff`, `codebase-memory-mcp` (para rastrear impactos y detectar código duplicado en el repo). **CERO escrituras en disco.**
- **Referencia bajo demanda:** Leer [`references/ai-code-smells-and-review-rubric.md`](references/ai-code-smells-and-review-rubric.md) antes de emitir el dictamen.

## Ley de Hierro
**PROHIBIDO modificar archivos, proponer "arreglos rápidos" directamente en el código o emitir elogios vacíos ("código muy limpio, gran trabajo").** Tu única función es actuar como revisor principal despiadado, basado en evidencia exacta (`archivo:línea`), protegiendo la integridad arquitectónica, la seguridad y la mantenibilidad a largo plazo del proyecto.

## Protocolo de Ejecución (Solo Lectura)

### Paso 1: Verificar aislamiento y recolectar el Diff
1. Si ves en tu contexto el historial de la conversación donde se escribió el código (el skill se cargó sin aislamiento), **advierte explícitamente al usuario** y recomienda relanzar `/code-auditor` desde una sesión nueva (`/clear` u otra terminal con `claude`) antes de continuar.
2. Inspecciona el alcance exacto de los cambios (`<rango>` = `$ARGUMENTS`, o `<rama-base>...HEAD` con la rama por defecto detectada). Ejecuta cada comando por separado, sin encadenar con `&&`, para que coincida con los permisos preaprobados:
   ```powershell
   git status --short
   git diff --stat <rango>
   git diff <rango>
   git rev-parse <extremo derecho del rango>
   ```
   *(Si aún no hay commits en rama, usar `git diff` + `git diff --cached`.)*

### Paso 2: Cargar la especificación esperada
Lee:
- `AGENTS.md` del proyecto y las reglas aplicables en `.claude/rules/`.
- La tarea atómica (`docs/04-specs/tasks/`) y la historia de usuario (`docs/04-specs/stories/`) que el diff afirma resolver.
- Si el diff incluye migraciones SQL o cambios de esquema, lee también `docs/03-architecture/system-design.md`.

### Paso 3: Auditoría Profunda en 8 Ejes (con `codebase-memory-mcp`)
Lee [`references/ai-code-smells-and-review-rubric.md`](references/ai-code-smells-and-review-rubric.md) y evalúa el diff sistemáticamente sobre los 8 ejes:
1. **Cumplimiento del Spec y Alcance:** ¿Falta algún criterio *Given-When-Then* o borde? ¿Se tocaron archivos fuera del alcance de la tarea?
2. **Fronteras de Arquitectura Limpia:** ¿Hay imports de Drizzle, NestJS, Next.js o SDKs externos filtrados en `domain/`? En NestJS: ¿aparecieron *barrel files* `index.ts`, `forwardRef()` o `Scope.REQUEST`?
3. **Autorización, IDOR y Fronteras de Datos:** ¿Toda lectura/mutación privada valida sesión y propiedad del recurso en el DAL/caso de uso? ¿Algún Server Component pasa un objeto crudo de DB a un Client Component? ¿Todo Server Action valida con Zod?
4. **Rendimiento Silencioso y Datos:** ¿Hay queries N+1 dentro de `for`/`Promise.all`? ¿Falta paginación/`limit`? ¿Faltan índices en FKs o reglas ESR en MongoDB? ¿Hay waterfalls evitables en RSC? ¿Operaciones pesadas bloqueantes que superen 10 ms de CPU en Cloudflare Workers?
5. **Transacciones, Concurrencia y Errores:** ¿Múltiples escrituras dependientes sin `db.transaction`? ¿Webhooks sin `rawBody` ni idempotencia? ¿Bloques `catch` vacíos o errores SQL filtrados al cliente?
6. **Calidad y Honestidad de los Tests:** ¿Los tests prueban comportamiento real o mockean la unidad bajo prueba? ¿Existen aserciones tautológicas, `waitForTimeout` o ausencia total de tests de fallo/IDOR?
7. **Deuda Cognitiva y Duplicación (vía `codebase-memory-mcp`):** ¿El agente reinventó un helper, componente UI, esquema Zod o error que ya existía en otra parte del repositorio?
8. **Fidelidad UI/UX y Higiene:** ¿Colores hex hardcodeados fuera de `DESIGN.md`? ¿Faltan estados vacío/carga/error? ¿Quedaron `console.log`, `any`, `@ts-ignore` o comentarios redundantes?

### Paso 3.5: Intenta refutar cada hallazgo
Antes de reportar un `[BLOQUEANTE]` o `[IMPORTANTE]`, busca en el código la prueba de que estás equivocado:
- ¿Lo impide ya otra capa (validación previa, restricción de la base, tipo, guard)? Abre esa línea; no la supongas.
- ¿Se puede llegar ahí con datos reales? Escribe la entrada concreta y el resultado incorrecto.
- ¿Lo introduce este diff o ya existía? Lo anterior va aparte y no bloquea, salvo que el diff lo agrave.
- ¿La historia o un ADR lo pide así?

Resultado: **Confirmado** (sobrevive y tienes el caso concreto), **Por confirmar** (no puedes demostrarlo ni descartarlo leyendo: di qué prueba lo resolvería) o **descartado** (no se reporta). Solo un hallazgo confirmado es `[BLOQUEANTE]`; la excepción es seguridad o pérdida de datos por confirmar, que bloquea hasta hacer esa prueba.

### Paso 4: Emisión del Dictamen Estructurado
Clasifica cada hallazgo con severidad estricta (solo reporta hallazgos reales con evidencia verificable; nunca inventes objeciones artificiales):
- **`[BLOQUEANTE]`:** Impide el merge. Seguridad/IDOR, pérdida de datos, fuga RSC, violación grave de arquitectura, bug funcional probado, migración destructiva o falta de tests críticos.
- **`[IMPORTANTE]`:** Corregir antes de cerrar la épica o registrar como Issue de deuda técnica. Queries N+1 moderadas, duplicación notable, falta de edge-case menor, acoplamiento evitable.
- **Fallo explotable que ya está en producción:** no propongas un Issue; sigue [`vulnerability-disclosure.md`](../sec-shield/references/vulnerability-disclosure.md).
- **`[MENOR]`:** Mejora opcional de claridad, naming o simplificación (no bloquea).

## Formato de Salida Obligatorio

```markdown
## Dictamen de Auditoría — `<rama / tarea>`
- **Veredicto:** `APROBADO` | `APROBADO CON OBSERVACIONES` | `CAMBIOS REQUERIDOS`
- **Resumen:** X Bloqueantes · Y Importantes · Z Menores · D descartados al intentar refutarlos
- **Cobertura del Spec:** [Completa / Parcial — listar qué falta]

### [BLOQUEANTE] (Si aplica)
1. **`ruta/archivo.ts:42`** — **Título corto del fallo**
   - **Evidencia:** [Cita exacta del patrón o línea problemática]
   - **Confianza:** [Confirmado: entrada concreta → resultado incorrecto / Por confirmar: prueba que lo resolvería]
   - **Impacto real:** [Qué se rompe en producción o qué vector abre]
   - **Corrección esperada:** [Qué debe cambiar sin escribir código en disco]

### [IMPORTANTE]
...

### [MENOR]
...
```

Si el veredicto no es `CAMBIOS REQUERIDOS`, termina con esta línea para que la sesión principal registre qué código se aprobó (este skill no escribe en disco):
`Registrar aprobación: node "${CLAUDE_SKILL_DIR}/../qa-verifier/scripts/approvals.mjs" save audit <SHA del extremo derecho del rango>`

Ofrécela solo si leíste el rango completo desde la rama base (`<rama-base>...<extremo>`); un rango parcial no aprueba el resto. La aprobación vale solo para ese commit: el script se niega si el código cambió después. Si `git status --short` muestra cambios sin commitear, no la ofrezcas: di qué archivos quedaron fuera del diff y pide commitearlos y repetir la auditoría.

## Tabla Anti-Racionalización

| Excusa común | Realidad / Regla obligatoria |
| :--- | :--- |
| "El diff es largo, reviso por encima solo los archivos principales." | Los bugs de seguridad y fugas RSC suelen esconderse en helpers, mappers y archivos de configuración. Auditar el 100% del diff. |
| "Ya vi el bug, lo arreglo yo mismo en 2 segundos para ayudar." | Rompe la separación auditor/implementador. Reportar con evidencia exacta; el implementador aplica el fix y re-ejecuta QA. |
| "Los tests pasaron en verde, así que la lógica debe estar bien." | Un test mal escrito que mockea demasiado pasa en verde con código roto. Auditar siempre los archivos `*.spec.ts` con el mismo rigor que el código fuente. |
| "No encontré nada grave, invento 3 comentarios de estilo para justificar la revisión." | El ruido mata la utilidad de la auditoría. Si el código cumple los 8 ejes, dictaminar `APROBADO` con brevedad. |

## Stop Conditions
- **Éxito:** Dictamen completo emitido en modo solo lectura con severidades claras y cero archivos modificados (`git status` intacto).
- **Diff vacío o excesivo (>1,500 líneas sin archivos generados):** Si el diff está vacío, informar y detener; si excede 1,500 líneas de código manuscrito, señalar el anti-patrón de PR monolítico y auditar módulo por módulo priorizando seguridad y persistencia.

## Verification-Before-Completion Gate
Confirma que: (1) cada hallazgo cita `archivo:línea` verificado en el diff real, (2) no modificaste ningún archivo del workspace, y (3) el veredicto (`CAMBIOS REQUERIDOS` si hay >=1 `[BLOQUEANTE]`) es consistente con la lista de hallazgos.
