#Requires -Version 5.1
[CmdletBinding()]
param(
    [string]$HandoffPath = "",
    [switch]$Help
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

if ($Help) {
    Write-Host @"
Uso: validate-handoff.ps1 [-HandoffPath <ruta>] [-Help]

Valida docs/HANDOFF.md comprobando:
1. Existencia y secciones obligatorias presentes.
2. Cero marcadores [COMPLETAR], [TODO] o TBD pendientes.
3. Cero secretos, tokens o credenciales reales pegadas en el documento.
Retorna exit code 0 si es valido o 1 si falla.
"@
    exit 0
}

if ([string]::IsNullOrWhiteSpace($HandoffPath)) {
    $HandoffPath = Join-Path (Get-Location).Path "docs\HANDOFF.md"
}

if (-not (Test-Path $HandoffPath)) {
    Write-Error "No existe el archivo de handoff: $HandoffPath"
    exit 1
}

$Raw = Get-Content -Path $HandoffPath -Raw -Encoding UTF8
$Issues = @()

# 1. Secciones obligatorias
$RequiredHeadings = @(
    "## 1. Objetivo Actual",
    "## 2. Completado y Verificado",
    "## 3. Decisiones Técnicas Tomadas",
    "## 4. Enfoques Probados que Fallaron",
    "## 5. Bloqueos, Riesgos y Pendientes Conocidos",
    "## 6. Siguientes Pasos Exactos"
)

foreach ($Heading in $RequiredHeadings) {
    if ($Raw -notmatch [regex]::Escape($Heading)) {
        $Issues += "Falta seccion obligatoria: $Heading"
    }
}

# 2. Cero placeholders sin rellenar
$PlaceholderPatterns = @(
    '\[COMPLETAR',
    '\[TODO\]',
    '(?m)\bTBD\b',
    '\[skill\]',
    '\[Argon/Hydrogen\]'
)

foreach ($Pat in $PlaceholderPatterns) {
    if ($Raw -match $Pat) {
        $Issues += "Se encontro marcador sin completar que coincide con: $Pat"
    }
}

# 3. Escaneo de secretos y credenciales filtradas
$SecretPatterns = @(
    @{ Name = "PostHog Personal/Project Key"; Regex = 'ph[cx]_[A-Za-z0-9]{20,}' },
    @{ Name = "Resend API Key";               Regex = 're_[A-Za-z0-9_]{20,}' },
    @{ Name = "Neon API Key";                 Regex = 'napi_[A-Za-z0-9]{20,}' },
    @{ Name = "Stripe Live/Secret Key";       Regex = 'sk_(live|test)_[A-Za-z0-9]{16,}' },
    @{ Name = "GitHub Token";                 Regex = 'gh[pousr]_[A-Za-z0-9]{20,}' },
    @{ Name = "Google API Key";               Regex = 'AIza[0-9A-Za-z\-_]{35}' },
    @{ Name = "JWT Token";                    Regex = 'eyJ[A-Za-z0-9_-]{10,}\.eyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}' },
    @{ Name = "Postgres/Mongo URI con password"; Regex = '(postgres(ql)?|mongodb(\+srv)?)://[^:\s]+:[^@\s]{8,}@' },
    @{ Name = "Private Key PEM";              Regex = '-----BEGIN (RSA |EC |OPENSSH )?PRIVATE KEY-----' }
)

foreach ($Sec in $SecretPatterns) {
    if ($Raw -match $Sec.Regex) {
        $Issues += "CRITICO DE SEGURIDAD: Posible $($Sec.Name) detectado en HANDOFF.md"
    }
}

# 4. Control de concision (evitar handoffs gigantes que quemen tokens al retomar)
$EstTokens = [math]::Ceiling($Raw.Length / 4)
if ($EstTokens -gt 2500) {
    Write-Warning "HANDOFF.md es extenso (~$EstTokens tokens). Considera resumirlo por debajo de 1,500 tokens."
}

if ($Issues.Count -gt 0) {
    Write-Host "[FALLO] Validacion de HANDOFF.md rechazada:" -ForegroundColor Red
    foreach ($Iss in $Issues) {
        Write-Host "  - $Iss" -ForegroundColor Red
    }
    exit 1
}

Write-Host "[OK] HANDOFF.md valido (~$EstTokens tokens, 0 placeholders, 0 secretos)." -ForegroundColor Green
exit 0
