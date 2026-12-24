---
name: ui-builder
description: "Usar cuando se construyen páginas o componentes frontend en Next.js App Router y React 19 a partir de una tarea atómica y DESIGN.md: respeta Server Components por defecto, evita fugas de props RSC, implementa estados vacío/carga/error/éxito, accesibilidad WCAG 2.2 AA y verifica la vista en un navegador real (Playwright MCP o Claude in Chrome)."
argument-hint: "[T-XX]"
---

# UI Builder — Next.js App Router, DESIGN.md y Verificación en Navegador

- **Modelo recomendado:** `Claude Sonnet` (vistas estándar sobre `DESIGN.md`) o `Claude Opus` (flujos complejos con estado optimista, formularios multi-paso o alta interactividad). Hereda el modelo de la sesión: ajústalo con `/model` según la etiqueta de la tarea.
- **Dependencias:** `Context7 MCP`, `Penpot MCP` (opcional si el diseño está abierto en Penpot), **Navegador real** vía `Playwright MCP` (servidor `playwright` en `.mcp.json`) o **Claude in Chrome** (`/chrome`) (obligatorio para verificación visual, consola y red).

## Ley de Hierro
**Ninguna vista de UI se declara terminada sin abrirla en un navegador real (Playwright MCP o Claude in Chrome) (desktop y móvil), comprobar cero errores de consola/red y confirmar que ningún dato sensible se filtró en las props de un Client Component.**

## Protocolo de Ejecución

### Paso 1: Contrato visual y datos
1. Lee la tarea atómica (`docs/04-specs/tasks/`), `docs/02-ux/DESIGN.md` y `docs/02-ux/user-flows.md`. Las filas del **mapa de acciones** de tu pantalla son la lista de lo que debe funcionar: ninguna sin implementar, ningún control sin fila. Si el documento no tiene mapa, propón las filas de esta pantalla con `/ux-system` antes de programar.
2. **Compuerta de diseño (`.claude/rules/22-design-first-penpot.md`):** verifica que la tarea tenga el maquetado de Penpot aprobado por el owner (enlace y fecha). Si falta, detente y pide pasar por `/ux-system`. Con el diseño aprobado, consulta el layout/tokens reales con `Penpot MCP` en vez de adivinar proporciones.
3. Usa `codebase-memory-mcp` para reutilizar componentes base existentes (botones, inputs, modales, layouts) en lugar de duplicar JSX.

4. **¿Seguir o frenar?** Antes de escribir código, contrasta la tarea con la historia, el diseño aprobado y los datos reales. **Frena y pregunta** si se contradicen, si falta el diseño o el texto de un estado que el usuario verá, si el backend no entrega un dato que la vista necesita o si hace falta una dependencia o archivos fuera de la tarea. Cita ambas fuentes, di qué implica cada opción y recomienda una. En lo interno y fácil de revertir, decide y menciónalo al cerrar.

### Paso 2: Arquitectura React 19 / Next.js Segura
1. **Server Components por defecto:** Mantén lectura de datos y composición en Server Components. Agrega `'use client'` únicamente en las hojas interactivas mínimas (formularios, filtros, modales, controles de estado).
2. **Barrera anti-fuga RSC:** Antes de pasar datos de un Server Component a un Client Component, mapea explícitamente a un **DTO de vista** con solo los campos públicos necesarios (jamás pasar el objeto `user` u orden completa de Drizzle).
3. **Mutaciones y caché:**
   - Llama a Server Actions o endpoints backend con validación Zod compartida y feedback inmediato (`useActionState` / estado de envío deshabilitando doble clic).
   - Revalida rutas/tags tras mutaciones (`revalidatePath` / `revalidateTag`) y jamás pongas secretos en variables `NEXT_PUBLIC_`.
   - Toda imagen externa requiere host explícito en `next.config.*` (`images.remotePatterns`).

