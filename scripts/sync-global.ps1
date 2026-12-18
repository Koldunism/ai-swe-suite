#Requires -Version 5.1
[CmdletBinding()]
param(
    [switch]$Force
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$SuiteRoot = Split-Path -Parent $PSScriptRoot
$GeminiDir = Join-Path $env:USERPROFILE ".gemini"
$GeminiConfigDir = Join-Path $GeminiDir "config"
$Timestamp = Get-Date -Format "yyyyMMdd-HHmmss"

Write-Host "==> Sincronizando ai-swe-suite hacia $GeminiDir" -ForegroundColor Cyan

New-Item -ItemType Directory -Path $GeminiDir -Force | Out-Null
New-Item -ItemType Directory -Path $GeminiConfigDir -Force | Out-Null

function Copy-WithBackup {
    param(
        [Parameter(Mandatory)][string]$Source,
        [Parameter(Mandatory)][string]$Destination
    )

    if (-not (Test-Path $Source)) {
        throw "No se encontro el archivo fuente: $Source"
    }

    if ((Test-Path $Destination) -and -not $Force) {
        $BackupPath = "$Destination.bak.$Timestamp"
        Copy-Item -Path $Destination -Destination $BackupPath -Force
        Write-Host "    [backup] $BackupPath" -ForegroundColor DarkGray
    }

    Copy-Item -Path $Source -Destination $Destination -Force
    Write-Host "    [ok] $Destination" -ForegroundColor Green
}

Copy-WithBackup -Source (Join-Path $SuiteRoot "global\AGENTS.md") `
                -Destination (Join-Path $GeminiDir "AGENTS.md")

Copy-WithBackup -Source (Join-Path $SuiteRoot "global\mcp_config.global.json") `
                -Destination (Join-Path $GeminiConfigDir "mcp_config.json")

Write-Host "`n==> Verificando prerequisitos en Windows PATH:" -ForegroundColor Cyan
$Checks = @(
    @{ Cmd = "node";                Hint = "Instala Node 22+ LTS: winget install OpenJS.NodeJS.LTS" },
    @{ Cmd = "pnpm";                Hint = "Activa pnpm: corepack enable && corepack prepare pnpm@10 --activate" },
    @{ Cmd = "git";                 Hint = "winget install Git.Git" },
    @{ Cmd = "gh";                  Hint = "winget install GitHub.cli" },
    @{ Cmd = "docker";              Hint = "Docker Desktop o Rancher Desktop para Postgres/Mailpit/Semgrep/Trivy" },
    @{ Cmd = "uvx";                 Hint = "winget install astral-sh.uv (para Fetch MCP)" },
    @{ Cmd = "codebase-memory-mcp"; Hint = "Descarga el binario Windows y agregalo al PATH (ver INSTALL_AND_SMOKE_TEST.md)" },
    @{ Cmd = "vtracer";             Hint = "Opcional fase assets: descarga binario Windows o cargo install vtracer" }
)

foreach ($Item in $Checks) {
    $Found = Get-Command $Item.Cmd -ErrorAction SilentlyContinue
    if ($Found) {
        Write-Host "    [OK]      $($Item.Cmd) -> $($Found.Source)" -ForegroundColor Green
    } else {
        Write-Host "    [FALTA]   $($Item.Cmd) -> $($Item.Hint)" -ForegroundColor Yellow
    }
}

$NodeCmd = Get-Command node -ErrorAction SilentlyContinue
if ($NodeCmd) {
    $NodeVersion = (& node -v).Trim()
    $Major = [int]($NodeVersion.TrimStart("v").Split(".")[0])
    if ($Major -lt 22) {
        Write-Warning "Detectado Node $NodeVersion. Esta suite exige Node 22+ LTS (Node 20 alcanzo EOL en abril 2026)."
    }
}

Write-Host "`nSincronizacion global finalizada." -ForegroundColor Cyan
