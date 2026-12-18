---
name: ux-system
description: "Usar cuando se necesita diseñar flujos de usuario (estados vacío, carga, error y éxito), trabajar con pantallas o tokens desde Penpot MCP, auditar accesibilidad WCAG 2.2 AA y crear o actualizar docs/02-ux/user-flows.md y docs/02-ux/DESIGN.md."
model: opus
---

# UX System — Flujos, Penpot MCP y Design System Accesible

- **Modelo:** `Claude Opus` (fijado con `model: opus` en el frontmatter).
- **Dependencias:** `Penpot MCP` (opcional: declarado en `.mcp.json` y desactivado por defecto; para usarlo, muévelo de `disabledMcpjsonServers` a `enabledMcpjsonServers` en `.claude/settings.local.json` y reinicia Claude Code). Escritura en `docs/02-ux/user-flows.md` y `docs/02-ux/DESIGN.md`.

## Ley de Hierro
**Ninguna decisión visual queda en capturas sueltas ni en valores hardcodeados, y ningún diseño pasa sin cumplir WCAG 2.2 AA.** Todo color, tipografía, espaciado y estado de interacción debe quedar formalizado como tokens semánticos en `docs/02-ux/DESIGN.md` antes de construir UI.

## Protocolo de Ejecución

### Paso 1: Verificación de contexto y conexión Penpot MCP
1. Lee `docs/01-discovery/PRD.md` (y las historias relevantes si existen).
2. Comprueba si el usuario tiene un archivo en **Penpot**:
   - Si **Penpot MCP** está activo, inspecciona primero con `high_level_overview` y revisa tokens/componentes existentes antes de crear o modificar nada.
   - Si Penpot no está conectado todavía, trabaja en modo *Design-Spec First* definiendo `user-flows.md` y `DESIGN.md` con tokens listos para importar o replicar en Penpot y Tailwind.

### Paso 2: Mapeo completo de Flujos de Usuario (`docs/02-ux/user-flows.md`)
Documenta con diagramas Mermaid cada flujo principal del MVP cubriendo obligatoriamente:
- **Punto de entrada y objetivo del usuario.**
- **Camino feliz** paso a paso (máxima fricción reducida).
- **Los 4 estados obligatorios por vista:** Vacío (*first-time user* con CTA claro), Cargando (skeleton con layout estable, sin saltos), Error recuperable (mensaje accionable + reintento) y Datos reales (incluyendo textos largos y desbordes).
- **Puntos de abandono y micro-copy crítico:** Validaciones inline, confirmaciones de acciones destructivas y feedback tras mutaciones (toast/banner accesible).

### Paso 3: Construcción y Auditoría del Design System (`docs/02-ux/DESIGN.md`)
Define (o extrae desde Penpot) el contrato visual estructurado para Tailwind CSS siguiendo [`assets/DESIGN.template.md`](assets/DESIGN.template.md):
1. **Tokens semánticos de color (Light y Dark mode si aplica):** `bg-canvas`, `bg-surface`, `text-primary`, `text-muted`, `border-default`, `accent-primary`, `status-success/warning/danger` (con valores hex exactos y su mapeo a variables CSS).
2. **Tipografía:** Máximo 2 familias (ej. sans de interfaz + mono para datos/código), escala modular con tamaños, pesos e interlineados (`line-height`) exactos.
3. **Espaciado, Grid y Radios:** Escala estricta base **4px** (`4, 8, 12, 16, 24, 32, 48, 64`), ancho máximo de contenedor y breakpoints responsive (`375px` mobile, `768px` tablet, `1280px+` desktop).
4. **Inventario de componentes base:** Botones (variantes + estados `default/hover/focus-visible/disabled/loading`), inputs, modales/drawers, tablas/cards y alertas.

### Paso 4: Compuertas Duras WCAG 2.2 AA + Rúbrica Visual de 7 Ejes
Audita todos los tokens y diseños (inspirado en `penpot-ai-kit`):
- **Compuertas WCAG 2.2 AA (bloqueantes):**
  - Contraste de color **>= 4.5:1** para texto normal (`< 24px` regular o `< 18.67px` bold).
  - Contraste **>= 3:1** para texto grande, bordes de inputs, iconos informativos y estados de foco.
  - Área interactiva mínima **24×24 px** (y **44×44 px** en botones primarios móviles).
  - Un único `<h1>` por pantalla, jerarquía de headings sin saltos y anillo de foco visible (`focus-visible`) en todo control navegable por teclado.
- **Rúbrica de 7 Ejes (puntuar 1–5 y corregir cualquier eje < 4):**
  1. Jerarquía visual (el ojo encuentra el CTA principal en < 2s).
  2. Composición y alineación (sin saturación ni elementos huérfanos).
  3. Tipografía (legibilidad y contraste de pesos).
  4. Color (paleta sobria, semántica consistente, cero colores aleatorios).
  5. Espaciado (respiro consistente en múltiplos de 4px).
  6. Contenido realista (**prohibido *Lorem Ipsum***; usar micro-copy real del dominio).
  7. Identidad visual coherente con el ICP del producto.

## Tabla Anti-Racionalización

| Excusa común | Realidad / Regla obligatoria |
| :--- | :--- |
| "El gris claro sobre blanco se ve más minimalista aunque dé 3.2:1." | Falla WCAG 2.2 AA. Oscurecer el token hasta alcanzar >= 4.5:1 sin excepciones. |
| "Los estados vacíos y de error los improvisamos en el código." | Un solo dev suele olvidar esos estados al codificar y la app se siente amateur o rota en producción. Definirlos en `user-flows.md`. |
| "Uso Lorem Ipsum para llenar la tabla de ejemplo rápido." | El *Lorem Ipsum* oculta problemas reales de truncamiento, etiquetas largas y tono de voz. Usar copy real del dominio. |

## Stop Conditions
- **Éxito:** `docs/02-ux/user-flows.md` y `docs/02-ux/DESIGN.md` creados/actualizados, pasando todas las compuertas WCAG 2.2 AA y con >= 4/5 en los 7 ejes.
- **Fallo transitorio (Penpot MCP):** Si el servidor MCP de Penpot no responde o no hay archivo abierto en Penpot, notificar al usuario qué pestaña/plugin abrir en lugar de reintentar en bucle; ofrecer continuar en modo *Design-Spec First*.

## Verification-Before-Completion Gate
Verifica que `DESIGN.md` incluya valores hex concretos con su ratio de contraste verificado para pares texto/fondo críticos, escala de espaciado de 4px y los 4 estados de vista documentados en `user-flows.md`. Recomienda continuar con `/web-assets` o `/arch-blueprint`.