### Paso 3: Fidelidad Visual, Estados Completos y WCAG 2.2 AA
1. **Tokens estrictos:** Usa exclusivamente las variables/clases derivadas de `docs/02-ux/DESIGN.md` (prohibidos colores hex hardcodeados arbitrarios).
2. **Los 4 estados obligatorios en toda vista con datos:**
   - **Vacío:** Mensaje útil + CTA accionable (sin pantalla en blanco).
   - **Cargando:** Skeleton con dimensiones estables (`loading.tsx` o `Suspense`) para mantener CLS = 0.
   - **Error:** `error.tsx` o alerta recuperable con botón de reintento (sin exponer mensajes técnicos internos).
   - **Datos reales:** Manejo limpio de textos largos (`truncate` / `break-words`) y desbordes en móvil.
3. **Accesibilidad y rendimiento:**
   - Un único `<h1>` por vista, `<label htmlFor>` vinculado en cada input, `aria-live="polite"` para mensajes de error/éxito dinámicos y navegación completa con `Tab` / `Enter` / `Escape`.
   - Botones primarios móviles >= `44×44px`, iconos vía `lucide-react`, imágenes con `width`/`height` o `aspect-ratio` explícito y respeto a `prefers-reduced-motion`.
   - Instrumentar los eventos PostHog exactos (`objeto_verbo`) que declare la tarea (sin enviar PII sensible).

### Paso 4: Verificación Determinista + Navegador Real
1. Ejecuta en PowerShell:
   ```powershell
   pnpm typecheck
   pnpm lint
   pnpm test <componente-si-aplica>
   ```
2. Abre la ruta real en `http://localhost:3000/...` en el navegador (Playwright MCP: `browser_navigate`, `browser_resize`, `browser_snapshot`, `browser_console_messages`, `browser_network_requests`; o Claude in Chrome):
   - Inspecciona en viewport **Desktop (1440px)** y **Mobile (375px)** verificando que no haya scroll horizontal roto ni texto solapado.
   - Recorre el flujo interactivo principal (incluyendo validación de error).
   - Confirma **0 errores en consola del navegador** (incluidos *hydration mismatches*) y **0 peticiones 4xx/5xx inesperadas** en red.

### Paso 5: Lo que esta verificación no ve
Declara lo que aplica a la vista y no comprobaste, con el motivo y cómo hacerlo: otros navegadores (Safari/iOS), teclado virtual y táctil reales, lector de pantalla, red lenta, datos largos o muy numerosos, sesión caducada a mitad del flujo. Si puedes comprobarlo ahora con poco esfuerzo, hazlo en lugar de declararlo.

## Tabla Anti-Racionalización

| Excusa común | Realidad / Regla obligatoria |
| :--- | :--- |
| "Pongo `'use client'` arriba de toda la página para evitar problemas con hooks." | Infla el bundle JS, empeora LCP y rompe el modelo RSC. Baja `'use client'` solo al componente hoja interactivo. |
| "Paso el objeto `user` directo al `<ProfileCard />`, total solo renderizo `user.name`." | Next.js serializa **todas** las propiedades del objeto en el payload RSC visible en el navegador. Mapea siempre a un DTO `{ id, name, avatarUrl }`. |
| "Compiló en `tsc`, seguro se ve bien en el navegador." | Los errores de hidratación, contrastes rotos, overflow en 375px y fallos de red solo aparecen al ejecutar la vista real. Verifica en el navegador real. |

## Stop Conditions
- **Éxito:** `pnpm typecheck`, `pnpm lint`, tests de componente y recorrido en navegador real (375px y 1440px) sin errores de consola ni hidratación.
- **Fallo de servidor local:** Si el dev server no está levantado o faltan variables de entorno locales, informar al usuario qué falta o levantar `pnpm dev` si está permitido en el repo; no inventar resultados visuales sin haber cargado la página.

## Verification-Before-Completion Gate
Reporta: (1) comandos deterministas en `exit code 0`, (2) rutas verificadas en navegador real en 375px y 1440px con estado de consola/red, (3) confirmación explícita de DTO limpio hacia Client Components, y (4) el apartado **Sin comprobar** del Paso 5 (o por qué está vacío).
