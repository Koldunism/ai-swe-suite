---
name: api-builder
description: "Usar cuando se implementa una tarea atómica de backend (casos de uso, repositorios Drizzle/Mongo, controladores NestJS o Route Handlers/Server Actions en Next.js) siguiendo TDD estricto, Arquitectura Limpia, validación Zod, defensa anti-IDOR y ahorro de tokens."
argument-hint: "[T-XX]"
---

# API Builder — Backend TDD, Clean Architecture y Defensa en Profundidad

- **Modelo recomendado:** `Claude Opus` (dominio complejo, Auth, pagos, transacciones) o `Claude Sonnet` (CRUD acotado y adaptadores simples). Hereda el modelo de la sesión: ajústalo con `/model` según la etiqueta `[Opus]`/`[Sonnet]` de la tarea.
- **Dependencias:** `codebase-memory-mcp`, `Context7 MCP`, `context-mode` (para salidas extensas de Vitest/tsc), `pnpm`.

## Ley de Hierro
**Ningún código de producción backend se escribe sin ver fallar primero el test que especifica su comportamiento (Rojo → Verde → Refactor), y ningún endpoint o Server Action se da por listo sin validación Zod y control explícito de propiedad del recurso (anti-IDOR).**

## Protocolo de Ejecución

### Paso 1: Carga quirúrgica de contexto (Ahorro de tokens)
1. Lee la tarea atómica en `docs/04-specs/tasks/<historia>-tasks.md` (solo la tarea asignada `T-XX`) y, en la historia, los criterios (`CA-n`, `B1–B6`) y cambios aprobados que esa tarea cubre.
2. Usa `codebase-memory-mcp` para encontrar puertos, repositorios, errores de dominio y esquemas Zod ya existentes; evita abrir archivos irrelevantes.
3. Si usas una API externa o de framework que no hayas verificado en esta sesión, consúltala con `Context7 MCP`.

### Paso 1.5: ¿Seguir o frenar?
Contrasta la tarea con la historia, los ADR y el código real **antes de escribir el primer test**.

**Frena y pregunta** si:
- la tarea contradice la historia o un ADR (otro límite, otro permiso, otro estado);
- falta por definir una regla de dinero, permisos, estados, fechas o borrado de datos;
- cumplirla exige algo que la tarea no prevé: migración, dependencia nueva, cambio de un contrato público o archivos fuera de su mapa;
- el código que la tarea da por hecho no existe o se comporta de otra manera.

Al frenar, cita ambas fuentes (`archivo:línea`), di qué pasaría con cada opción y recomienda una. No elijas en silencio ni corrijas tú la historia o la tarea. Un test que fija la versión equivocada pasa en verde igual.

**Sigue sin preguntar** en lo interno y fácil de revertir (nombres, estructura, detalles que el repo ya resuelve de una forma): decide y menciónalo al cerrar. Si el conflicto aparece a mitad del trabajo, aplica lo mismo en ese momento.

### Paso 2: Ciclo TDD Estricto (Rojo → Verde → Refactor)
1. **ROJO:** Crea el archivo `*.spec.ts` cubriendo:
   - Camino feliz con aserciones concretas sobre estado y respuesta.
   - Fallo de validación Zod (entrada malformada o campos desconocidos).
   - Rechazo de autorización/IDOR (usuario B intentando leer/mutar recurso de usuario A).
   - Caso de borde especificado en la tarea (conflicto, idempotencia o recurso inexistente).
   Ejecuta el test en PowerShell (`pnpm test <archivo>.spec.ts`) y **verifica que falla por la razón esperada** (nunca por error de sintaxis accidental sin reportar).
2. **VERDE:** Implementa el código mínimo respetando separación de capas:
   - `domain/`: Entidades, reglas puras, interfaces de repositorio y errores de dominio tipados (cero imports de NestJS/Next.js/Drizzle).
   - `application/`: Caso de uso que valida permisos/propiedad, coordina el dominio y llama a puertos.
   - `infrastructure/`: Repositorio Drizzle/Mongo + controlador NestJS o Server Action/Route Handler de Next.js.
