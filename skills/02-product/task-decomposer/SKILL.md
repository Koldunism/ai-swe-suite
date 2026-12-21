---
name: task-decomposer
description: "Usar cuando una historia refinada (docs/04-specs/stories/*.md) y la arquitectura están listas y se necesita descomponerlas en tareas atómicas ejecutables por agentes en una sola sesión, con mapa de archivos, grafo de dependencias, comandos de verificación, ruteo Opus/Sonnet y sincronización opcional con GitHub Issues + Projects (sub-issues y dependencias)."
argument-hint: "[ruta a docs/04-specs/stories/<epica>.md]"
model: opus
---

# Task Decomposer — De Historias a Tareas Atómicas para Agentes

- **Modelo:** `Claude Opus` (fijado con `model: opus` en el frontmatter).
- **Dependencias:** `codebase-memory-mcp` (para inspeccionar archivos y símbolos existentes sin leer el repo entero), `gh` CLI con scopes `repo` y `project` (opcional, solo si el usuario pide seguimiento en GitHub Issues + Projects). Escritura en `docs/04-specs/tasks/<historia>-tasks.md`.

## Ley de Hierro
**Ninguna tarea puede ser ambigua ni tan grande como para agotar una ventana de contexto.** Cada tarea debe tocar un conjunto acotado de archivos, tener un único comando de verificación determinista y poder ejecutarse en una sesión limpia sin que el agente tenga que adivinar nombres de tipos, rutas ni fronteras arquitectónicas.

## Protocolo de Ejecución

### Paso 1: Lectura de contexto y estado real del repo
1. Lee la historia en `docs/04-specs/stories/<epica>.md`, `docs/03-architecture/system-design.md` (si existe) y `docs/02-ux/DESIGN.md` (si hay UI).
2. Usa `codebase-memory-mcp` para ubicar módulos, repositorios, esquemas Zod y componentes ya existentes en el proyecto (evita duplicar helpers o romper convenciones reales).
3. **Repo sin código** (no existe `package.json`): la primera tarea del plan es el bootstrap con skill ejecutor `/project-scaffold` y `[Sonnet]`; todas las demás dependen de ella.

### Paso 2: Mapa de Archivos ANTES de las tareas
Diseña primero una tabla **Archivo → Acción (`Crear`/`Modificar`) → Responsabilidad única**.
- Separa estrictamente capas: esquema/migración DB, contratos Zod compartidos, dominio/caso de uso, controlador/Server Action, componentes UI, tests E2E.
- Evita archivos monolíticos (>300 líneas estimadas).

### Paso 3: Descomposición en Tareas Atómicas (`T-01`, `T-02`, ...)
Cada tarea debe ser completable en un único ciclo TDD y declarar obligatoriamente:
- **ID y Título imperativo:** Ej. `T-03: Implementar caso de uso CreateSubscription con validación Zod y puerto de repositorio`.
- **Modelo asignado:**
  - `[Opus]` → Migraciones DB, Auth/RBAC, lógica de dominio compleja, integraciones críticas, arquitectura.
  - `[Sonnet]` → Contratos simples, CRUD repetitivo, vistas UI estándar sobre `DESIGN.md`, assets, ajustes mecánicos.
- **Skill de ejecución recomendado:** `/project-scaffold` (solo bootstrap), `/db-modeler`, `/api-builder`, `/ui-builder`, `/web-assets` o `/qa-verifier`.
- **Diseño (solo tareas de UI):** enlace a la página de Penpot y fecha de aprobación del owner (`.claude/rules/22-design-first-penpot.md`). Si aún no hay maquetado aprobado, añade una tarea previa de diseño en Penpot (`/ux-system`) y marca las tareas de UI como bloqueadas por ella.
- **Dependencias:** `Ninguna` o `Depende de: T-01, T-02` (incluir diagrama Mermaid del grafo si hay >4 tareas).
- **Archivos exactos:** Rutas completas a crear/modificar.
- **Especificación precisa (sin transcribir el código entero):** Firmas de funciones/tipos exactos, nombres de tablas/endpoints, reglas de error y lista de casos de test obligatorios. **Prohibido pegar bloques largos de implementación completa en el plan.**
- **Comando de verificación determinista:** Comando exacto en PowerShell que debe retornar `exit code 0` (ej. `pnpm --filter api test src/modules/billing/create-subscription.spec.ts; pnpm typecheck`).

