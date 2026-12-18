#Requires -Version 5.1
[CmdletBinding()]
param(
    [string]$ProjectRoot = (Get-Location).Path,
    [string]$Title = "Sesion en curso",
    [switch]$Help
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

if ($Help) {
    Write-Host @"
Uso: create-handoff.ps1 [-ProjectRoot <ruta>] [-Title <titulo>] [-Help]

Genera docs/HANDOFF.md con metadata Git real (rama, SHA, ultimos commits y archivos modificados).
Si docs/HANDOFF.md ya existe, lo archiva en docs/handoffs/ y enlaza el campo Continues-From.
"@
    exit 0
}

$Root = [System.IO.Path]::GetFullPath($ProjectRoot)
$DocsDir = Join-Path $Root "docs"
$ArchiveDir = Join-Path $DocsDir "handoffs"
$HandoffPath = Join-Path $DocsDir "HANDOFF.md"
$NowIso = (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ")
$Stamp = Get-Date -Format "yyyyMMdd-HHmmss"

New-Item -ItemType Directory -Path $DocsDir -Force | Out-Null

# Archivar handoff anterior si existe para mantener cadena historica
$ContinuesFrom = "Ninguno (inicio de hilo)"
if (Test-Path $HandoffPath) {
    New-Item -ItemType Directory -Path $ArchiveDir -Force | Out-Null
    $ArchiveName = "HANDOFF-$Stamp.md"
    $ArchivePath = Join-Path $ArchiveDir $ArchiveName
    Copy-Item -Path $HandoffPath -Destination $ArchivePath -Force
    $ContinuesFrom = "docs/handoffs/$ArchiveName"
    Write-Host "[archivo] Handoff previo guardado en $ContinuesFrom" -ForegroundColor DarkGray
}

# Recolectar metadata Git sin fallar si aun no se inicializo git
$Branch = "sin-git"
$HeadSha = "sin-commit"
$RecentCommits = "- (Sin commits registrados todavia)"
$ModifiedFiles = "- (Arbol limpio o sin repositorio Git)"

$GitCmd = Get-Command git -ErrorAction SilentlyContinue
if ($GitCmd) {
    Push-Location $Root
    # PS 5.1: con ErrorActionPreference=Stop, el stderr de git (p. ej. "not a git repository") lanza NativeCommandError aunque se redirija.
    $PrevEap = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $Inside = (& git rev-parse --is-inside-work-tree 2>$null)
        if ($LASTEXITCODE -eq 0 -and $Inside -eq "true") {
            $B = (& git branch --show-current 2>$null)
            if ($LASTEXITCODE -eq 0 -and -not [string]::IsNullOrWhiteSpace($B)) { $Branch = $B.Trim() }

            $Sha = (& git rev-parse --short HEAD 2>$null)
            if ($LASTEXITCODE -eq 0 -and -not [string]::IsNullOrWhiteSpace($Sha)) { $HeadSha = $Sha.Trim() }

            $LogLines = (& git log -n 5 --oneline 2>$null)
            if ($LASTEXITCODE -eq 0 -and $LogLines) {
                $RecentCommits = ($LogLines | ForEach-Object { "- ``$_``" }) -join "`n"
            }

            $StatusLines = (& git status --short 2>$null)
            if ($LASTEXITCODE -eq 0 -and $StatusLines) {
                $ModifiedFiles = ($StatusLines | ForEach-Object { "- ``$_``" }) -join "`n"
            }
        }
    } finally {
        $ErrorActionPreference = $PrevEap
        Pop-Location
    }
}

$Content = @"
# Session Handoff — $Title

- **Timestamp (UTC):** $NowIso
- **Rama Git:** ``$Branch``
- **Commit Base:** ``$HeadSha``
- **Continues-From:** $ContinuesFrom

## 1. Objetivo Actual
- **Historia / Épica:** [COMPLETAR]
- **Tarea Atómica activa:** [COMPLETAR]
- **Estado general:** [COMPLETAR]

## 2. Completado y Verificado
- [COMPLETAR: Qué se terminó y qué comandos pasaron con exit code 0]

## 3. Decisiones Técnicas Tomadas (y su "Por Qué")
- [COMPLETAR: Decisiones de diseño/implementación para no reabrir debates ni deshacerlas]

## 4. Enfoques Probados que Fallaron (No Repetir)
- [COMPLETAR: Hipótesis descartadas, errores encontrados o indicar "Ninguno en esta sesión"]

## 5. Bloqueos, Riesgos y Pendientes Conocidos
- [COMPLETAR: Migraciones pendientes, env vars faltantes o indicar "Sin bloqueos activos"]

## 6. Siguientes Pasos Exactos (1 a 3 Acciones)
1. **[COMPLETAR]** — Skill: ``/[skill]`` · Modelo: ``[Opus/Sonnet]`` · Archivo: ``ruta/archivo``

## 7. Snapshot Automático de Git
### Últimos Commits
$RecentCommits

### Archivos con Cambios Locales
$ModifiedFiles
"@

[System.IO.File]::WriteAllText($HandoffPath, $Content, (New-Object System.Text.UTF8Encoding($false)))
Write-Host "[ok] Generado $HandoffPath (Branch: $Branch, Commit: $HeadSha)" -ForegroundColor Green
exit 0
