---
name: market-scout
description: "Usar cuando se necesita relevar competidores reales, precios, límites de planes gratuitos, quejas de usuarios y huecos de mercado con URLs verificadas para generar docs/01-discovery/market-research.md a partir de un idea-brief.md."
argument-hint: "[ruta a idea-brief.md]"
model: opus
---

# Market Scout — Relevamiento Competitivo Verificable

- **Modelo:** `Claude Opus` (fijado con `model: opus` en el frontmatter).
- **Dependencias:** Herramientas nativas `WebSearch` + `WebFetch` de Claude Code (alternativa: `Fetch MCP` global; opcionalmente `Firecrawl Free MCP`). Escritura exclusiva en `docs/01-discovery/market-research.md`.

## Ley de Hierro
**PROHIBIDO citar precios, límites de tiers o funcionalidades de competidores de memoria.** Cada dato competitivo debe provenir de una página consultada en la sesión actual con URL exacta y fecha. Lo que no pueda verificarse se etiqueta explícitamente `[NO VERIFICADO]`.

## Protocolo de Ejecución

### Paso 1: Lectura de entrada
Lee `docs/01-discovery/idea-brief.md`. Si no existe, detente y sugiere correr `/idea-forge` primero (o solicita un resumen de 5 líneas de problema + ICP).

### Paso 2: Mapeo de 3 círculos de competencia
Identifica mediante `WebSearch` y `WebFetch` (o `Fetch MCP`):
1. **Competidores directos (3 a 5):** Resuelven el mismo dolor para el mismo ICP.
2. **Sustitutos / *Status Quo* (1 a 2):** Cómo lo parchean hoy (hojas de cálculo, Notion, agencias, proceso manual).
3. **Referentes adyacentes (1 a 2):** Herramientas de nichos vecinos con buena UX o modelo de precios copiable.

### Paso 3: Extracción verificada en 5 dimensiones
Para cada competidor consultado, extraer y registrar URL + fecha (`YYYY-MM-DD`):
1. **Posicionamiento:** Propuesta de valor en su hero y segmento al que apunta.
2. **Pricing y límites reales:** Tier gratuito, precio de entrada, unidad de cobro (por asiento, por uso, tarifa plana) y fricciones de pago.
3. **Fortalezas técnicas / *Moat*:** Efectos de red, integraciones exclusivas, barreras regulatorias o volumen de datos.
4. **Quejas recurrentes verificadas:** Buscar evidencia real en reseñas, foros, subreddits o changelogs públicos (complejidad excesiva, precio enterprise, mal soporte, UX anticuada).
5. **Brecha explotable para un solo dev:** Qué ángulo concreto puede ganar sin competir en *feature parity*.

### Paso 4: Veredicto de viabilidad
Emitir un diagnóstico franco de mercado:
- **Verde:** Dolor con gasto demostrado y hueco claro (ej. incumbentes caros/complejos para un sub-nicho).
- **Amarillo:** Mercado saturado; viable solo con distribución propia o cuña muy específica.
- **Rojo:** *Moat* insuperable, regulación costosa o ausencia de disposición a pagar demostrada.

### Paso 5: Escritura del artefacto
Guardar en `docs/01-discovery/market-research.md` usando [`assets/market-research.template.md`](assets/market-research.template.md).

## Tabla Anti-Racionalización

| Excusa común | Realidad / Regla obligatoria |
| :--- | :--- |
| "Conozco los precios de ese SaaS de memoria, ahorro un fetch." | Los precios SaaS cambian cada trimestre. Sin consulta real en sesión, marcar `[NO VERIFICADO]`. |
| "El sitio bloqueó el scraping (403/Cloudflare), voy a estimar." | Si una URL devuelve 403 o bloqueo JS, registrar el fallo, buscar fuente secundaria verificable (docs, comparativas recientes) o marcar `[NO VERIFICADO]`. Jamás inventar. |
| "No encontré competidores, ¡es un océano azul!" | Cero competidores casi siempre indica cero demanda o mala búsqueda de palabras clave. Buscar cómo resuelven el problema manualmente (*status quo*). |

## Stop Conditions
- **Éxito:** `docs/01-discovery/market-research.md` escrito con mínimo 3 competidores + *status quo*, todas las cifras con fuente/fecha o `[NO VERIFICADO]`, y veredicto de viabilidad.
- **Fallo transitorio:** Error de red o timeout en `WebFetch` / `Fetch MCP` → máximo 2 reintentos o búsqueda alternativa.
- **Fallo terminal / Escalado:** Si los sitios críticos tienen paywall o antibot estricto, pedir al usuario pegar la tabla de precios o URLs específicas.

## Verification-Before-Completion Gate
Verifica que cada fila de la matriz comparativa en `docs/01-discovery/market-research.md` tenga URL y fecha (o etiqueta `[NO VERIFICADO]`) y que el veredicto incluya riesgos reales. Recomienda avanzar a `/prd-architect`.
