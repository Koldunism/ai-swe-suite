---
trigger: always_on
description: Disciplina obligatoria de ahorro de tokens y gestión de contexto en Antigravity
---

# Higiene de Tokens y Contexto

1. **Explorar por grafo antes que por fuerza bruta:** Usa `codebase-memory-mcp` para ubicar símbolos, referencias y cadenas de llamadas. Solo lee un archivo completo cuando vayas a editarlo o el grafo sea insuficiente.
2. **Documentación sin alucinaciones:** Consulta `Context7 MCP` antes de usar APIs recientes de Next.js, React, NestJS, Drizzle, Better Auth, Tailwind o Playwright. No pegues páginas enteras en el chat.
3. **Salidas ruidosas aisladas:** Ejecuta suites completas de tests, builds con muchos errores o comandos de logs largos mediante `context-mode` (o filtrando la salida) para no inundar el historial con kilobytes de ruido.
4. **Cero lectura de cajas negras:** Si un skill incluye scripts en `scripts/`, ejecútalos con `-Help` o `--help` antes de abrir su código fuente.
5. **Control de fatiga de contexto:** Cuando un hilo supere una fase completa o se acerque al 70% de contexto, recomienda explícitamente al usuario ejecutar `/session-handoff` seguido de `/clear` (o `/compact`). Sugiere `/btw` para preguntas laterales sin ensuciar el hilo actual y `/rewind` si una hipótesis de debugging falló.
6. **Ruteo consciente de modelo:** Indica al usuario si una tarea atómica mecánica puede correrse en **Gemini 4 Hydrogen** para preservar cuota de **Gemini 4 Argon**.
