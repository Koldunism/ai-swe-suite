# Referencia: Root-Cause Tracing, Defense-in-Depth y Condition-Based Waiting

## 1. Root-Cause Tracing (Rastreo hacia atrás)
Cuando un error explota en profundidad (ej. Drizzle rechaza `null`, React falla hidratación, NestJS lanza 500):
1. Anota el síntoma exacto y el valor inválido recibido.
2. Pregunta: **¿Qué función llamó a esta y le pasó ese valor?**
3. Repite hacia arriba por la pila de llamadas (usando `codebase-memory-mcp`) hasta llegar al **origen real** (input sin validar, mapeo roto, timezone inconsistente, race condition o estado stale).
4. Corrige en el origen, nunca únicamente con un `if (!x) return` al fondo de la pila.

## 2. Defense-in-Depth (Validación en capas tras arreglar la causa raíz)
Una vez corregido el origen, agrega barreras ligeras en 3 puntos clave para hacer el bug estructuralmente imposible en el futuro:
- **Capa 1 (Frontera externa):** Esquema Zod estricto rechazando datos inválidos antes de entrar al sistema.
- **Capa 2 (Dominio / Caso de uso):** Invariantes tipadas (Value Objects o guardas que lancen `ValidationError`/`DomainError`).
- **Capa 3 (Persistencia):** Restricciones reales en PostgreSQL (`NOT NULL`, `UNIQUE`, `CHECK`, `FOREIGN KEY`).

## 3. Condition-Based Waiting (Eliminar flakiness en tests y código asíncrono)
Ante bugs de timing o tests que fallan de forma intermitente:
- **Prohibido** añadir `setTimeout` / `waitForTimeout(1000)` para "darle tiempo".
- Espera siempre por la **condición observable real** (cambio de estado en DOM con `expect(locator).toBeVisible()`, resolución de evento, confirmación de promesa o polling acotado con timeout explícito).
