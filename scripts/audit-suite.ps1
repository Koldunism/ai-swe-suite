#Requires -Version 5.1
<#
.SYNOPSIS
  Audita la suite (o un proyecto inicializado) contra el formato de Claude Code.

.DESCRIPTION
  [1/4] Presupuesto de contexto: memoria siempre cargada (CLAUDE.md, AGENTS.md, reglas sin 'paths:') vs reglas bajo demanda.
  [2/4] Reglas: frontmatter solo con 'paths:' (formato .claude/rules), sin claves heredadas de Antigravity.
  [3/4] Skills: frontmatter valido para Claude Code (name, description, campos conocidos), enlaces locales existentes,
        tamano < 500 lineas y cero referencias heredadas (.agents/, Antigravity, Gemini).
  [4/4] AgentShield (seguridad de la configuracion agentica).
#>
[CmdletBinding()]
param(
    [string]$TargetPath = "",
    [switch]$SkipAgentShield
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$Root = if ([string]::IsNullOrWhiteSpace($TargetPath)) {
    Split-Path -Parent $PSScriptRoot
} else {
    [System.IO.Path]::GetFullPath($TargetPath)
}

Write-Host "==> Auditando configuracion de Claude Code en: $Root" -ForegroundColor Cyan

$ErrorsFound = 0
$WarningsFound = 0
function Write-Err([string]$Msg) { Write-Host "    [ERROR] $Msg" -ForegroundColor Red; $script:ErrorsFound++ }
function Write-Warn([string]$Msg) { Write-Host "    [WARN]  $Msg" -ForegroundColor Yellow; $script:WarningsFound++ }

function Get-Frontmatter([string]$Text) {
    if ($Text -match "(?s)^---\r?\n(.*?)\r?\n---\r?\n") { return $Matches[1] }
    return $null
}

$LegacyPattern = '\.agents[\\/]|Antigravity|Gemini 4|\.gemini[\\/]|mcp_config\.json'

# ---------------------------------------------------------------------------
# [1/4] Presupuesto de contexto
# ---------------------------------------------------------------------------
Write-Host "`n[1/4] Presupuesto de contexto (~4 chars = 1 token):" -ForegroundColor Cyan
$AlwaysOn = @()
$OnDemand = @()
foreach ($Candidate in @("global\CLAUDE.md", "CLAUDE.md", ".claude\CLAUDE.md", "AGENTS.md")) {
    $P = Join-Path $Root $Candidate
    if (Test-Path $P) { $AlwaysOn += Get-Item $P }
}
$RuleFiles = @()
# Modo suite (existe skills/ en la raiz) vs modo proyecto (.claude/): nunca ambos, para no duplicar
$SuiteMode = Test-Path (Join-Path $Root "skills")
$RulesDirs = if ($SuiteMode) { @("rules") } else { @(".claude\rules") }
$SkillRoots = if ($SuiteMode) { @("skills") } else { @(".claude\skills") }
foreach ($RulesDir in $RulesDirs) {
    $D = Join-Path $Root $RulesDir
    if (Test-Path $D) { $RuleFiles += @(Get-ChildItem -Path $D -Filter "*.md" -Recurse) }
}
foreach ($R in $RuleFiles) {
    $Fm = Get-Frontmatter (Get-Content -Path $R.FullName -Raw -Encoding UTF8)
    if ($Fm -and $Fm -match "(?m)^paths:") { $OnDemand += $R } else { $AlwaysOn += $R }
}

$AlwaysTokens = 0
foreach ($F in $AlwaysOn) {
    $T = [math]::Ceiling((Get-Content -Path $F.FullName -Raw -Encoding UTF8).Length / 4)
    $AlwaysTokens += $T
    Write-Host ("    [siempre]   {0,-32} ~{1,5} tokens" -f $F.Name, $T)
}
foreach ($F in $OnDemand) {
    $T = [math]::Ceiling((Get-Content -Path $F.FullName -Raw -Encoding UTF8).Length / 4)
    Write-Host ("    [por paths] {0,-32} ~{1,5} tokens" -f $F.Name, $T) -ForegroundColor DarkGray
}
Write-Host "    ----------------------------------------------"
if ($AlwaysTokens -gt 6000) {
    Write-Warn "Memoria siempre cargada ~$AlwaysTokens tokens: conviene podar CLAUDE.md/AGENTS.md o mover reglas a 'paths:'."
} else {
    Write-Host "    Memoria siempre cargada: ~$AlwaysTokens tokens [SALUDABLE]" -ForegroundColor Green
}

# ---------------------------------------------------------------------------
# [2/4] Reglas
# ---------------------------------------------------------------------------
Write-Host "`n[2/4] Validando reglas (.claude/rules):" -ForegroundColor Cyan
foreach ($R in $RuleFiles) {
    $Raw = Get-Content -Path $R.FullName -Raw -Encoding UTF8
    $Fm = Get-Frontmatter $Raw
    $Ok = $true
    if ($Fm) {
        $Keys = @([regex]::Matches($Fm, "(?m)^([A-Za-z_-]+):") | ForEach-Object { $_.Groups[1].Value })
        foreach ($K in $Keys) {
            if ($K -ne "paths") { Write-Err "$($R.Name): clave '$K' no soportada en reglas de Claude Code (solo 'paths')"; $Ok = $false }
        }
        if ($Fm -match "(?m)^paths:\s*$" -and $Fm -notmatch "(?m)^\s+-\s+\S") {
            Write-Err "$($R.Name): 'paths:' sin elementos de lista"; $Ok = $false
        }
    }
    if ($Raw -match $LegacyPattern) { Write-Err "$($R.Name): contiene referencias heredadas de Antigravity/Gemini"; $Ok = $false }
    if ($Ok) {
        $Mode = if ($Fm) { "por paths" } else { "siempre activa" }
        Write-Host "    [OK]    $($R.Name) ($Mode)" -ForegroundColor Green
    }
}
if ($RuleFiles.Count -eq 0) { Write-Host "    [info] Sin reglas todavia." -ForegroundColor Yellow }

# ---------------------------------------------------------------------------
# [3/4] Skills
# ---------------------------------------------------------------------------
Write-Host "`n[3/4] Validando SKILL.md (formato Claude Code):" -ForegroundColor Cyan
$KnownKeys = @("name", "description", "when_to_use", "argument-hint", "arguments", "disable-model-invocation",
    "user-invocable", "allowed-tools", "disallowed-tools", "model", "effort", "context", "agent", "background",
    "hooks", "paths", "shell", "metadata", "license", "compatibility")

$SkillDirs = $SkillRoots | ForEach-Object { Join-Path $Root $_ } | Where-Object { Test-Path $_ }
$SkillFiles = @()
foreach ($SD in $SkillDirs) { $SkillFiles += @(Get-ChildItem -Path $SD -Filter "SKILL.md" -Recurse) }

$SeenNames = @{}
foreach ($SF in $SkillFiles) {
    $Dir = $SF.Directory.Name
    $Raw = Get-Content -Path $SF.FullName -Raw -Encoding UTF8
    $Fm = Get-Frontmatter $Raw
    if (-not $Fm) { Write-Err "$Dir`: sin frontmatter YAML"; continue }
    $Before = $ErrorsFound

    $Keys = @([regex]::Matches($Fm, "(?m)^([A-Za-z_-]+):") | ForEach-Object { $_.Groups[1].Value })
    foreach ($K in $Keys) {
        if ($KnownKeys -notcontains $K) { Write-Warn "$Dir`: clave de frontmatter desconocida '$K' (Claude Code la ignora)" }
    }

    # name
    if ($Fm -notmatch "(?m)^name:\s*(.+?)\s*$") {
        Write-Err "$Dir`: falta 'name'"
    } else {
        $Name = $Matches[1].Trim('"', "'")
        if ($Name -ne $Dir) { Write-Err "$Dir`: 'name' ($Name) no coincide con el nombre de la carpeta" }
        if ($Name -notmatch '^[a-z0-9]+(-[a-z0-9]+)*$' -or $Name.Length -gt 64) {
            Write-Err "$Dir`: 'name' debe ser kebab-case en minusculas y <= 64 caracteres"
        }
        if ($SeenNames.ContainsKey($Name) -and $SeenNames[$Name] -ne $SF.FullName) {
            Write-Err "$Dir`: nombre de skill duplicado (tambien en $($SeenNames[$Name]))"
        }
        $SeenNames[$Name] = $SF.FullName
    }

    # description
    $DescLen = 0
    if ($Fm -notmatch "(?m)^description:\s*(.+?)\s*$") {
        Write-Err "$Dir`: falta 'description'"
    } else {
        $DescRaw = $Matches[1]
        if ($DescRaw -match '^[>|][-+]?$') {
            # Escalar de bloque YAML (description: >- / |): se unen las lineas indentadas siguientes
            $BlockLines = @()
            $InBlock = $false
            foreach ($L in ($Fm -split "\r?\n")) {
                if ($InBlock) {
                    if ($L -match '^\s+\S') { $BlockLines += $L.Trim() } elseif ($L.Trim()) { break }
                } elseif ($L -match '^description:') { $InBlock = $true }
            }
            $Desc = $BlockLines -join " "
        } elseif ($DescRaw.StartsWith("'")) {
            if (-not $DescRaw.EndsWith("'")) { Write-Err "$Dir`: 'description' entre comillas simples sin cerrar" }
            $Desc = $DescRaw.Substring(1, [math]::Max(0, $DescRaw.Length - 2)).Replace("''", "'")
        } elseif ($DescRaw.StartsWith('"')) {
            if (-not $DescRaw.EndsWith('"')) { Write-Err "$Dir`: 'description' entre comillas sin cerrar" }
            $Desc = $DescRaw.Substring(1, [math]::Max(0, $DescRaw.Length - 2)).Replace('\"', '"')
        } else {
            $Desc = $DescRaw
            if ($Desc -match ':\s') { Write-Err "$Dir`: 'description' sin comillas contiene ': ' (YAML invalido); usa comillas dobles" }
        }
        $DescLen = $Desc.Length
        if ($DescLen -gt 1024) { Write-Err "$Dir`: 'description' excede 1024 caracteres ($DescLen)" }
        if ($Desc -match '[<>]') { Write-Err "$Dir`: 'description' no puede contener '<' ni '>'" }
    }

    # context: fork exige agent coherente
    if ($Fm -match "(?m)^background:" -and $Fm -notmatch "(?m)^context:\s*fork") {
        Write-Err "$Dir`: 'background' solo es valido con 'context: fork'"
    }

    # Cuerpo: tamano, enlaces locales y referencias heredadas
    $Lines = @($Raw -split "\r?\n").Count
    if ($Lines -gt 500) { Write-Warn "$Dir`: SKILL.md tiene $Lines lineas (recomendado < 500; mueve detalle a references/)" }
    foreach ($M in [regex]::Matches($Raw, '\]\(((?:references|assets|scripts)/[^)\s]+)\)')) {
        $LinkPath = Join-Path $SF.Directory.FullName ($M.Groups[1].Value -replace '/', '\')
        if (-not (Test-Path $LinkPath)) { Write-Err "$Dir`: enlace roto -> $($M.Groups[1].Value)" }
    }
    # Rutas a otro skill (../skill/archivo): en la suite estan agrupados por fase; en un proyecto, al mismo nivel
    foreach ($M in [regex]::Matches($Raw, '\.\./([a-z0-9-]+)/((?:references|assets|scripts)/[A-Za-z0-9_./-]*[A-Za-z0-9])')) {
        $Target = $SkillFiles | Where-Object { $_.Directory.Name -eq $M.Groups[1].Value } | Select-Object -First 1
        if (-not $Target -or -not (Test-Path (Join-Path $Target.Directory.FullName $M.Groups[2].Value))) { Write-Err "$Dir`: ruta rota a otro skill -> $($M.Value)" }
    }
    if ($Raw -match $LegacyPattern) { Write-Err "$Dir`: contiene referencias heredadas (.agents/, Antigravity, Gemini, mcp_config.json)" }
    foreach ($Extra in @(Get-ChildItem -Path $SF.Directory.FullName -Recurse -File | Where-Object { $_.Name -ne "SKILL.md" })) {
        $ExtraRaw = Get-Content -Path $Extra.FullName -Raw -Encoding UTF8
        if ($ExtraRaw -and $ExtraRaw -match $LegacyPattern) { Write-Err "$Dir`: referencia heredada en $($Extra.Name)" }
    }

    # PowerShell 5.1 lee los .ps1 sin BOM como ANSI: cualquier caracter no ASCII exige UTF-8 con BOM
    foreach ($Ps1 in @(Get-ChildItem -Path $SF.Directory.FullName -Recurse -Filter "*.ps1")) {
        $Bytes = [System.IO.File]::ReadAllBytes($Ps1.FullName)
        $HasBom = $Bytes.Length -ge 3 -and $Bytes[0] -eq 0xEF -and $Bytes[1] -eq 0xBB -and $Bytes[2] -eq 0xBF
        $NonAscii = @($Bytes | Where-Object { $_ -gt 0x7F }).Count -gt 0
        if ($NonAscii -and -not $HasBom) { Write-Err "$Dir`: $($Ps1.Name) tiene caracteres no ASCII sin BOM UTF-8 (PowerShell 5.1 los corrompe)" }
    }

    if ($ErrorsFound -eq $Before) {
        Write-Host ("    [OK]    {0,-18} (description {1} chars, {2} lineas)" -f $Dir, $DescLen, $Lines) -ForegroundColor Green
    }
}
if ($SkillFiles.Count -eq 0) { Write-Host "    [info] Sin archivos SKILL.md todavia." -ForegroundColor Yellow }

# ---------------------------------------------------------------------------
# [4/4] AgentShield
# ---------------------------------------------------------------------------
Write-Host "`n[4/4] Ejecutando AgentShield:" -ForegroundColor Cyan
if ($SkipAgentShield) {
    Write-Host "    [omitido] Bandera -SkipAgentShield activa." -ForegroundColor Yellow
} else {
    $Npx = Get-Command npx -ErrorAction SilentlyContinue
    if ($Npx) {
        & cmd /c "npx -y ecc-agentshield scan --path `"$Root`" --supply-chain"
        $ShieldCode = $LASTEXITCODE
        # AgentShield devuelve != 0 ante cualquier hallazgo, incluidos los heuristicos de "prompt defense": se reporta como advertencia
        if ($ShieldCode -ne 0) { Write-Warn "AgentShield termino con exit ${ShieldCode}: revisa los hallazgos CRITICAL/HIGH del informe de arriba" }
    } else {
        Write-Warning "npx no encontrado en PATH; no se pudo ejecutar AgentShield."
    }
}

Write-Host "`nResumen: $ErrorsFound errores, $WarningsFound advertencias." -ForegroundColor Cyan
if ($ErrorsFound -gt 0) {
    throw "Auditoria finalizada con $ErrorsFound errores."
}
Write-Host "Auditoria completada." -ForegroundColor Cyan
