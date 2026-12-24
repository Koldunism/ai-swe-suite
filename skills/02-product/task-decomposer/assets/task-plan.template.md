# Plan de Tareas Atómicas — {{STORY_ID}}: {{STORY_NAME}}

- **Historia fuente:** `docs/04-specs/stories/{{STORY_FILE}}` · Issue #{{STORY_ISSUE}} (si hay seguimiento en GitHub; lo lee `scripts/sync-github-tasks.ps1`)
- **Arquitectura fuente:** `docs/03-architecture/system-design.md`

## 1. Mapa de Archivos
| Archivo | Acción | Responsabilidad única |
| :--- | :--- | :--- |
| `...` | Crear / Modificar | |

## 2. Grafo de Dependencias
```mermaid
graph LR
  T01[T-01 Esquema DB] --> T02[T-02 Caso de uso]
  T02 --> T03[T-03 Endpoint/Action]
  T03 --> T04[T-04 UI + Browser check]
```

## 3. Tareas Atómicas

### T-01: [Título imperativo]
- **Modelo:** `[Opus]` | `[Sonnet]`
- **Skill ejecutor:** `/project-scaffold` | `/db-modeler` | `/api-builder` | `/ui-builder` | `/web-assets` | `/qa-verifier`
- **Depende de:** Ninguna
- **Cubre:** CA-1, B2
- **Archivos:** `ruta/exacta.ts`, `ruta/exacta.spec.ts`
- **Especificación (contratos y firmas):**
  - [Nombres exactos de tipos, esquemas Zod, métodos o tablas]
- **Tests obligatorios:**
  - [ ] Test 1 (happy path)
  - [ ] Test 2 (borde / error)
- **Verificación determinista (PowerShell):**
  ```powershell
  pnpm test ruta/exacta.spec.ts; pnpm typecheck
  ```

## 4. Review Focus (Top 5 Modos de Fallo)
| # | Riesgo probable | Test / Verificación que lo atrapa |
| :--- | :--- | :--- |
| 1 | | |
| 2 | | |
| 3 | | |
| 4 | | |
| 5 | | |