### Paso 4: Auto-Revisión Obligatoria de 5 Puntos (Patrón `writing-plans`)
Antes de mostrar el plan al usuario, audítalo internamente contra estos 5 criterios y corrige cualquier fallo:
1. **Cobertura 100%:** ¿Cada criterio *Given-When-Then* y cada uno de los 6 bordes de la historia está cubierto por al menos una tarea?
2. **Cero placeholders:** ¿Hay algún `TBD`, `por definir`, `similar al anterior` o nombre genérico?
3. **Consistencia cruzada de nombres:** ¿Los nombres de tipos, rutas, esquemas Zod y endpoints en `T-01` coinciden carácter por carácter con `T-05`?
4. **Sección *Review Focus*:** Incluir los **5 modos de fallo más probables** de esta historia (ej. IDOR, race condition, fuga de props RSC, migración bloqueante) y qué test específico lo atrapa.
5. **Proporción:** El plan debe ser conciso y estructurado, nunca más extenso que el código que especifica.

### Paso 5: Escritura y Sincronización Opcional con GitHub (Issues + Projects)
1. Guarda el plan en `docs/04-specs/tasks/<historia>-tasks.md` usando [`assets/task-plan.template.md`](assets/task-plan.template.md). Usa IDs globales con prefijo de historia (`E01-US01-T01`) cuando planifiques más de una historia, para que título de Issue, rama y commit no colisionen.
2. Pregunta al usuario si desea seguimiento en GitHub. Solo tras confirmación, lee [`references/github-projects.md`](references/github-projects.md): setup único del tablero (si no existe), Issues de historias y luego `scripts/sync-github-tasks.ps1` (ejecútalo primero con `-Help` y `-DryRun`). El script crea cada tarea como **sub-issue** de su historia, la agrega al Project con sus campos y crea las dependencias *blocked by* del grafo.

## Tabla Anti-Racionalización

| Excusa común | Realidad / Regla obligatoria |
| :--- | :--- |
| "Junto DB, API y UI en una sola tarea para ir más rápido." | Mezclar capas en una tarea dispara el consumo de tokens, rompe TDD limpio y dificulta revertir errores. Mantener tareas verticales pequeñas o por capa atómica. |
| "Escribo todo el código dentro del archivo de tareas para ayudar al agente." | Un plan con código entero duplica tokens y hace que el agente copie bugs sin pensar. Especifica contratos, firmas y tests; la implementación vive en el skill ejecutor. |
| "Asigno todo a Opus por seguridad." | Etiquetar correctamente `[Sonnet]` en tareas mecánicas estira significativamente tu cuota de Claude. |

## Stop Conditions
- **Éxito:** `docs/04-specs/tasks/<historia>-tasks.md` escrito, pasando la auto-revisión de 5 puntos, y (si se solicitó) Issues creados como sub-issues, en el Project y con dependencias, con sus URLs listadas.
- **Fallo terminal:** Si `gh auth status` falla al intentar crear Issues, no reintentar en bucle; guardar el Markdown local y reportar el comando `gh auth login`.

## Verification-Before-Completion Gate
Verifica que cada tarea tenga: (1) ruta exacta de archivos, (2) etiqueta `[Opus]` o `[Sonnet]`, (3) skill ejecutor, (4) comando de verificación y (5) cobertura completa en *Review Focus*. Recomienda ejecutar `/clear` y arrancar `T-01` en una sesión limpia.
