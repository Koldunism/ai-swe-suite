---
name: web-assets
description: "Usar cuando se necesitan generar o preparar assets visuales para el frontend web respetando DESIGN.md y licencias comerciales a $0: SVG escritos directamente por Claude, ilustraciones raster generadas externamente y optimizadas, vectorización PNG→SVG con VTracer CLI, iconos UI con Lucide y motion/demos con CSS o Remotion, cumpliendo Core Web Vitals."
model: sonnet
---

# Web Assets — Pipeline Visual $0 Comercial y Core Web Vitals

- **Modelo:** `Claude Sonnet` (fijado con `model: sonnet` en el frontmatter).
- **Dependencias:** **SVG escrito directamente por Claude** (logos, isotipos e ilustraciones flat/geométricas), **generador de imágenes externo con licencia comercial** para raster rico (Claude no genera imágenes raster: redacta el prompt exacto y el usuario lo ejecuta, p. ej. en la app Gemini de su plan Google AI), **`vtracer` CLI** (local en Windows para PNG → SVG), **`lucide-react`** (`pnpm`), opcionalmente `svgo` vía `npx` y **Remotion** para videos programáticos.
- **Restricción legal ($0 comercial):** PROHIBIDO usar planes gratuitos de servicios que prohíban uso comercial o publiquen tus diseños (ej. Recraft Free).

## Ley de Hierro
**Cada tipo de asset usa su herramienta determinista o generativa correcta y cumple Core Web Vitals (LCP/CLS) antes de entrar al repositorio.** Prohibido generar iconos UI con IA, prohibido subir PNGs gigantes sin optimizar y prohibido omitir dimensiones explícitas.

## Protocolo de Ejecución

### Paso 1: Leer `docs/02-ux/DESIGN.md`
Extraer la paleta hex exacta, estilo visual (ej. flat editorial, geométrico limpio, 3D sutil), tema (light/dark) y proporción necesaria. Si `DESIGN.md` no existe, solicitar paleta base y estilo antes de generar nada.

### Paso 2: Árbol de Decisión Estricto por Tipo de Asset

1. **Iconos de interfaz estándar (flechas, menú, checks, usuarios, alertas):**
   - **Herramienta:** `lucide-react` (o Iconify) instalado vía `pnpm`.
   - **Regla:** NUNCA generar con IA. Mantener grosor de trazo (`strokeWidth`) uniforme en toda la app (ej. `1.75` o `2`).
2. **Ilustraciones, *Hero graphics*, *Empty states*, badges y PNG con fondo transparente:**
   - **Herramienta:** SVG escrito directamente por Claude cuando el estilo es flat/geométrico (preferido: vectorial, liviano y editable). Si se necesita raster rico, Claude redacta el prompt completo y el usuario lo genera en su herramienta externa con licencia comercial y deja el archivo en `assets-src/`; Claude lo optimiza e integra.
   - **Regla de prompt:** Incluir los códigos hex exactos de `DESIGN.md`, especificar explícitamente **fondo transparente** cuando el gráfico deba convivir con fondos dinámicos/dark mode, evitar texto pequeño ilegible dentro de la imagen y describir composición limpia acorde al ICP.
   - Guardar el original en `assets-src/` (opcional) y el optimizado en `apps/web/public/images/` (o `public/images/` en Perfil MVP).
3. **Logos, isotipos y gráficos vectoriales SVG ($0 comercial):**
   - **Flujo en 3 pasos:**
     1. Escribir el SVG directamente (formas simples, paleta de `DESIGN.md`, `viewBox` explícito). Solo si el usuario aporta un PNG base de alto contraste (sin gradientes complejos ni ruido, fondo plano/transparente) se vectoriza con los pasos 2 y 3.
     2. Vectorizar localmente en PowerShell usando `vtracer`:
        ```powershell
        vtracer --input ".\assets-src\logo-raw.png" --output ".\public\brand\logo.svg" --colormode color --hierarchical stacked --mode spline
        ```
     3. Optimizar y sanear el SVG con `svgo`:
        ```powershell
        cmd /c npx -y svgo ".\public\brand\logo.svg" -o ".\public\brand\logo.svg"
        ```
   - **Auditoría de seguridad SVG obligatoria:** Inspeccionar el `.svg` final y confirmar que tiene `viewBox` válido, sin `<script>`, sin manejadores `on*=` y sin `<foreignObject>`.
4. **Micro-animaciones UI y Videos / Demos de producto:**
   - **Micro-interacciones UI:** CSS transitions o `motion` (Framer Motion), respetando siempre `@media (prefers-reduced-motion: reduce)`.
   - **Videos demo / promos de landing:** **Remotion** (React determinista, gratis para proyectos individuales) o clips cortos generados externamente por el usuario con una herramienta de video con licencia comercial comprimidos en MP4/WebM sin autoplay con sonido.

### Paso 3: Compuerta de Rendimiento Web (Core Web Vitals)
Antes de integrar cualquier asset en Next.js:
- Convertir imágenes raster finales a **WebP o AVIF** (o servir vía `next/image` con dimensiones explícitas).
- Peso objetivo: iconos/SVGs `< 15 KB`, ilustraciones `< 120 KB`, hero banners `< 250 KB`.
- Todo `<Image>` / `<img>` declara `width` + `height` (o `fill` dentro de contenedor con `aspect-ratio`) para garantizar **CLS = 0**.
- La imagen principal *above the fold* lleva `priority` (Next.js) para proteger **LCP**.
- Toda imagen informativa lleva `alt` descriptivo en el idioma del producto; toda imagen puramente decorativa lleva `alt=""` y `aria-hidden="true"`.
- Generar favicon completo (`icon.svg` / `apple-icon.png` / `opengraph-image.png`) cuando se esté preparando el lanzamiento.

## Tabla Anti-Racionalización

| Excusa común | Realidad / Regla obligatoria |
| :--- | :--- |
| "Genero 12 iconos personalizados con IA para que se vean únicos." | Los iconos IA tienen grosores y ópticas inconsistentes que abaratan la UI. Usa `lucide-react` para UI y reserva el SVG a medida o la generación raster externa para ilustraciones/héroes. |
| "Dejo el PNG de 2.4 MB directo en `public/`, luego lo optimizamos." | Destruye el LCP y consume ancho de banda innecesario. Optimizar a WebP/AVIF y dimensionar ahora. |
| "No tengo `vtracer` instalado, pego el PNG gigante como logo en el navbar." | Si falta `vtracer`, informar comando de instalación o construir un SVG geométrico limpio a mano/código; nunca usar un PNG pesado sin escalar como logo vectorial. |

## Stop Conditions
- **Éxito:** Todos los assets solicitados creados en las rutas correctas, optimizados, saneados (en caso de SVG), coherentes con `DESIGN.md` y listos para importar en React/Next.js.
- **Fallo terminal:** Si `vtracer` no está en el `PATH` de Windows, no reintentar; entregar el PNG base limpio e indicar el comando exacto de instalación o alternativa en código SVG.

## Verification-Before-Completion Gate
Ejecuta un chequeo en PowerShell listando archivos creados y sus tamaños (`Get-ChildItem ... | Select-Object Name, Length`) verificando: (1) pesos dentro de presupuesto, (2) SVGs sin `<script>` ni `foreignObject`, (3) `alt` definido y (4) cumplimiento de paleta de `DESIGN.md`.
