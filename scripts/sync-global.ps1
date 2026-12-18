#Requires -Version 5.1
<#
.SYNOPSIS
  Sincroniza la configuracion global de ai-swe-suite hacia Claude Code (%USERPROFILE%\.claude).

.DESCRIPTION
  1. Copia global\CLAUDE.md -> %USERPROFILE%\.claude\CLAUDE.md (con backup si ya existia).
  2. Registra los MCP globales de global\mcp.user.json en ambito usuario via `claude mcp add --scope user`.
  3. Instala el plugin context-mode (salvo -SkipContextMode).
  4. Verifica prerequisitos en PATH.
#>
[CmdletBinding()]
param(
    [switch]$Force,
    [switch]$SkipMcp,
    [switch]$SkipContextMode
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$SuiteRoot = Split-Path -Parent $PSScriptRoot
$ClaudeDir = if ($env:CLAUDE_CONFIG_DIR) { $env:CLAUDE_CONFIG_DIR } else { Join-Path $env:USERPROFILE ".claude" }
$Timestamp = Get-Date -Format "yyyyMMdd-HHmmss"

Write-Host "==> Sincronizando ai-swe-suite hacia $ClaudeDir" -ForegroundColor Cyan
New-Item -ItemType Directory -Path $ClaudeDir -Force | Out-Null

function Copy-WithBackup {
    param(
        [Parameter(Mandatory)][string]$Source,
        [Parameter(Mandatory)][string]$Destination
    )
    if (-not (Test-Path $Source)) { throw "No se encontro el archivo fuente: $Source" }
    # El backup se hace siempre: -Force solo afecta al reemplazo de servidores MCP
    if (Test-Path $Destination) {
        $BackupPath = "$Destination.bak.$Timestamp"
        Copy-Item -Path $Destination -Destination $BackupPath -Force
        Write-Host "    [backup] $BackupPath" -ForegroundColor DarkGray
    }
    Copy-Item -Path $Source -Destination $Destination -Force
    Write-Host "    [ok] $Destination" -ForegroundColor Green
}

# Ejecuta un comando via cmd.exe para que '--' y la redireccion de stderr no los consuma PowerShell
# (el shim claude.ps1 de npm se come '--', y '2>$null' sobre nativos falla con ErrorActionPreference=Stop en PS 5.1).
function Invoke-Cmd {
    param([Parameter(Mandatory)][string]$CommandLine)
    & cmd.exe /d /c "$CommandLine" | Out-Host
    return $LASTEXITCODE
}

# Cita un argumento para cmd.exe: rechaza metacaracteres de cmd y entrecomilla si hay espacios
function ConvertTo-CmdArg {
    param([Parameter(Mandatory)][string]$Value)
    if ($Value -match '[&|<>^%"]') { throw "Argumento MCP con metacaracteres de cmd no soportado: $Value" }
    if ($Value -match '\s') { return '"' + $Value + '"' }
    return $Value
}

$McpFailures = 0

# 1. Constitucion global
Copy-WithBackup -Source (Join-Path $SuiteRoot "global\CLAUDE.md") `
                -Destination (Join-Path $ClaudeDir "CLAUDE.md")

$ClaudeCmd = Get-Command claude -ErrorAction SilentlyContinue

# 2. MCP globales (ambito usuario, guardados por Claude Code en %USERPROFILE%\.claude.json)
#    Un servidor ya registrado se respeta (puede tener ajustes manuales, p. ej. una API key); -Force lo reemplaza.
if ($SkipMcp) {
    Write-Host "`n[omitido] Registro de MCP globales (-SkipMcp)." -ForegroundColor Yellow
} elseif (-not $ClaudeCmd) {
    Write-Warning "No se encontro 'claude' en PATH: instala Claude Code y vuelve a ejecutar para registrar los MCP globales."
} else {
    Write-Host "`n==> Registrando MCP globales (scope user):" -ForegroundColor Cyan
    $McpFile = Join-Path $SuiteRoot "global\mcp.user.json"
    $Config = Get-Content -Path $McpFile -Raw -Encoding UTF8 | ConvertFrom-Json
    foreach ($Prop in $Config.mcpServers.PSObject.Properties) {
        $Name = $Prop.Name
        $Server = $Prop.Value
        $Parts = @($Server.command) + @(@($Server.args) | Where-Object { $_ -ne $null })
        $ServerCmd = ($Parts | ForEach-Object { ConvertTo-CmdArg ([string]$_) }) -join " "
        $EnvFlags = ""
        if ($Server.PSObject.Properties.Name -contains "env" -and $Server.env) {
            foreach ($E in $Server.env.PSObject.Properties) {
                $EnvFlags += " -e " + (ConvertTo-CmdArg ("{0}={1}" -f $E.Name, $E.Value))
            }
        }

        $Exists = (Invoke-Cmd "claude mcp get $Name >nul 2>nul") -eq 0
        if ($Exists -and -not $Force) {
            Write-Host "    [skip]  $Name ya registrado (usa -Force para reemplazarlo)" -ForegroundColor DarkGray
            continue
        }
        if ($Exists) {
            $RemoveCode = Invoke-Cmd "claude mcp remove $Name --scope user >nul 2>nul"
            if ($RemoveCode -ne 0) {
                Write-Host "    [error] $Name no se pudo eliminar para reemplazarlo (exit $RemoveCode)" -ForegroundColor Red
                $McpFailures++
                continue
            }
        }
        $Code = Invoke-Cmd "claude mcp add --scope user$EnvFlags $Name -- $ServerCmd"
        if ($Code -eq 0) {
            Write-Host "    [ok]    $Name -> $ServerCmd" -ForegroundColor Green
        } else {
            Write-Host "    [error] $Name (exit $Code)" -ForegroundColor Red
            $McpFailures++
        }
    }
}

