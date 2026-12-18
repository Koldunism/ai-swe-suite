#Requires -Version 5.1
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

if ([string]::IsNullOrWhiteSpace($ProjectName)) {
    $ProjectName = Split-Path -Leaf $ResolvedTarget
}

Write-Host "==> Inicializando proyecto '$ProjectName' ($Profile) en $ResolvedTarget" -ForegroundColor Cyan

# 1. Crear arbol base del proyecto
$Dirs = @(
    ".agents\rules",
    ".agents\skills",
    ".agents\templates\docs",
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

# 2. Copiar reglas pasivas seleccionadas en directorio plano (.agents/rules/)
$RulesToCopy = @(
    "00-token-hygiene.md",
    "10-clean-architecture.md",
    "21-nextjs-react-ui.md",
    "30-sql-neon-auth.md",
    "40-testing-tdd.md"
)

if ($Profile -eq "monorepo") {
    $RulesToCopy += "20-nestjs-backend.md"
}
if ($IncludeMongo) {
    $RulesToCopy += "31-mongodb-data.md"
}

foreach ($RuleFile in $RulesToCopy) {
    $Src = Join-Path $SuiteRoot "rules\$RuleFile"
    $Dst = Join-Path $ResolvedTarget ".agents\rules\$RuleFile"
    if (Test-Path $Src) {
        Copy-Item -Path $Src -Destination $Dst -Force
        Write-Host "    [regla] $RuleFile" -ForegroundColor Green
    } else {
        Write-Warning "Regla no encontrada en suite: $Src"
    }
}

# 3. Copiar catalogo de skills (aplanado a .agents/skills/<skill-name>/ para Antigravity)
$SkillsSrcRoot = Join-Path $SuiteRoot "skills"
if (Test-Path $SkillsSrcRoot) {
    $SkillFiles = Get-ChildItem -Path $SkillsSrcRoot -Filter "SKILL.md" -Recurse
    foreach ($SkillFile in $SkillFiles) {
        $SkillDir = $SkillFile.Directory
        $SkillName = $SkillDir.Name
        $DstSkillDir = Join-Path $ResolvedTarget ".agents\skills\$SkillName"
        if (Test-Path $DstSkillDir) {
            Remove-Item -Path $DstSkillDir -Recurse -Force
        }
        Copy-Item -Path $SkillDir.FullName -Destination $DstSkillDir -Recurse -Force
        Write-Host "    [skill] /$SkillName" -ForegroundColor Green
    }
}

# 4. Copiar plantillas de docs a .agents/templates/docs/ para acceso local desde el repo del producto
$DocTemplatesSrc = Join-Path $SuiteRoot "templates\docs"
if (Test-Path $DocTemplatesSrc) {
    Copy-Item -Path (Join-Path $DocTemplatesSrc "*.md") -Destination (Join-Path $ResolvedTarget ".agents\templates\docs") -Force
    Write-Host "    [docs]  .agents\templates\docs\*.md" -ForegroundColor Green
}

if ($RefreshSuiteOnly) {
    Write-Host "`nReglas, skills y plantillas de docs actualizadas sin tocar AGENTS.md, MCP ni infra." -ForegroundColor Cyan
    exit 0
}

# 5. Copiar mcp_config.json del proyecto
$McpSrc = Join-Path $SuiteRoot "templates\mcp_config.project.json"
$McpDst = Join-Path $ResolvedTarget ".agents\mcp_config.json"
if ((Test-Path $McpSrc) -and ($Force -or -not (Test-Path $McpDst))) {
    Copy-Item -Path $McpSrc -Destination $McpDst -Force
    Write-Host "    [mcp]   .agents\mcp_config.json" -ForegroundColor Green
}

# 6. Generar AGENTS.md del proyecto desde plantilla
$AgentsTemplate = Join-Path $SuiteRoot "templates\project-AGENTS.template.md"
$AgentsDst = Join-Path $ResolvedTarget "AGENTS.md"
if ((Test-Path $AgentsTemplate) -and ($Force -or -not (Test-Path $AgentsDst))) {
    $MongoNote = if ($IncludeMongo) { " + MongoDB (segun ADR)" } else { "" }
    $Content = Get-Content -Path $AgentsTemplate -Raw -Encoding UTF8
    $Content = $Content.Replace("{{PROJECT_NAME}}", $ProjectName)
    $Content = $Content.Replace("{{PROFILE}}", $Profile)
    $Content = $Content.Replace("{{MONGO_NOTE}}", $MongoNote)
    [System.IO.File]::WriteAllText($AgentsDst, $Content, (New-Object System.Text.UTF8Encoding($false)))
    Write-Host "    [ok]    AGENTS.md" -ForegroundColor Green
}

# 7. Copiar templates de infra/CI/Git
$OptionalTemplates = @(
    @{ Src = "templates\git\lefthook.yml";              Dst = "lefthook.yml" },
    @{ Src = "templates\git\.gitignore.template";       Dst = ".gitignore" },
    @{ Src = "templates\docker\docker-compose.dev.yml"; Dst = "infra\docker-compose.dev.yml" },
    @{ Src = "templates\ci\ci.yml";                     Dst = ".github\workflows\ci.yml" }
)

if ($Profile -eq "monorepo") {
    $OptionalTemplates += @(
        @{ Src = "templates\docker\Dockerfile.nestjs.template"; Dst = "apps\api\Dockerfile" },
        @{ Src = "templates\docker\.dockerignore.template";     Dst = ".dockerignore" }
    )
}

foreach ($Tpl in $OptionalTemplates) {
    $FullSrc = Join-Path $SuiteRoot $Tpl.Src
    $FullDst = Join-Path $ResolvedTarget $Tpl.Dst
    if ((Test-Path $FullSrc) -and ($Force -or -not (Test-Path $FullDst))) {
        New-Item -ItemType Directory -Path (Split-Path -Parent $FullDst) -Force | Out-Null
        Copy-Item -Path $FullSrc -Destination $FullDst -Force
        Write-Host "    [tpl]   $($Tpl.Dst)" -ForegroundColor Green
    }
}

Write-Host "`nProyecto listo. Abre '$ResolvedTarget' en Google Antigravity y arranca con /idea-forge." -ForegroundColor Cyan
