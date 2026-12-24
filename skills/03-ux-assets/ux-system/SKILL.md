---
name: ux-system
description: "Usar cuando se necesita diseñar flujos de usuario (estados vacío, carga, error y éxito), trabajar con pantallas o tokens desde Penpot MCP, auditar accesibilidad WCAG 2.2 AA y crear o actualizar docs/02-ux/user-flows.md y docs/02-ux/DESIGN.md."
model: opus
---

# UX System — Flujos, Penpot MCP y Design System Accesible

- **Modelo:** `Claude Opus` (fijado con `model: opus` en el frontmatter).
- **Dependencias:** `Penpot MCP` (opcional: declarado en `.mcp.json` y desactivado por defecto; para usarlo, muévelo de `disabledMcpjsonServers` a `enabledMcpjsonServers` en `.claude/settings.local.json` y reinicia Claude Code). Escritura en `docs/02-ux/user-flows.md`, `docs/02-ux/DESIGN.md` y `docs/02-ux/explorations/`.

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
- **Los 4 estados obligatorios por vista:** Vacío (*first-time user* con CTA claro), Cargando (skeleton con layout estable, sin saltos), Error recuperable (mensaje accionable + reintento) y Datos reales (incluyendo textos largos y desbordes). En vistas estáticas o generadas en build, un estado puede marcarse **`N/A` solo con justificación explícita** y la regla de build equivalente (ej. "sección sin datos no se renderiza; el schema falla el build si faltan campos obligatorios"). Prohibido omitir la fila.
- **Puntos de abandono y micro-copy crítico:** Validaciones inline, confirmaciones de acciones destructivas y feedback tras mutaciones (toast/banner accesible).

- **Mapa de acciones por pantalla:** una fila por cada cosa que el usuario puede hacer (botón, enlace, formulario, gesto, atajo):

  | Pantalla | Acción | Quién la ve | Qué hace y adónde lleva | Si falla | ¿Se puede deshacer? | Historia |
  | :--- | :--- | :--- | :--- | :--- | :--- | :--- |

  Cruza el mapa en ambos sentidos: toda acción que pide una historia tiene pantalla, y toda acción dibujada tiene historia y destino. Lo que no cuadre es una pregunta para el usuario, no algo que inventar. Una acción que no se puede deshacer lleva confirmación o vuelta atrás.

### Paso 2.5: Exploración de direcciones visuales con contenido real (Gate humano)
Antes de fijar tokens, el usuario debe **ver** opciones, no leer descripciones (especialmente si no revisa archivos en el IDE o Penpot no está conectado):
1. Genera `docs/02-ux/explorations/visual-directions.html`: un único archivo HTML autocontenido con **2 a 3 direcciones visuales claramente distintas**, cada una renderizando el mismo fragmento representativo (hero + una sección clave + el componente diferencial del producto) con **contenido real del dominio** (nunca *Lorem Ipsum* ni métricas inventadas: usa marcadores explícitos tipo `NN (valor real en build)`).
   Para el criterio estético (evitar los defaults de diseño generado y elegir con intención paleta, tipografía y layout), sigue el skill `frontend-design`. Si ya hay un `DESIGN.md` aprobado y no se pidió un rediseño, ese documento es el brief y manda.
2. Cada dirección incluye nombre, concepto en una línea, **por qué encaja con el ICP** y **riesgo principal**. Al menos una debe romper deliberadamente el cliché visual del nicho.
3. Ábrelo en el navegador del usuario (`Start-Process` en Windows) y presenta una tabla comparativa con tu recomendación razonada. Se admiten híbridos ("A con el hero de C").
4. **No avances al Paso 3 sin una elección explícita.** Registra en `DESIGN.md` la dirección elegida, la fecha y la ruta de la exploración. El archivo se versiona como evidencia del proceso de diseño.

### Paso 3: Construcción y Auditoría del Design System (`docs/02-ux/DESIGN.md`)
Define (o extrae desde Penpot) el contrato visual estructurado para Tailwind CSS siguiendo [`assets/DESIGN.template.md`](assets/DESIGN.template.md):
1. **Tokens semánticos de color (Light y Dark mode si aplica):** `bg-canvas`, `bg-surface`, `text-primary`, `text-muted`, `border-default`, `accent-primary`, `status-success/warning/danger` (con valores hex exactos y su mapeo a variables CSS).
2. **Tipografía:** Máximo 2 familias (ej. sans de interfaz + mono para datos/código), escala modular con tamaños, pesos e interlineados (`line-height`) exactos.
3. **Espaciado, Grid y Radios:** Escala estricta base **4px** (`4, 8, 12, 16, 24, 32, 48, 64`), ancho máximo de contenedor y breakpoints responsive (`375px` mobile, `768px` tablet, `1280px+` desktop).
4. **Inventario de componentes base:** Botones (variantes + estados `default/hover/focus-visible/disabled/loading`), inputs, modales/drawers, tablas/cards y alertas.

### Paso 3.5: Maquetado en Penpot por épica (Gate humano, `.claude/rules/22-design-first-penpot.md`)
Antes de implementar cualquier épica con vistas nuevas, el usuario debe **ver y aprobar** el maquetado:
1. Con `Penpot MCP` conectado (archivo abierto y **MCP → Connect** activado), valida primero las capacidades (crear tableros, textos, componentes y exportar PNG) y que las fuentes de `DESIGN.md` existan en Penpot (`penpot.fonts`). Si no existen, notifícalo y propón la alternativa más cercana, anotándola.
2. Crea en Penpot los **tokens** de `DESIGN.md` (colores, tipografías, espaciado, radios) y los **componentes** nuevos de la épica con sus estados (default/hover/focus/disabled/loading cuando aplique).
3. Maqueta cada pantalla afectada en **móvil (375), tablet (768) y escritorio (1440)**, sobre la página real (no solo el componente aislado) y con **todos los estados** de `user-flows.md` (vacío, cargando, error recuperable, datos reales, y los límites de la historia). Contenido real, nunca *Lorem Ipsum*.
4. Exporta capturas con `export_shape` y preséntalas al usuario; itera hasta la **aprobación explícita**. Si la documentación se contradice (p. ej. copy de `user-flows.md` vs historia), señálalo y usa la fuente más reciente confirmada por el owner.
5. Con la aprobación, registra el enlace/página de Penpot y la fecha en la historia y en cada tarea de UI, y sincroniza `DESIGN.md` y `user-flows.md` con cualquier token, componente o copy nuevo. Sin este registro, `/ui-builder` no arranca.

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
Verifica que `DESIGN.md` incluya valores hex concretos con su ratio de contraste verificado para pares texto/fondo críticos, escala de espaciado de 4px, la dirección visual elegida por el usuario (Paso 2.5) registrada con fecha y ruta de exploración, y los 4 estados de vista documentados en `user-flows.md` (los `N/A` con justificación). Recomienda continuar con `/web-assets` o `/arch-blueprint`.
