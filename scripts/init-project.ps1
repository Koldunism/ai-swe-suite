#Requires -Version 5.1
<#
.SYNOPSIS
  Inicializa (o refresca) un proyecto con la suite ai-swe-suite para Claude Code.

.DESCRIPTION
  - Reglas  -> <proyecto>\.claude\rules\*.md   (path-scoped via frontmatter 'paths:')
  - Skills  -> <proyecto>\.claude\skills\<skill>\ (aplanados; cada skill incluye sus assets/, references/ y scripts/)
  - MCP     -> <proyecto>\.mcp.json + .claude\settings.local.json (servidores activos/desactivados)
  - Memoria -> AGENTS.md (constitucion del proyecto) + CLAUDE.md (importa @AGENTS.md)
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$TargetPath,
    [ValidateSet("mvp", "monorepo")][string]$Profile = "mvp",
    [string]$ProjectName = "",
    [switch]$IncludeMongo,
    [switch]$RefreshSuiteOnly,
    [switch]$Force
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$SuiteRoot = Split-Path -Parent $PSScriptRoot
$ResolvedTarget = [System.IO.Path]::GetFullPath($TargetPath)
$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)

if ([string]::IsNullOrWhiteSpace($ProjectName)) {
    $ProjectName = Split-Path -Leaf $ResolvedTarget
}

Write-Host "==> Inicializando proyecto '$ProjectName' ($Profile) para Claude Code en $ResolvedTarget" -ForegroundColor Cyan

# 1. Arbol base del proyecto
$Dirs = @(
    ".claude\rules",
    ".claude\skills",
    "docs\01-discovery",
    "docs\02-ux",
    "docs\03-architecture\adrs",
    "docs\03-architecture\diagrams",
    "docs\04-specs\stories",
    "docs\04-specs\tasks",
    "infra"
)
if ($Profile -eq "monorepo") {
    $Dirs += @("apps\web", "apps\api", "packages\shared")
} else {
    $Dirs += @("src\modules")
}
foreach ($RelDir in $Dirs) {
    New-Item -ItemType Directory -Path (Join-Path $ResolvedTarget $RelDir) -Force | Out-Null
}

# 2. Reglas -> .claude/rules/
$RulesToCopy = @(
    "00-token-hygiene.md",
    "10-clean-architecture.md",
    "21-nextjs-react-ui.md",
    "22-design-first-penpot.md",
    "30-sql-neon-auth.md",
    "40-testing-tdd.md"
)
if ($Profile -eq "monorepo") { $RulesToCopy += "20-nestjs-backend.md" }
if ($IncludeMongo) { $RulesToCopy += "31-mongodb-data.md" }

foreach ($RuleFile in $RulesToCopy) {
    $Src = Join-Path $SuiteRoot "rules\$RuleFile"
    $Dst = Join-Path $ResolvedTarget ".claude\rules\$RuleFile"
    if (Test-Path $Src) {
        Copy-Item -Path $Src -Destination $Dst -Force
        Write-Host "    [regla] .claude\rules\$RuleFile" -ForegroundColor Green
    } else {
        Write-Warning "Regla no encontrada en suite: $Src"
    }
}

# 3. Skills -> .claude/skills/<skill-name>/ (aplanado; el nombre de carpeta == 'name' del frontmatter)
$SkillsSrcRoot = Join-Path $SuiteRoot "skills"
if (Test-Path $SkillsSrcRoot) {
    $SkillFiles = @(Get-ChildItem -Path $SkillsSrcRoot -Filter "SKILL.md" -Recurse)
    foreach ($SkillFile in $SkillFiles) {
        $SkillDir = $SkillFile.Directory
        $SkillName = $SkillDir.Name
        $DstSkillDir = Join-Path $ResolvedTarget ".claude\skills\$SkillName"
        if (Test-Path $DstSkillDir) {
            Remove-Item -Path $DstSkillDir -Recurse -Force
        }
        Copy-Item -Path $SkillDir.FullName -Destination $DstSkillDir -Recurse -Force
        Write-Host "    [skill] /$SkillName" -ForegroundColor Green
    }
}

# Aviso de instalacion heredada (version Antigravity): no se borra nada automaticamente
$LegacyDir = Join-Path $ResolvedTarget ".agents"
if (Test-Path $LegacyDir) {
    Write-Warning "Se detecto '.agents\' de la version Antigravity. Claude Code no lo usa; revisalo y eliminalo manualmente cuando confirmes la migracion."
}

if ($RefreshSuiteOnly) {
    Write-Host "`nReglas y skills actualizados sin tocar AGENTS.md, CLAUDE.md, MCP ni infra." -ForegroundColor Cyan
    exit 0
}

$Timestamp = Get-Date -Format "yyyyMMdd-HHmmss"

# Antes de sobrescribir un archivo existente (solo ocurre con -Force) se guarda <archivo>.bak.<timestamp>
function Backup-IfExists {
    param([string]$Path)
    if (Test-Path $Path) {
        $Bak = "$Path.bak.$Timestamp"
        Copy-Item -Path $Path -Destination $Bak -Force
        Write-Host "    [backup] $Bak" -ForegroundColor DarkGray
    }
}

