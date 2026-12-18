#Requires -Version 5.1
[CmdletBinding()]
param(
    [string]$ProjectRoot = (Get-Location).Path,
    [switch]$Help
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

if ($Help) {
    Write-Host @"
Uso: check-staleness.ps1 [-ProjectRoot <ruta>] [-Help]

Audita si docs/HANDOFF.md sigue vigente comparando:
1. Antiguedad del documento.
2. Rama Git actual vs rama registrada en el handoff.
3. Commits nuevos posteriores al Commit Base registrado.
4. Cambios locales no commiteados.
5. Existencia en disco de archivos referenciados en la seccion 'Siguientes Pasos Exactos'.
"@
    exit 0
}

$Root = [System.IO.Path]::GetFullPath($ProjectRoot)
$HandoffPath = Join-Path $Root "docs\HANDOFF.md"

if (-not (Test-Path $HandoffPath)) {
    Write-Host "[SIN HANDOFF] No se encontro $HandoffPath." -ForegroundColor Yellow
    exit 0
}

$Raw = Get-Content -Path $HandoffPath -Raw -Encoding UTF8
$Warnings = @()

# 1. Antiguedad
if ($Raw -match '(?m)^\-\s+\*\*Timestamp \(UTC\):\*\*\s+(.+)$') {
    $TsStr = $Matches[1].Trim()
    try {
        $SavedUtc = [DateTime]::Parse($TsStr).ToUniversalTime()
        $Age = (Get-Date).ToUniversalTime() - $SavedUtc
        Write-Host ("Handoff creado hace: {0:N1} horas ({1})" -f $Age.TotalHours, $TsStr) -ForegroundColor Cyan
        if ($Age.TotalDays -gt 7) {
            $Warnings += "El handoff tiene mas de 7 dias; verificar vigencia de decisiones."
        }
    } catch {
        $Warnings += "No se pudo parsear el Timestamp del handoff ($TsStr)."
    }
}

# 2. Comparativa Git
$SavedBranch = ""
$SavedSha = ""
if ($Raw -match '(?m)^\-\s+\*\*Rama Git:\*\*\s+`([^`]+)`') { $SavedBranch = $Matches[1].Trim() }
if ($Raw -match '(?m)^\-\s+\*\*Commit Base:\*\*\s+`([^`]+)`') { $SavedSha = $Matches[1].Trim() }

$GitCmd = Get-Command git -ErrorAction SilentlyContinue
if ($GitCmd) {
    Push-Location $Root
    # PS 5.1: con ErrorActionPreference=Stop, el stderr de git (p. ej. "not a git repository") lanza NativeCommandError aunque se redirija.
    $PrevEap = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $Inside = (& git rev-parse --is-inside-work-tree 2>$null)
        if ($LASTEXITCODE -eq 0 -and $Inside -eq "true") {
            $CurBranch = (& git branch --show-current 2>$null).Trim()
            $CurSha = (& git rev-parse --short HEAD 2>$null)
            if ($LASTEXITCODE -eq 0) { $CurSha = $CurSha.Trim() } else { $CurSha = "sin-commit" }

            Write-Host "Rama: actual='$CurBranch' | handoff='$SavedBranch'"
            Write-Host "Commit: actual='$CurSha' | handoff='$SavedSha'"

            if ($SavedBranch -and $SavedBranch -ne "sin-git" -and $CurBranch -ne $SavedBranch) {
                $Warnings += "CAMBIO DE RAMA: el handoff era de '$SavedBranch' pero estas en '$CurBranch'."
            }

            if ($SavedSha -and $SavedSha -ne "sin-commit" -and $CurSha -ne "sin-commit" -and $CurSha -ne $SavedSha) {
                $NewCommits = (& git log --oneline "$SavedSha..HEAD" 2>$null)
                $Count = if ($NewCommits) { @($NewCommits).Count } else { 0 }
                $Warnings += "COMMITS NUEVOS: hay $Count commit(s) desde '$SavedSha' hasta '$CurSha'."
            }

            $Dirty = (& git status --short 2>$null)
            if ($Dirty) {
                Write-Host "Cambios sin commitear actualmente: $(@($Dirty).Count) archivo(s)." -ForegroundColor DarkGray
            }
        }
    } finally {
        $ErrorActionPreference = $PrevEap
        Pop-Location
    }
}

# 3. Verificar archivos citados en seccion 6 (Siguientes Pasos Exactos)
if ($Raw -match '(?s)## 6\. Siguientes Pasos Exactos(.*?)(?:## 7\.|$)') {
    $StepsBlock = $Matches[1]
    $FileRefs = [regex]::Matches($StepsBlock, 'Archivo:\s*`([^`]+)`')
    foreach ($M in $FileRefs) {
        $RelFile = $M.Groups[1].Value.Trim()
        if ($RelFile -and $RelFile -ne "ruta/archivo" -and -not ($RelFile -match '[\*\?]')) {
            $FullCheck = Join-Path $Root $RelFile
            if (-not (Test-Path $FullCheck)) {
                $Warnings += "Archivo referenciado en Siguientes Pasos no existe aun (o fue movido): $RelFile"
            }
        }
    }
}

if ($Warnings.Count -gt 0) {
    Write-Host "`n[DESFASADO / REVISAR ANTES DE RETOMAR]" -ForegroundColor Yellow
    foreach ($W in $Warnings) {
        Write-Host "  ! $W" -ForegroundColor Yellow
    }
    exit 0
}

Write-Host "`n[VIGENTE] Handoff sincronizado con el estado actual del repositorio." -ForegroundColor Green
exit 0
