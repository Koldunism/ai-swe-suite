# Rúbrica de Auditoría: Modos de Fallo Típicos de Código Generado por IA

Los agentes de código cometen errores distintos a los humanos: raramente fallan en sintaxis, pero introducen fallos sutiles de **contexto, seguridad de frontera y sobre-ingeniería**. Auditar explícitamente estos 8 patrones:

## 1. Alucinación de Seguridad (Falsa sensación de protección)
- Verificar autenticación (`if (!session)`) pero **olvidar autorización de propiedad** (`project.ownerId !== session.user.id`).
- Proteger solo la página en `middleware.ts` dejando el Server Action o Route Handler abierto a invocación directa `POST`.
- Validar con Zod pero luego hacer `db.update(table).set(req.body)` en vez de usar el objeto `parsed.data` saneado (mass assignment).

## 2. Fugas en la Frontera RSC (Next.js App Router)
- Pasar un registro de Drizzle (`const user = await db.query.users.findFirst(...)`) entero como prop a un componente `'use client'`.
- Importar accidentalmente un módulo con secretos en un árbol cliente o filtrar credenciales bajo `NEXT_PUBLIC_`.

## 3. Trampas de NestJS y TypeScript
- Introducción de `index.ts` (*barrel files*) entre módulos que crean dependencias circulares intermitentes.
- Uso de `forwardRef(() => ...)` para callar un ciclo de DI en lugar de desacoplar el puerto.
- Uso de `Scope.REQUEST` en un servicio de negocio que luego se inyecta en un cron/worker.
- Aserciones de tipo peligrosas (`as unknown as Foo`, `any`, `!` non-null assertion sobre datos de red/DB).

## 4. Bombas de Tiempo en Base de Datos (Neon / MongoDB)
- Loops `for (const item of items) { await db.select()... }` (N+1 silencioso).
- `SELECT *` o listados sin `.limit(...)`.
- Migraciones con `DROP COLUMN`, `ALTER TYPE` o `SET NOT NULL` directo sobre tablas pobladas sin `lock_timeout` ni patrón *Expand-and-Contract*.
- En MongoDB: `$push` sobre arrays sin límite ni paginación, o consultas filtradas sin índice ESR.

## 5. Tests Teatro (*Theater Tests*)
- Tests que mockean el propio método o repositorio de tal forma que siempre retornan el valor esperado aunque la lógica esté rota.
- Tests que solo prueban el *happy path* y omiten `401/403`, entradas inválidas y concurrencia.
- Snapshots gigantes que nadie revisa y solo se regeneran con `-u`.

## 6. Amnesia de Repositorio (Duplicación)
- El agente crea un nuevo helper de formato de fecha, cliente HTTP, botón o clase de error porque no consultó `codebase-memory-mcp` antes de implementar.

## 7. Manejo de Errores Tóxico
- `catch (e) { console.error(e); return null; }` tragándose fallos críticos de persistencia o pagos.
- Devolver `error.message` crudo de PostgreSQL/Drizzle al frontend (expone nombres de tablas, constraints y estructura interna).

## 8. Exceso de Abstracción (Sobre-ingeniería)
- Crear *Factory + Strategy + AbstractBaseService* para una regla de negocio de 15 líneas que solo tiene una implementación.
