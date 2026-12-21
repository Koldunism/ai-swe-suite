# GitHub Projects: tablero, historias y tareas

Leer solo en el Paso 5 y solo si el usuario quiere seguimiento en GitHub. El Markdown de `docs/04-specs/` sigue siendo la fuente de verdad: las Issues solo llevan estado y enlaces.

## 0. Prerrequisitos
- `gh auth status` con la cuenta dueña del repo y los scopes `repo` y `project` (`gh auth refresh -h github.com -s project`).
- Con varias cuentas de GitHub en la máquina, comprobar que `git` usa la misma (`git credential fill`); si no, en el repo: `git config --local credential.https://github.com.helper '!gh auth git-credential'` (desde Bash: PowerShell 5.1 descarta argumentos `""`).
- PowerShell 5.1 elimina las comillas internas de los argumentos de programas externos: evitar filtros `--jq` con comillas (usar `.[].number` y separar por línea) y cuerpos multilínea por argumento (usar `--body-file`).

## 1. Setup único del tablero (mostrar la lista al usuario y pedir confirmación antes)
```powershell
gh label create "type:story" --repo <owner/repo> --color 0e8a16 --force
gh label create "type:task"  --repo <owner/repo> --color c2e0c6 --force
gh label create "model:opus" --repo <owner/repo> --color 5319e7 --force
gh label create "model:sonnet" --repo <owner/repo> --color d4c5f9 --force
gh label create "p0" --repo <owner/repo> --color b60205 --force
gh label create "p1" --repo <owner/repo> --color fbca04 --force
# una por épica: gh label create "epic:e01" --repo <owner/repo> --color 1d76db --force
gh api repos/<owner/repo>/milestones -f title="<milestone>" -f due_on=<YYYY-MM-DD>T23:59:59Z
gh project create --owner <owner> --title "<proyecto> v1"
gh project link <n> --owner <owner> --repo <owner/repo>
gh project field-create <n> --owner <owner> --name Epic --data-type SINGLE_SELECT --single-select-options "E-01 ...,E-02 ..."
gh project field-create <n> --owner <owner> --name Priority --data-type SINGLE_SELECT --single-select-options "P0,P1"
gh project field-create <n> --owner <owner> --name Model --data-type SINGLE_SELECT --single-select-options "Opus,Sonnet"
gh project field-create <n> --owner <owner> --name Day --data-type SINGLE_SELECT --single-select-options "<día 1>,<día 2>,Post-launch"
```
Status con columna de revisión (reemplaza las opciones por defecto; hacerlo con el tablero vacío). Ejecutar desde Bash o con la consulta en un archivo (`-F query=@q.graphql`) para evitar el problema de comillas de PowerShell 5.1:
```bash
gh api graphql -f query='mutation{updateProjectV2Field(input:{fieldId:"<STATUS_FIELD_ID>",singleSelectOptions:[{name:"Todo",color:GRAY,description:""},{name:"In progress",color:YELLOW,description:""},{name:"In review",color:PURPLE,description:""},{name:"Done",color:GREEN,description:""}]}){projectV2Field{... on ProjectV2SingleSelectField{options{name}}}}}'
```
La vista Board no se crea por API: el usuario la añade en la web ("New view → Board").

## 2. Issues de historias (una por historia, al cerrar `/story-refiner`)
- Título `[E-0x/US-0y] <título en inglés>`; cuerpo con el enlace al spec (`blob/main/docs/04-specs/stories/<archivo>#<ancla>`) y la Definition of Done; etiquetas `type:story`, `epic:*`, `model:*`, `p0|p1`; milestone.
- Agregar al Project y fijar Status=Todo, Epic, Priority, Model, Day (`gh project item-add` + `gh project item-edit --single-select-option-id`).
- Anotar el número en el spec y en el plan: `- **Historia fuente:** ... · Issue #N` (el script de tareas lo lee de ahí).

## 3. Issues de tareas (este skill)
```powershell
& "${CLAUDE_SKILL_DIR}\scripts\sync-github-tasks.ps1" -Help
& "${CLAUDE_SKILL_DIR}\scripts\sync-github-tasks.ps1" -Repo <owner/repo> -DryRun
& "${CLAUDE_SKILL_DIR}\scripts\sync-github-tasks.ps1" -Repo <owner/repo> -ProjectOwner <owner> -ProjectNumber <n> -Milestone "<milestone>"
```
El script es idempotente (reutiliza Issues por prefijo `[<ID>]`, sub-issues y dependencias ya existentes): ante un fallo a medias se vuelve a ejecutar igual.

## 4. Convención de trabajo
- Rama `task/<id-en-minúsculas>-<slug>`, un PR por tarea con `Closes #<issue de la tarea>`; mover la tarjeta a In progress al abrir la rama y a In review al abrir el PR.
- La historia se cierra cuando todas sus sub-issues están en Done y su Definition of Done se cumple.
