---
trigger: glob
globs: ["**/mongo/**/*.ts", "**/*.schema.ts", "**/collections/**/*.ts"]
description: Estándares de modelado, índices ESR y rendimiento para MongoDB (cuando exista ADR)
---

# Reglas de MongoDB (Uso Condicional por ADR)

1. **Justificación obligatoria:** MongoDB solo se añade al proyecto si existe un ADR en `docs/03-architecture/adrs/` que justifique por qué PostgreSQL (Neon) no es la mejor opción para ese subdominio.
2. **Modelado guiado por acceso:** Diseña documentos según los 3 patrones de lectura/escritura principales, no replicando tablas normalizadas con cadenas de `$lookup`.
3. **Límites estructurales anti-degradación:**
   - **Prohibidos los arrays sin cota** (*unbounded arrays*): nunca incrustes colecciones que crezcan indefinidamente (comentarios, logs, eventos) dentro de un documento; usa patrón *Bucket* o colección referenciada.
   - Vigila el límite BSON de 16 MB y valida todo documento en la frontera de escritura con esquemas Zod antes de persistir.
4. **Índices y consultas:**
   - Aplica estrictamente la **regla ESR** (*Equality -> Sort -> Range*) al definir índices compuestos.
   - Prohibido desplegar rutas calientes con `COLLSCAN`; verifica con `explain("executionStats")` en desarrollo.
   - Define `maxTimeMS` en consultas no triviales, proyecta solo los campos necesarios y usa `writeConcern: { w: "majority" }` en entornos productivos.