3. **REFACTOR:** Limpia duplicación sin cambiar contratos ni romper tests.
4. **COMPROBAR LOS TESTS** (obligatorio si la regla decide dinero, permisos, fechas, estados o cantidades): rompe a propósito cada regla y cada límite y confirma que algún test falla. El script no modifica el repositorio; el formato del JSON está en su cabecera:
   ```powershell
   node "${CLAUDE_SKILL_DIR}/../qa-verifier/scripts/mutants.mjs" "<carpeta-temporal>/mutants.json"
   ```
   Una rotura que sobrevive es un caso de test que falta: añádelo antes de seguir.

### Paso 3: Controles Obligatorios según Perfil
- **Si es Next.js (Perfil MVP — Server Actions / Route Handlers):**
  - Tratar cada Server Action (`'use server'`) como endpoint `POST` público: verificar sesión (Better Auth), parsear con `schema.safeParse(input)` y delegar al caso de uso.
  - Nunca devolver objetos crudos de error SQL al cliente; mapear errores de dominio a códigos HTTP / objeto `{ ok: false, code, message }` seguro.
- **Si es NestJS (Perfil Monorepo):**
  - Respetar el `Global AuthGuard`; marcar `@AllowAnonymous()` solo si la spec lo pide explícitamente.
  - Validar `body`/`params`/`query` con Zod Pipe estricto.
  - Prohibido crear *barrel files* (`index.ts`) internos, usar `forwardRef()` o `Scope.REQUEST`.
  - Si es un webhook externo: leer `rawBody`, verificar firma criptográfica antes de procesar y registrar `eventId` para idempotencia.
- **Integridad de datos:**
  - Toda operación con 2 o más escrituras dependientes va dentro de `db.transaction(...)`.
  - Todo listado aplica límite máximo (`limit <= 100`) y paginación.

### Paso 4: Verificación Determinista
Ejecuta en PowerShell (usando `context-mode` si la suite genera salida extensa):
```powershell
pnpm test <archivo>.spec.ts
pnpm typecheck
pnpm lint
```

### Paso 5: Lo que los tests no ven
Los tests en verde solo hablan de lo que ejecutan. Declara lo que esta tarea toca y ninguna prueba ejercitó, con el motivo y cómo comprobarlo. Repasa:
- repositorio o servicio externo sustituido por un doble (SQL, restricciones y errores reales sin probar);
- dos peticiones simultáneas sobre el mismo recurso, reintentos y eventos duplicados;
- migración sobre datos existentes y volumen real;
- configuración que solo existe en producción (variables, permisos, zona horaria, límites de la plataforma).

Lista solo lo que aplica. Si puedes comprobarlo ahora con poco esfuerzo, hazlo en lugar de declararlo.

## Tabla Anti-Racionalización

| Excusa común | Realidad / Regla obligatoria |
| :--- | :--- |
| "El endpoint es un CRUD simple, escribo el test después de implementarlo." | Los tests escritos después suelen validar el bug junto con la implementación. Respeta Rojo → Verde siempre. |
| "Ya validé el formulario en React, no hace falta Zod en el Server Action / NestJS." | El cliente es hostil. Toda frontera backend valida con Zod independientemente del frontend. |
| "La tarea es más reciente que la historia, así que manda." | Una tarea reparte el trabajo, no cambia las reglas. Si no hay un cambio aprobado escrito, pregunta. |
| "El query busca por `id`, nadie va a adivinar el UUID de otro usuario." | Oscuridad no es seguridad (OWASP A01 Broken Access Control). Filtra siempre por `and(eq(table.id, id), eq(table.userId, actor.id))` o verifica propiedad en el caso de uso. |
| "Aprovecho y refactorizo otro módulo que vi feo." | Fuera de alcance. Rompe el diff limpio y ensucia el PR. Anótalo como nota técnica sin tocar archivos fuera de la tarea. |

## Stop Conditions
- **Éxito:** Tests de la tarea (unitarios e integración), `pnpm typecheck` y `pnpm lint` en `exit code 0`; únicamente los archivos declarados en la tarea fueron tocados.
- **Regla de 3 fallos:** Si tras 3 intentos de corrección un test o error de tipos persiste, detener y cambiar a `/systematic-debug` en lugar de parchear a ciegas.

## Verification-Before-Completion Gate
Antes de responder que la tarea está lista, muestra los comandos ejecutados en este turno, su `exit code 0` real y la lista exacta de archivos modificados (`git status --short`) y el apartado **Sin comprobar** del Paso 5 (o por qué está vacío).
