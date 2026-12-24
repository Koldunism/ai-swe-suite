---
name: open-pr
description: "Usar cuando una rama está lista para revisión y hay que preparar o abrir su Pull Request en GitHub: comprueba rama, base, cuenta y aprobaciones vigentes, lee el diff completo buscando restos y datos privados, redacta título y descripción solo con evidencia real, y tras confirmación del usuario hace push, abre el PR y revisa el CI. Nunca hace merge."
argument-hint: "[rama base] [borrador]"
---

# Open PR — Del trabajo terminado a un PR revisable

- **Modelo:** hereda el de la sesión; `Claude Sonnet` basta.
- **Dependencias:** `git`, `gh` autenticado.
- **Alcance solicitado:** `$ARGUMENTS` (vacío: rama actual contra la rama por defecto del remoto).

## Ley de Hierro
**Nada sale de la máquina sin que el usuario haya visto el título, la descripción y los commits exactos, y nada se afirma en la descripción que no se haya ejecutado.** Este skill no corrige código, no reescribe historial, no fuerza push y no hace merge.

## Protocolo de Ejecución

### Paso 1: ¿Es la rama, la base y la cuenta correctas?
```powershell
git status --short --branch
git fetch origin
git log --format="%h %an <%ae> %s" origin/<base>..HEAD
git merge-tree --write-tree origin/<base> HEAD
gh repo view --json nameWithOwner,visibility,defaultBranchRef
gh api user --jq .login
gh pr list --head <rama> --state all
```
Detente y explica si: estás en la rama por defecto, hay cambios sin commitear, no hay commits, `merge-tree` anuncia conflictos, ya existe un PR para la rama, la cuenta activa no es la esperada para ese repositorio o el autor de algún commit usa otra identidad.

### Paso 2: Aprobaciones vigentes
```powershell
node "${CLAUDE_SKILL_DIR}/../qa-verifier/scripts/approvals.mjs" check qa audit
```
Añade `security` si el diff toca autenticación, permisos, puertas de entrada, dependencias, CI o infraestructura. Si falta alguna, no la des por buena: propone ejecutarla o abrir el PR **como borrador** indicando qué falta. Si una compuerta no aplica (por ejemplo, un cambio solo de documentación), di por qué.

### Paso 3: Leer el diff completo
Lee todo `git diff origin/<base>...HEAD`, no solo el último commit, y busca:
- archivos ajenos al objetivo, generados o temporales;
- restos: `console.log`, `.only`, `TODO` nuevos, código comentado;
- secretos, `.env`, rutas personales, correos y datos de personas;
- si el repositorio es público: nombres de clientes o empresas, enlaces internos y fallos de seguridad aún explotables, también en los **mensajes de commit**.

Si el PR mezcla objetivos o supera unas 400 líneas escritas a mano, propone cómo dividirlo; decide el usuario.

### Paso 4: Redactar
Si existe `.github/pull_request_template.md`, úsala. Si no, escribe la descripción en el idioma del repositorio con lo que aplique:

```markdown
## Qué cambia y por qué
[Resultado para quien usa el producto. 2 a 5 líneas o viñetas]

## Cómo revisarlo
[Por dónde empezar y qué decisión merece más atención]

## Comprobado
[Comando o prueba → resultado, solo lo ejecutado sobre este código]

## Sin comprobar
[Qué, por qué y cómo hacerlo. "Nada" exige motivo]

## Despliegue y vuelta atrás
[Migraciones, variables nuevas y cómo revertir. Omitir si no aplica]

Closes #[issue]
```
Título en formato Conventional Commits, con el resultado y no la tarea interna.

### Paso 5: Confirmar y publicar
Muestra repositorio, visibilidad, rama → base, commits, título y descripción completos, y avisa de que en un repositorio público queda visible para cualquiera. **Espera un sí explícito**, salvo que el usuario ya lo haya dado viendo ese mismo contenido. Después:
```powershell
git push -u origin <rama>
gh pr create --base <base> --head <rama> --title "<título>" --body-file "<archivo temporal fuera del repo>"
```
Añade `--draft` si falta alguna aprobación.

### Paso 6: Comprobar el CI
```powershell
gh pr checks <número>
```
Sigue los checks hasta que terminen y entrega el enlace con su estado real. Si alguno falla, muestra el error y deriva a `/systematic-debug`. Si el repositorio no tiene checks, dilo.

## Tabla Anti-Racionalización

| Excusa común | Realidad / Regla obligatoria |
| :--- | :--- |
| "Los tests pasaron hace un rato, lo pongo como comprobado." | Solo cuenta lo ejecutado sobre este código. `approvals.mjs` lo dice. |
| "Es una rama, si algo sobra lo quito luego." | En un repositorio público, lo subido puede quedar copiado aunque lo borres. |
| "El CI está en verde, hago el merge y listo." | El merge lo decide una persona. |

## Stop Conditions
- **Éxito:** PR abierto, enlace entregado y estado del CI comprobado.
- **Sin confirmación:** entrega título y descripción listos, sin push.
- **Push rechazado:** no uses `--force` ni `--no-verify`; muestra el motivo.

## Verification-Before-Completion Gate
Confirma con `gh pr view <número> --json url,state,isDraft,headRefOid` que el PR existe y que su commit coincide con `git rev-parse HEAD`.