# 3. context-mode como plugin de Claude Code (hooks + MCP + skills)
if ($SkipContextMode) {
    Write-Host "`n[omitido] Plugin context-mode (-SkipContextMode)." -ForegroundColor Yellow
} elseif ($ClaudeCmd) {
    Write-Host "`n==> Instalando plugin context-mode:" -ForegroundColor Cyan
    [void](Invoke-Cmd "claude plugin marketplace add mksglu/context-mode")
    $Code = Invoke-Cmd "claude plugin install context-mode@context-mode"
    if ($Code -eq 0) {
        Write-Host "    [ok] context-mode@context-mode" -ForegroundColor Green
    } else {
        Write-Warning "No se pudo instalar context-mode (exit $Code). Instalalo manualmente: claude plugin install context-mode@context-mode"
    }
}

# 4. Prerequisitos
Write-Host "`n==> Verificando prerequisitos en Windows PATH:" -ForegroundColor Cyan
$Checks = @(
    @{ Cmd = "claude";              Hint = "Instala Claude Code: https://code.claude.com (instalador nativo de Windows)" },
    @{ Cmd = "node";                Hint = "Instala Node 22+ LTS: winget install OpenJS.NodeJS.LTS" },
    @{ Cmd = "pnpm";                Hint = "Activa pnpm: corepack enable; corepack prepare pnpm@10 --activate" },
    @{ Cmd = "git";                 Hint = "winget install Git.Git (Claude Code en Windows usa Git Bash)" },
    @{ Cmd = "gh";                  Hint = "winget install GitHub.cli" },
    @{ Cmd = "docker";              Hint = "Docker Desktop o Rancher Desktop para Postgres/Mailpit/Semgrep/Trivy" },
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
    $Parts = $NodeVersion.TrimStart("v").Split(".")
    $Major = [int]$Parts[0]
    $Minor = [int]$Parts[1]
    if ($Major -lt 22) {
        Write-Warning "Detectado Node $NodeVersion. Esta suite exige Node 22+ LTS (Node 20 alcanzo EOL en abril 2026)."
    }
    if (-not $SkipContextMode -and ($Major -lt 24 -or ($Major -eq 24 -and $Minor -lt 15))) {
        Write-Warning "context-mode requiere Node >= 24.15.0 (detectado $NodeVersion)."
    }
}

if ($McpFailures -gt 0) {
    Write-Host "`n$McpFailures servidor(es) MCP no se registraron: revisa los errores arriba." -ForegroundColor Red
    exit 1
}

Write-Host "`nSincronizacion global finalizada. Verifica con: claude mcp list  y  /plugin dentro de Claude Code." -ForegroundColor Cyan
