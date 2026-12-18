# PRD — {{PROJECT_NAME}} (v1 MVP)

- **Fecha:** YYYY-MM-DD
- **Fuente:** `idea-brief.md` + `market-research.md`
- **Presupuesto inicial de infraestructura:** $0/mes adicional sobre la suscripción de Claude (Cloudflare + Neon + Resend + PostHog Free)

## 1. Objetivo de la v1
[Qué hipótesis de negocio valida esta versión dentro del apetito definido]

## 2. Roles y Permisos Mínimos (RBAC)
| Rol | Puede hacer | No puede hacer |
| :--- | :--- | :--- |
| `anonymous` | | |
| `user` | | |

## 3. Alcance MVP — Épicas Priorizadas
| ID | Épica | Prioridad | Trazabilidad (Dolor / Brecha) |
| :--- | :--- | :--- | :--- |
| E-01 | | P0 | |
| E-02 | | P0 | |
| E-03 | | P1 | |

## 4. Fuera de Alcance (Post-MVP / No-gos)
- [Feature excluida 1]
- [Feature excluida 2]

## 5. Métricas y Taxonomía de Eventos (PostHog)
- **North Star:** [Métrica principal]
- **Guardrails:** [Ej. Error rate < 1%, LCP < 2.5s]

| Evento (`objeto_verbo`) | Cuándo se dispara | Propiedades mínimas (sin PII) |
| :--- | :--- | :--- |
| `account_created` | | `method` |
| | | |

## 6. Requisitos No Funcionales (Medibles)
- **Rendimiento:** LCP < 2.5s, CLS = 0, p95 API < 300ms.
- **Seguridad:** Better Auth en Neon, validación Zod, chequeo anti-IDOR en DAL/casos de uso.
- **Privacidad:** [Ej. GDPR básico: consentimiento PostHog + borrado de cuenta].

## 7. Criterios de Lanzamiento (*Definition of Launch*)
- [ ] Todas las épicas P0 con tests en verde y auditadas por `/code-auditor` y `/sec-shield`.
- [ ] Despliegue verificado en producción con PostHog recibiendo eventos y errores.
