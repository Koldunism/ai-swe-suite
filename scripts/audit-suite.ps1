#Requires -Version 5.1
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

Write-Host "==> Auditando configuracion de agentes en: $Root" -ForegroundColor Cyan

# 1. Estimacion conservadora de tokens en reglas activas (~4 chars = 1 token)
$RulePaths = @()
foreach ($Candidate in @("global\AGENTS.md", "AGENTS.md")) {
    $P = Join-Path $Root $Candidate
    if (Test-Path $P) { $RulePaths += Get-Item $P }
}
foreach ($RulesDir in @("rules", ".agents\rules")) {
    $D = Join-Path $Root $RulesDir
    if (Test-Path $D) { $RulePaths += Get-ChildItem -Path $D -Filter "*.md" }
}

$TotalChars = 0
Write-Host "`n[1/3] Presupuesto de contexto en reglas:" -ForegroundColor Cyan
foreach ($File in $RulePaths) {
    $Text = Get-Content -Path $File.FullName -Raw -Encoding UTF8
    $Chars = $Text.Length
    $EstTokens = [math]::Ceiling($Chars / 4)
    $TotalChars += $Chars
    Write-Host ("    {0,-35} ~{1,5} tokens" -f $File.Name, $EstTokens)
}

$TotalEstTokens = [math]::Ceiling($TotalChars / 4)
Write-Host "    ----------------------------------------------"
if ($TotalEstTokens -gt 12000) {
    Write-Warning "Total estimado ~$TotalEstTokens tokens (cerca del limite de 20,000 tokens de Antigravity). Conviene podar reglas."
} else {
    Write-Host "    Total estimado: ~$TotalEstTokens / 20,000 tokens [SALUDABLE]" -ForegroundColor Green
}

# 2. Validacion de frontmatter YAML en SKILL.md
Write-Host "`n[2/3] Validando frontmatter de SKILL.md:" -ForegroundColor Cyan
$SkillDirs = @("skills", ".agents\skills") | ForEach-Object { Join-Path $Root $_ } | Where-Object { Test-Path $_ }
$SkillFiles = @()
foreach ($SD in $SkillDirs) {
    $SkillFiles += Get-ChildItem -Path $SD -Filter "SKILL.md" -Recurse
}

$ErrorsFound = 0
foreach ($SF in $SkillFiles) {
    $Raw = Get-Content -Path $SF.FullName -Raw -Encoding UTF8
    if ($Raw -notmatch "(?s)^---\r?\n(.*?)\r?\n---") {
        Write-Host "    [ERROR] Sin frontmatter YAML: $($SF.FullName)" -ForegroundColor Red
        $ErrorsFound++
        continue
    }
    $Frontmatter = $Matches[1]
    if ($Frontmatter -notmatch "(?m)^description:\s*(.+)$") {
        Write-Host "    [ERROR] Falta 'description' en: $($SF.FullName)" -ForegroundColor Red
        $ErrorsFound++
        continue
    }
    $DescLen = $Matches[1].Trim().Length
    if ($DescLen -gt 1024) {
        Write-Host "    [ERROR] 'description' excede 1024 chars ($DescLen): $($SF.FullName)" -ForegroundColor Red
        $ErrorsFound++
    } else {
        Write-Host "    [OK]    $($SF.Directory.Name) ($DescLen chars)" -ForegroundColor Green
    }
}

if ($SkillFiles.Count -eq 0) {
    Write-Host "    [info] Sin archivos SKILL.md todavia." -ForegroundColor Yellow
}

# 3. Auditoria de seguridad con AgentShield
Write-Host "`n[3/3] Ejecutando AgentShield:" -ForegroundColor Cyan
if ($SkipAgentShield) {
    Write-Host "    [omitido] Bandera -SkipAgentShield activa." -ForegroundColor Yellow
} else {
    $Npx = Get-Command npx -ErrorAction SilentlyContinue
    if ($Npx) {
        Push-Location $Root
        try {
            & cmd /c "npx -y ecc-agentshield scan"
        } finally {
            Pop-Location
        }
    } else {
        Write-Warning "npx no encontrado en PATH; no se pudo ejecutar AgentShield."
    }
}

if ($ErrorsFound -gt 0) {
    throw "Auditoria finalizada con $ErrorsFound errores de formato en skills."
}
Write-Host "`nAuditoria completada." -ForegroundColor Cyan
