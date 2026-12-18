# Protocolo de Auditoría de Consistencia Cruzada (Estilo spec-kit)

Ejecutar esta matriz antes de dar por cerrado `system-design.md`. Clasificar cada hallazgo como `[CRÍTICO]` (bloquea implementación) o `[ADVERTENCIA]`.

## Matriz de 6 Cruces Obligatorios

1. **PRD ↔ Arquitectura (Cobertura funcional):**
   - ¿Todas las épicas P0 del `PRD.md` tienen módulos, entidades y endpoints/Server Actions asignados en `system-design.md`?
   - ¿Existe algún componente técnico en `system-design.md` que NO responda a ningún requisito del PRD (sobre-ingeniería)?
2. **PRD ↔ Analítica (PostHog):**
   - ¿Cada evento `objeto_verbo` del `PRD.md` tiene definido en qué capa se dispara (cliente vs servidor) y sin PII sensible?
3. **UX (`user-flows.md` / `DESIGN.md`) ↔ Arquitectura:**
   - ¿Cada pantalla y acción de usuario tiene una fuente de datos o mutación correspondiente?
   - ¿Los estados de carga, error y paginación diseñados en UX están soportados por los contratos API/DTO?
4. **Roles RBAC ↔ Seguridad:**
   - ¿Cada mutación y lectura privada declara explícitamente la regla de propiedad del recurso (anti-IDOR) y el código de rechazo (`401`/`403`/`404`)?
5. **Requisitos No Funcionales ↔ Infraestructura `$0`:**
   - ¿Los endpoints en Cloudflare Workers respetan el presupuesto de CPU (`<= 10 ms` en Free) delegando trabajo lento a operaciones I/O asíncronas o backend aparte?
   - ¿La configuración de Neon contempla `DATABASE_URL` (`-pooler`) y `DIRECT_URL`?
   - ¿El volumen estimado de emails Auth cabe en Resend Free (100/día, 3,000/mes) con rate limiting?
6. **Contratos Compartidos ↔ Nombres:**
   - ¿Las entidades se llaman igual en `PRD.md`, `stories/`, `system-design.md` y esquemas de DB (lenguaje ubicuo)?