function Copy-Template {
    param([string]$RelSrc, [string]$RelDst, [switch]$NeverOverwrite)
    $FullSrc = Join-Path $SuiteRoot $RelSrc
    $FullDst = Join-Path $ResolvedTarget $RelDst
    if (-not (Test-Path $FullSrc)) { Write-Warning "Plantilla no encontrada: $FullSrc"; return }
    $Exists = Test-Path $FullDst
    if ($Exists -and ($NeverOverwrite -or -not $Force)) { return }
    New-Item -ItemType Directory -Path (Split-Path -Parent $FullDst) -Force | Out-Null
    Backup-IfExists $FullDst
    Copy-Item -Path $FullSrc -Destination $FullDst -Force
    Write-Host "    [tpl]   $RelDst" -ForegroundColor Green
}

function Write-FromTemplate {
    param([string]$RelSrc, [string]$RelDst, [hashtable]$Tokens)
    $FullSrc = Join-Path $SuiteRoot $RelSrc
    $FullDst = Join-Path $ResolvedTarget $RelDst
    if (-not (Test-Path $FullSrc)) { Write-Warning "Plantilla no encontrada: $FullSrc"; return }
    if ((Test-Path $FullDst) -and -not $Force) { return }
    $Content = Get-Content -Path $FullSrc -Raw -Encoding UTF8
    foreach ($Key in $Tokens.Keys) { $Content = $Content.Replace($Key, $Tokens[$Key]) }
    Backup-IfExists $FullDst
    [System.IO.File]::WriteAllText($FullDst, $Content, $Utf8NoBom)
    Write-Host "    [ok]    $RelDst" -ForegroundColor Green
}

# 4. MCP del proyecto (.mcp.json) + aprobacion/bloqueo local de servidores
Copy-Template -RelSrc "templates\mcp.project.json" -RelDst ".mcp.json"
# settings.local.json es personal: nunca se sobrescribe, ni con -Force
$SettingsLocal = Join-Path $ResolvedTarget ".claude\settings.local.json"
$SettingsExisted = Test-Path $SettingsLocal
Copy-Template -RelSrc "templates\claude\settings.local.json" -RelDst ".claude\settings.local.json" -NeverOverwrite
# Sin NEON_DEV_API_KEY el servidor neon-dev falla al arrancar: se deja desactivado hasta definir la variable
if (-not $SettingsExisted -and -not $env:NEON_DEV_API_KEY -and
    -not [Environment]::GetEnvironmentVariable("NEON_DEV_API_KEY", "User")) {
    $Settings = Get-Content -Path $SettingsLocal -Raw -Encoding UTF8 | ConvertFrom-Json
    $Settings.enabledMcpjsonServers = @($Settings.enabledMcpjsonServers | Where-Object { $_ -ne "neon-dev" })
    $Settings.disabledMcpjsonServers = @($Settings.disabledMcpjsonServers) + "neon-dev"
    [System.IO.File]::WriteAllText($SettingsLocal, ($Settings | ConvertTo-Json -Depth 5), $Utf8NoBom)
    Write-Warning "NEON_DEV_API_KEY no definida: 'neon-dev' queda desactivado en .claude\settings.local.json (activalo al definir la variable)."
}

# Permisos versionados del proyecto: bloquea lectura de secretos y comandos destructivos; pide confirmacion en deploys
Copy-Template -RelSrc "templates\claude\settings.json" -RelDst ".claude\settings.json"

# 5. AGENTS.md (constitucion del proyecto) + CLAUDE.md (importa @AGENTS.md)
$MongoNote = if ($IncludeMongo) { " + MongoDB (segun ADR)" } else { "" }
Write-FromTemplate -RelSrc "templates\project-AGENTS.template.md" -RelDst "AGENTS.md" -Tokens @{
    "{{PROJECT_NAME}}" = $ProjectName
    "{{PROFILE}}"      = $Profile
    "{{MONGO_NOTE}}"   = $MongoNote
}
Write-FromTemplate -RelSrc "templates\project-CLAUDE.template.md" -RelDst "CLAUDE.md" -Tokens @{}

# 6. Plantillas de infra / CI / Git
Copy-Template -RelSrc "templates\git\lefthook.yml"              -RelDst "lefthook.yml"
Copy-Template -RelSrc "templates\git\hooks\block-env-files.ps1" -RelDst "scripts\hooks\block-env-files.ps1"
Copy-Template -RelSrc "templates\git\hooks\block-inline-secrets.ps1" -RelDst "scripts\hooks\block-inline-secrets.ps1"
Copy-Template -RelSrc "templates\git\hooks\no-node20-drift.ps1" -RelDst "scripts\hooks\no-node20-drift.ps1"
Copy-Template -RelSrc "templates\git\.gitignore.template"       -RelDst ".gitignore"
Copy-Template -RelSrc "templates\docker\docker-compose.dev.yml" -RelDst "infra\docker-compose.dev.yml"
Copy-Template -RelSrc "templates\ci\ci.yml"                     -RelDst ".github\workflows\ci.yml"
if ($Profile -eq "monorepo") {
    Copy-Template -RelSrc "templates\docker\Dockerfile.nestjs.template" -RelDst "apps\api\Dockerfile"
    Copy-Template -RelSrc "templates\docker\.dockerignore.template"     -RelDst ".dockerignore"
}

Write-Host "`nProyecto listo. Abre una terminal en '$ResolvedTarget', ejecuta 'claude', aprueba los MCP de .mcp.json y arranca con /idea-forge." -ForegroundColor Cyan
