#Requires -Version 5.1
[CmdletBinding()]
param(
    [string]$PlanPath = "docs\04-specs\tasks",
    [string]$Repo,
    [string]$ProjectOwner,
    [int]$ProjectNumber = 0,
    [string]$Milestone,
    [switch]$DryRun,
    [switch]$Help
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

if ($Help) {
    Write-Host @"
Uso: sync-github-tasks.ps1 -Repo <owner/repo> [-PlanPath <archivo o carpeta>] [-ProjectOwner <owner> -ProjectNumber <n>] [-Milestone <titulo>] [-DryRun] [-Help]

Sincroniza los planes de tareas (docs/04-specs/tasks/*-tasks.md) con GitHub:
1. Lee cada '### <ID>: <titulo>' de la seccion '## 3.' y su modelo ([Opus]/[Sonnet]) y 'Depende de:'.
2. Lee la Issue de la historia padre de la linea '**Historia fuente:** ... Issue #N'.
3. Crea una Issue por tarea '[<ID>] <titulo>' (idempotente: si ya existe una con ese prefijo, la reutiliza).
   Etiquetas: type:task, model:<opus|sonnet> y las de la historia padre salvo type:* y model:*.
4. La vincula como sub-issue de la historia padre.
5. Si se indica el Project: la agrega con Status=Todo, Model=<modelo> y copia del padre los demas campos de seleccion (Epic, Priority, Day...).
6. Crea las dependencias 'blocked by' entre tareas segun 'Depende de:' (solo IDs de tareas del mismo lote).
-DryRun: solo parsea e imprime lo que haria, sin llamar a la API de escritura.
Requisitos: gh autenticado con los scopes 'repo' y 'project'. Setup unico del tablero: references/github-projects.md.
"@
    exit 0
}

function Invoke-Gh {
    param([string[]]$GhArgs)
    $out = & gh @GhArgs
    if ($LASTEXITCODE -ne 0) { throw "gh $($GhArgs[0..1] -join ' ') fallo (exit $LASTEXITCODE)" }
    return ($out -join "`n")
}

if (-not $Repo) { throw "Falta -Repo <owner/repo>. Usa -Help." }
if (($ProjectNumber -gt 0) -and (-not $ProjectOwner)) { throw "-ProjectNumber requiere -ProjectOwner." }

# --- 1. Parseo de planes ---
$Files = if (Test-Path $PlanPath -PathType Container) {
    Get-ChildItem -Path $PlanPath -Filter "*-tasks.md" | Sort-Object Name
} else { @(Get-Item $PlanPath) }

$Tasks = New-Object System.Collections.ArrayList
$IdPattern = '[A-Za-z0-9]+(?:-[A-Za-z0-9]+)*'
foreach ($File in $Files) {
    $Raw = Get-Content -Path $File.FullName -Raw -Encoding UTF8
    if ($Raw -notmatch 'Historia fuente:\*\*[^\r\n]*Issue #(\d+)') {
        Write-Warning "$($File.Name): sin 'Issue #N' en la linea 'Historia fuente'; se omite."
        continue
    }
    $Parent = [int]$Matches[1]
    $Section = [regex]::Match($Raw, '(?ms)^## 3\..*?(?=^## 4\.|\z)').Value
    $Blocks = [regex]::Split($Section, '(?m)^### ') | Select-Object -Skip 1
    foreach ($Block in $Blocks) {
        $Head = ($Block -split "`r?`n")[0].Trim()
        if ($Head -notmatch "^($IdPattern):\s+(.+)$") { continue }
        $Id = $Matches[1]; $Title = $Matches[2]
        $Model = if ($Block -match '`\[Opus\]`') { "Opus" } elseif ($Block -match '`\[Sonnet\]`') { "Sonnet" } else { throw "$($File.Name) $Id sin [Opus]/[Sonnet]" }
        $Deps = @()
        if ($Block -match '\*\*Depende de:\*\*([^\r\n]*)') { $Deps = @([regex]::Matches($Matches[1], $IdPattern) | ForEach-Object { $_.Value }) }
        [void]$Tasks.Add([pscustomobject]@{ Id = $Id; Title = $Title; Model = $Model; Deps = $Deps; Parent = $Parent; File = $File.Name })
    }
}
$KnownIds = @($Tasks | ForEach-Object { $_.Id })
foreach ($T in $Tasks) { $T.Deps = @($T.Deps | Where-Object { $KnownIds -contains $_ -and $_ -ne $T.Id } | Select-Object -Unique) }
Write-Host "Tareas parseadas: $($Tasks.Count) en $(@($Files).Count) archivo(s)." -ForegroundColor Cyan

if ($DryRun) {
    foreach ($T in $Tasks) { Write-Host ("  [{0}] {1} | {2} | padre #{3} | deps: {4}" -f $T.Id, $T.Title, $T.Model, $T.Parent, ($T.Deps -join ', ')) }
    exit 0
}

# --- 2. Contexto del Project ---
$Fields = $null; $Items = $null; $ProjectId = $null
if ($ProjectNumber -gt 0) {
    $ProjectId = Invoke-Gh @('project', 'view', "$ProjectNumber", '--owner', $ProjectOwner, '--format', 'json', '--jq', '.id')
    $Fields = (Invoke-Gh @('project', 'field-list', "$ProjectNumber", '--owner', $ProjectOwner, '--format', 'json')) | ConvertFrom-Json
    $Items = (Invoke-Gh @('project', 'item-list', "$ProjectNumber", '--owner', $ProjectOwner, '--format', 'json', '--limit', '500')) | ConvertFrom-Json
}
function Set-SelectField {
    param([string]$ItemId, [string]$FieldName, [string]$OptionName)
    $F = $Fields.fields | Where-Object { $_.name -eq $FieldName -and ($_.PSObject.Properties.Name -contains 'options') }
    if (-not $F) { return }
    $O = $F.options | Where-Object { $_.name -eq $OptionName }
    if (-not $O) { Write-Warning "Campo '$FieldName' sin opcion '$OptionName'"; return }
    [void](Invoke-Gh @('project', 'item-edit', '--id', $ItemId, '--project-id', $ProjectId, '--field-id', $F.id, '--single-select-option-id', $O.id))
}

# --- 3. Issues, sub-issues y campos ---
$Map = @{}
$TmpBody = [System.IO.Path]::GetTempFileName()
try {
    foreach ($T in $Tasks) {
        $Prefix = "[$($T.Id)]"
        $Existing = (Invoke-Gh @('issue', 'list', '--repo', $Repo, '--state', 'all', '--search', "$($T.Id) in:title", '--json', 'number,title', '--limit', '20')) | ConvertFrom-Json
        $Hit = @($Existing | Where-Object { $_.title.StartsWith($Prefix) }) | Select-Object -First 1
        $ParentInfo = (Invoke-Gh @('issue', 'view', "$($T.Parent)", '--repo', $Repo, '--json', 'labels,url')) | ConvertFrom-Json
        if ($Hit) {
            $Num = [int]$Hit.number
            Write-Host "  = #$Num $Prefix (ya existia)" -ForegroundColor DarkGray
        } else {
            $Labels = @('type:task', "model:$($T.Model.ToLower())") + @($ParentInfo.labels | ForEach-Object { $_.name } | Where-Object { $_ -notlike 'type:*' -and $_ -notlike 'model:*' })
            $Body = "**Task plan (source of truth):** ``$($T.File)`` > $($T.Id)`n`n**Story:** #$($T.Parent) | **Model:** $($T.Model) | **Depends on:** $(if ($T.Deps.Count) { $T.Deps -join ', ' } else { 'none' })`n`nFiles, contracts, required tests and the verification command live in the plan. One branch and one PR with ``Closes #<this issue>``."
            [System.IO.File]::WriteAllText($TmpBody, $Body, (New-Object System.Text.UTF8Encoding $false))
            $CreateArgs = @('issue', 'create', '--repo', $Repo, '--title', "$Prefix $($T.Title)", '--body-file', $TmpBody, '--label', ($Labels -join ','))
            if ($Milestone) { $CreateArgs += @('--milestone', $Milestone) }
            $Url = Invoke-Gh $CreateArgs
            $Num = [int]($Url.Trim() -split '/')[-1]
            Write-Host "  + #$Num $Prefix" -ForegroundColor Green
        }
        $DbId = Invoke-Gh @('api', "repos/$Repo/issues/$Num", '--jq', '.id')
        $Subs = Invoke-Gh @('api', "repos/$Repo/issues/$($T.Parent)/sub_issues", '--jq', '.[].number')
        if (-not (($Subs -split "`n") -contains "$Num")) {
            [void](Invoke-Gh @('api', '-X', 'POST', "repos/$Repo/issues/$($T.Parent)/sub_issues", '-F', "sub_issue_id=$DbId", '--silent'))
        }
        if ($ProjectId) {
            $IssueUrl = "https://github.com/$Repo/issues/$Num"
            $ItemId = Invoke-Gh @('project', 'item-add', "$ProjectNumber", '--owner', $ProjectOwner, '--url', $IssueUrl, '--format', 'json', '--jq', '.id')
            Set-SelectField $ItemId 'Status' 'Todo'
            Set-SelectField $ItemId 'Model' $T.Model
            $ParentItem = @($Items.items | Where-Object { $_.content.url -eq $ParentInfo.url }) | Select-Object -First 1
            if ($ParentItem) {
                foreach ($F in @($Fields.fields | Where-Object { $_.PSObject.Properties.Name -contains 'options' -and $_.name -notin @('Status', 'Model') })) {
                    $Key = $F.name.ToLower()
                    if ($ParentItem.PSObject.Properties.Name -contains $Key -and $ParentItem.$Key) { Set-SelectField $ItemId $F.name $ParentItem.$Key }
                }
            }
        }
        $Map[$T.Id] = @{ Number = $Num; DbId = $DbId }
    }
} finally { Remove-Item $TmpBody -ErrorAction SilentlyContinue }

# --- 4. Dependencias blocked-by ---
$DepOk = 0
foreach ($T in $Tasks) {
    if ($T.Deps.Count -eq 0) { continue }
    $Current = Invoke-Gh @('api', "repos/$Repo/issues/$($Map[$T.Id].Number)/dependencies/blocked_by", '--jq', '.[].number')
    foreach ($D in $T.Deps) {
        if (($Current -split "`n") -contains "$($Map[$D].Number)") { continue }
        [void](Invoke-Gh @('api', '-X', 'POST', "repos/$Repo/issues/$($Map[$T.Id].Number)/dependencies/blocked_by", '-F', "issue_id=$($Map[$D].DbId)", '--silent'))
        $DepOk++
    }
}
Write-Host "Listo: $($Tasks.Count) tareas sincronizadas, $DepOk dependencias nuevas." -ForegroundColor Cyan
