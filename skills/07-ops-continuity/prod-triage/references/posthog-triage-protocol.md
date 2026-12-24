# Referencia de Triaje en Producción (PostHog Read-Only)

## 1. Matriz de Severidad (Solo Dev Webapp)

| Nivel | Criterio de impacto | Acción inmediata |
| :--- | :--- | :--- |
| **P0 — Crítico** | Caída total, login/registro (Better Auth) roto, pagos/webhooks fallando, fuga de datos/IDOR o pérdida de datos en Neon. | **Contener primero** (sección "Contener antes de diagnosticar" del skill) y después abrir `/systematic-debug` prioritario. |
| **P1 — Alto** | Flujo principal del MVP roto para un segmento real (ej. Safari/iOS, cookies ITP, error 500 recurrente en acción núcleo) o source maps ausentes impidiendo diagnóstico. | Crear GitHub Issue `priority:p1` y corregir en el próximo ciclo inmediato. |
| **P2 — Medio** | Error manejado o degradación en flujo secundario, fallo cosmético visible o caída parcial de ingesta de analítica no crítica. | Registrar Issue `priority:p2` para el backlog de la semana. |
| **P3 — Bajo / Ruido** | Errores de extensiones de navegador del usuario, bots/scanners golpeando `/wp-admin`, cancelaciones de red al navegar rápido. | Documentar patrón; no invertir tiempo de ingeniería. |

## 2. Cheques de Salud de Analítica e Ingesta
Revisar siempre en PostHog (solo lectura):
1. **Ingestion Warnings:** Advertencias por IDs inválidos (`identify` con `"null"`, `"undefined"` o `"anonymous"`), eventos rechazados por tamaño o timestamps futuros.
2. **Convención `objeto_verbo`:** Detectar si aparecieron eventos duplicados o con nombres fuera de `PRD.md`.
3. **Auditoría de PII:** Confirmar que no se estén capturando contraseñas, tokens de sesión, encabezados `Authorization` ni payloads completos de formularios privados en propiedades de eventos o excepciones.
4. **Cuota gratuita:** Vigilar el consumo mensual frente a los topes de PostHog Free (1M eventos, 100k excepciones/mes) para ajustar muestreo o filtrar ruido de bots antes de tocar el tope duro.

## 3. Plantilla de GitHub Issue de Incidente
```markdown
## Incidente de Producción — [P0/P1/P2] Título corto

- **Fuente:** PostHog Error Tracking (`<URL directa al issue/evento>`)
- **Impacto:** X usuarios únicos · Y ocurrencias · Ventana: YYYY-MM-DD HH:MM UTC
- **Release detectado:** `<commit-sha>`
- **Entorno / Cliente:** `<Navegador / OS / Ruta>`

### Evidencia Técnica
- **Error:** `<mensaje exacto>`
- **Símbolo correlacionado:** `ruta/archivo.ts:línea` (`NombreFuncion`)
- **Último commit en archivo:** `<sha> - <mensaje>`

- **Confianza en la causa:** Probable / Hipótesis — `<qué la confirmaría>`
- **Contención:** `<medida, hora y dato que muestra que el daño paró>` / No necesaria

### Criterio de Reproducción y Test de Regresión
- **Archivo de test objetivo:** `ruta/archivo.spec.ts`
- **Escenario Given-When-Then:** ...
```
