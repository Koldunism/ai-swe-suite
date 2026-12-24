# Inventario de puertas de entrada

Una **puerta** es todo punto por el que alguien o algo externo ejecuta código o lee datos del sistema. Una protección ausente no aparece en un diff ni en un escáner: solo se ve al recorrer la lista completa.

## 1. Listarlas todas

Ejecuta los patrones que correspondan al stack (`git grep` funciona igual en PowerShell y Bash; con `--untracked` incluye archivos nuevos):

```powershell
# Next.js: Route Handlers (incluye reexportaciones como `export { GET, POST }`), pages/api y proxy/middleware
git -c core.quotepath=off ls-files --cached --others --exclude-standard | Select-String '(^|/)(route|middleware|proxy)\.(ts|tsx|js|mjs)$|(^|/)pages/api/'
# Server Actions: cada función exportada de estos archivos es una puerta, no el archivo
git grep --untracked -nE '^\s*.use server.'
# NestJS: HTTP, mensajes, WebSocket y tareas programadas
git grep --untracked -nE '@(Get|Post|Put|Patch|Delete|Head|Options|All|Sse|MessagePattern|EventPattern|OnEvent|SubscribeMessage|Cron|Interval|Timeout)\('
# Páginas que leen datos privados o por identificador
git -c core.quotepath=off ls-files --cached --others --exclude-standard | Select-String '(^|/)app/(.*/)?page\.(tsx|ts|jsx|js|mdx)$'
# Tareas programadas, rewrites y disparadores fuera del código
git grep --untracked -nE 'crons|rewrites|schedule:|repository_dispatch|pull_request_target' -- '*.json' '*.jsonc' '*.toml' '*.yml' '*.yaml' ':(glob)**/next.config.*'
```

Los patrones no conocen todo: añade a mano lo que el proyecto use (tRPC, GraphQL, colas, webhooks del catch-all de Auth, scripts con acceso a producción). Descarta páginas que no leen datos privados indicando cuántas y por qué.

## 2. Una fila por puerta

| Puerta | Quién puede entrar | Dónde se comprueba la identidad | Dónde se comprueba la propiedad | Validación | Límite de uso | Resultado |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| `POST /api/x` (`archivo:línea`) | Usuario con sesión | `archivo:línea` | `archivo:línea` | `archivo:línea` | `archivo:línea` / No necesita | Protegida / **Abierta** / Pública a propósito / Sin revisar |

- **Sigue la llamada hasta el código que rechaza.** Un nombre (`requireUser`, `safeAction`), un comentario o el middleware no son evidencia: cita la línea donde se corta el paso.
- **Compara puertas hermanas.** Si cuatro de cinco comprueban la propiedad, la quinta es sospechosa.
- **Identidad y propiedad son dos preguntas.** Tener sesión no autoriza a leer el recurso de otra persona. El filtro por propietario debe estar en la consulta o antes de devolver el dato.
- **Los datos del cliente no son identidad:** `userId`, `role` o `tenantId` recibidos en body, query o cabeceras no prueban nada.
- **Pública a propósito** exige una razón (historia, ADR o naturaleza de la página) y, si cada llamada cuesta dinero o envía algo (LLM, email, SMS), un límite de uso aplicado en el servidor.
- **Webhooks y cron:** la identidad es la firma o el secreto, comprobado antes de actuar y con rechazo si la variable falta.

## 3. Cuadrar la cuenta

Escribe `puertas encontradas = filas de la tabla + descartadas`. Si no cuadra o alguna queda **Sin revisar**, dilo: la capa no está aprobada.
