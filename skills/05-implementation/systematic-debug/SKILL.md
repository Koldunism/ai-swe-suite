---
name: systematic-debug
description: "Usar ante cualquier bug, fallo de test, error de hidratación, fallo de build o comportamiento inesperado: impone debugging científico en 4 fases (causa raíz, patrón, hipótesis única, test rojo-verde) con regla estricta de parada tras 3 fallos para impedir parcheo a ciegas."
argument-hint: "[síntoma o comando que falla]"
model: opus
---

# Systematic Debug — Debugging Científico y Regla de los 3 Fallos

- **Modelo:** `Claude Opus` (fijado con `model: opus` en el frontmatter).
- **Dependencias:** `codebase-memory-mcp`, `context-mode` (para aislar logs largos y stack traces sin saturar el contexto), `pnpm`.
- **Referencia bajo demanda:** Leer [`references/root-cause-and-defense.md`](references/root-cause-and-defense.md) cuando el origen del dato corrupto esté varios niveles arriba del punto de fallo o ante bugs intermitentes (*flaky*).

## Ley de Hierro
**PROHIBIDO proponer o escribir cualquier fix antes de demostrar con evidencia la causa raíz exacta.** Arreglar síntomas en el lugar donde explotan esparce bugs ocultos por todo el sistema. Única excepción: un fix `Probable` (Fase 3) que el usuario acepta de forma explícita.

## Protocolo en 4 Fases Bloqueantes

### Fase 1: Investigación de Causa Raíz (Solo lectura / Diagnóstico)
1. **Leer el error completo:** Captura el stack trace entero (vía `context-mode` si supera 40 líneas), códigos HTTP, logs de servidor y consola. No resumas ni saltees líneas.
2. **Reproducir de forma determinista:** Identifica los pasos exactos o comando que disparan el fallo el 100% de las veces. Si es intermitente, documenta condiciones (timing, caché, orden de tests).
3. **Revisar cambios recientes:** Ejecuta `git diff` / `git log -n 5 --oneline` para verificar qué cambió justo antes del fallo.
4. **Rastreo hacia atrás (*Root-Cause Tracing*):** Usa `codebase-memory-mcp` para seguir la cadena de llamadas desde el punto del error hasta la frontera donde nació el dato inválido o estado corrupto (ver [`references/root-cause-and-defense.md`](references/root-cause-and-defense.md)).

### Fase 2: Análisis de Patrón
1. Busca un caso similar dentro del mismo repositorio que **sí funcione** usando `codebase-memory-mcp`.
2. Compara ambos flujos línea por línea y enumera **todas** las diferencias (tipos, middleware, headers, orden de providers, transacciones, serialización) sin asumir "esa diferencia no importa".

### Fase 3: Hipótesis Única y Prueba Mínima
1. Enuncia en voz alta una única hipótesis verificable: *"Creo que la causa raíz es **X** porque **Y**; si observo **Z**, queda confirmada."*
2. Realiza **una sola** comprobación diagnóstica (log temporal acotado, inspección de query o test mínimo) para confirmar o refutar.
3. Si la hipótesis se refuta, **revierte** cualquier instrumentación temporal y sugiere `/rewind` si el hilo acumuló intentos muertos antes de formular una nueva hipótesis.

4. **Declara la confianza en la causa** antes de pasar a la Fase 4:

   | Nivel | Qué lo justifica | Qué permite |
   | :--- | :--- | :--- |
   | **Demostrada** | Reproduces el fallo y, al cambiar solo la causa, aparece y desaparece | Fase 4 |
   | **Probable** | La evidencia encaja y descartaste las alternativas que nombras, pero no lo reproduces | Instrumentar o contener. Un fix solo si el usuario lo acepta sabiendo que no está demostrado |
   | **Hipótesis** | Encaja, pero hay otras explicaciones abiertas | Seguir investigando |

   "Coincide en el tiempo con ese commit" y "el error desapareció" no demuestran una causa.

### Fase 4: Implementación con Test de Regresión (Rojo → Verde)
**Con un fix `Probable` aceptado** no hay fallo reproducido, así que no finjas un test rojo del incidente. En su lugar: (a) un test que falle sin el fix y cubra la condición concreta que cambias, (b) un registro o métrica que permita ver si el fallo vuelve, y (c) qué dato y en qué plazo confirmaría o desmentiría la causa.

1. **Escribe primero el test más pequeño posible que reproduce el bug** y ejecútalo para verlo **FALLAR** exactamente con el error investigado.
2. **Aplica un único fix quirúrgico en la causa raíz** (cero refactors "de paso", cero mejoras cosméticas mezcladas).
3. Si el bug atravesó varias capas sin ser detectado, añade validación defensiva en la frontera de entrada (*Defense-in-Depth*, ver referencia).
4. Ejecuta el test nuevo + la suite afectada + `pnpm typecheck` y confirma todo en `exit code 0`.

## Regla de Parada Arquitectónica (3 Fallos = STOP)
Si tras **3 intentos de fix** el bug persiste, o cada arreglo destapa un fallo inesperado en otro módulo:
1. **DETENTE inmediatamente.** Prohibido intentar un 4.º parche.
2. Reconoce que esto ya no es un bug aislado sino un **síntoma arquitectónico** (acoplamiento oculto, ciclo DI, carrera de estado, mal diseño de transacción o caché mal particionada).
3. Presenta al usuario: (a) las 3 hipótesis probadas y descartadas con evidencia, (b) el problema estructural sospechado, y (c) opciones arquitectónicas concretas antes de tocar otra línea de código.

## Tabla Anti-Racionalización

| Excusa común | Realidad / Regla obligatoria |
| :--- | :--- |
| "Es un `undefined` obvio, le pongo `?.` y seguimos." | El optional chaining enmascara por qué llegó `undefined`. Rastrea el origen real antes de silenciarlo. |
| "Pruebo cambiar 3 cosas a la vez para ahorrar tiempo." | Si funciona no sabrás cuál lo arregló ni qué rompiste; si falla duplicas la entropía. Una variable por vez. |
| "Ya lo probé a mano y anda, no hace falta escribir test de regresión." | Sin test automatizado que falle antes del fix, el bug volverá en el próximo refactor. |
| "Un intento más y seguro sale (intento #4)." | Violar la regla de los 3 fallos quema cuota y destruye el árbol de trabajo. Escala al humano. |

## Verification-Before-Completion Gate
Confirma en tu cierre: (1) causa raíz con archivo, línea y nivel de confianza (`Demostrada`, salvo que el usuario aceptara un fix `Probable`: entonces di qué queda por vigilar), (2) test de regresión visto fallar antes y pasar después (en un fix `Probable`, los tres puntos de la Fase 4), (3) limpieza de logs temporales de diagnóstico (`git diff`), y (4) suite relevante + `pnpm typecheck` con `exit code 0`.
