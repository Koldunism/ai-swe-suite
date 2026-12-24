# Historias de Usuario — Épica {{EPIC_ID}}: {{EPIC_NAME}}

- **PRD de referencia:** `docs/01-discovery/PRD.md`
- **Estado:** Borrador | Ready for Engineering

---

## US-01: [Título conciso]
**Como** [rol] **quiero** [acción] **para** [beneficio medible].

### Criterios de Aceptación (Given-When-Then)
1. **CA-1 — Happy Path:**
   - **Given** ...
   - **When** ...
   - **Then** ... (HTTP `200`/`201`, estado final exacto)
2. **CA-2 — Caso de fallo / validación:**
   - **Given** ...
   - **When** ...
   - **Then** ... (HTTP `400`/`422`, mensaje exacto al usuario)
3. **CA-3 — Caso de autorización (Anti-IDOR):**
   - **Given** usuario B autenticado intentando acceder/mutar recurso de usuario A
   - **When** ...
   - **Then** HTTP `403` o `404` sin filtrar existencia del recurso

### Checklist Obligatorio de 6 Bordes
1. **B1 — Autorización y Propiedad:** [Regla exacta]
2. **B2 — Validación y Límites:** [Tipos, largos, formatos, tamaño máximo]
3. **B3 — Estados de UI:** Vacío: [...] | Cargando: [...] | Error: [...] | Éxito: [...]
4. **B4 — Concurrencia e Idempotencia:** [Doble clic / reintentos / clave única]
5. **B5 — Datos y Borrado:** [Soft/Hard delete, cascada]
6. **B6 — Telemetría PostHog:** Evento `objeto_verbo` + propiedades `{ ... }`
