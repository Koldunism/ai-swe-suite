# DESIGN.md — Contrato Visual de {{PROJECT_NAME}}

- **Fuente Penpot:** [URL o "Design-Spec First"]
- **Estándar de accesibilidad:** WCAG 2.2 AA obligatorio

## 1. Tokens Semánticos de Color (Verificados WCAG 2.2 AA)
| Token CSS / Tailwind | Light (Hex) | Dark (Hex) | Uso | Contraste verificado |
| :--- | :--- | :--- | :--- | :--- |
| `--bg-canvas` | `#FFFFFF` | `#0B0F19` | Fondo principal | Base |
| `--bg-surface` | `#F8FAFC` | `#111827` | Cards / paneles | Base |
| `--text-primary` | `#0F172A` | `#F8FAFC` | Texto principal | > 15:1 |
| `--text-muted` | `#475569` | `#94A3B8` | Texto secundario | >= 4.5:1 |
| `--border-default` | `#CBD5E1` | `#334155` | Bordes e inputs | >= 3:1 |
| `--accent-primary` | `#...` | `#...` | CTA primario | >= 4.5:1 con texto CTA |
| `--status-danger` | `#DC2626` | `#F87171` | Errores / destructivo | >= 4.5:1 |

## 2. Tipografía y Escala
- **Fuente UI:** [Ej. Inter / Geist Sans]
- **Fuente Mono:** [Ej. JetBrains Mono]
- **Escala:** `h1` (30–36px, 1 por vista), `h2` (22–24px), `body` (16px, line-height 1.5), `small` (14px).

## 3. Espaciado, Radios y Breakpoints
- **Unidad base:** 4px (`4, 8, 12, 16, 24, 32, 48, 64`).
- **Radios:** `sm: 6px` (inputs/badges), `md: 8px` (botones), `lg: 12px` (cards/modales).
- **Breakpoints:** Mobile `375px` | Tablet `768px` | Desktop `1280px` (max-width `1200px`).

## 4. Reglas de Componentes e Interacción
- **Foco teclado:** Anillo `2px solid var(--accent-primary)` con `outline-offset: 2px` (`focus-visible`).
- **Área táctil móvil:** Mínimo `44×44px` en acciones primarias (`>= 24×24px` mínimo absoluto WCAG 2.2).
- **Iconos UI:** `lucide-react` con `strokeWidth={1.75}`.
- **Motion:** Respetar `prefers-reduced-motion: reduce`.
