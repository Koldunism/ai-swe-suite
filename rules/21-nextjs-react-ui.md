---
trigger: glob
globs: "apps/web/**/*.ts, apps/web/**/*.tsx, src/app/**/*.ts, src/app/**/*.tsx, src/components/**/*.ts, src/components/**/*.tsx"
description: Estándares de Next.js App Router, React 19, seguridad de Server Components y DESIGN.md
---

# Reglas de Frontend Next.js + React + UI

1. **Server Components por defecto:** Mantén componentes en el servidor; agrega `'use client'` solo en los nodos hoja que requieran estado interactivo, eventos del navegador o hooks de cliente.
2. **Prevención de fugas de datos RSC:** Nunca pases un registro crudo de base de datos como prop a un Client Component (se serializa en el HTML). Mapea siempre a un DTO de vista explícito con los campos mínimos necesarios.
3. **Seguridad en Server Actions y Middleware:**
   - Trata cada Server Action (`'use server'`) como un endpoint `POST` público: valida sesión, propiedad del recurso (anti-IDOR) y esquema Zod al inicio de la función.
   - Usa `middleware.ts` únicamente para redirecciones optimistas de UX; toda autorización real ocurre en el DAL / caso de uso.
   - Jamás expongas secretos en variables `NEXT_PUBLIC_`. Configura `images.remotePatterns` con hosts explícitos.
4. **Fidelidad a `DESIGN.md` y Accesibilidad WCAG 2.2 AA:**
   - Usa exclusivamente tokens semánticos de `docs/02-ux/DESIGN.md` y Tailwind; prohibido hardcodear colores hex aleatorios.
   - Contraste mínimo 4.5:1 (texto normal) y 3:1 (UI/texto grande), foco visible por teclado, un solo `<h1>` por vista y objetivos táctiles >= 44x44px en acciones primarias móviles.
   - Toda vista de datos implementa los 4 estados: vacío, cargando (skeleton), error recuperable y datos reales.
5. **Rendimiento y Assets:** Usa `lucide-react` para iconos UI, WebP/AVIF con `width`/`height` o `aspect-ratio` explícitos (CLS = 0), `priority` en la imagen hero (LCP) y respeta `prefers-reduced-motion`.
