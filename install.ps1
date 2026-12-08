# AI Agent Skills Library - Windows PowerShell installer
# Version-Timestamp: 2026-12-08 09:37:08 AST
#
# Usage:
#   iwr -useb https://raw.githubusercontent.com/newmindsgroup/ai-agent-skills-library/main/install.ps1 | iex
#   & ([scriptblock]::Create((iwr -useb ...))) -Skill newsletter-drafter
#   & ([scriptblock]::Create((iwr -useb ...))) -Bundle codex-essentials
#   & ([scriptblock]::Create((iwr -useb ...))) -Search "business model"
#   & ([scriptblock]::Create((iwr -useb ...))) -Quarantine
#   & ([scriptblock]::Create((iwr -useb ...))) -QuarantineSearch "stripe"
#   & ([scriptblock]::Create((iwr -useb ...))) -List
#   & ([scriptblock]::Create((iwr -useb ...))) -DryRun -Bundle agent-foundation
#   & ([scriptblock]::Create((iwr -useb ...))) -Tool codex -Scope project -Force -Skill newsletter-drafter

param(
    [string[]]$Skill = @(),
    [ValidateSet("", "project", "global")]
    [string]$Scope = "",
    [ValidateSet("", "claude-code", "cursor", "codex", "windsurf", "opencode", "antigravity")]
    [string]$Tool = "",
    [string]$Bundle = "",
    [string]$Category = "",
    [string]$Search = "",
    [string]$QuarantineSearch = "",
    [switch]$List,
    [switch]$Bundles,
    [switch]$Categories,
    [switch]$Quarantine,
    [switch]$DryRun,
    [switch]$Force,
    [switch]$Update,
    [switch]$All
)

$ErrorActionPreference = "Stop"
$RepoUrl = if ($env:REPO_URL) { $env:REPO_URL } else { "https://github.com/newmindsgroup/ai-agent-skills-library" }
$TarUrl  = if ($env:TARBALL_URL) { $env:TARBALL_URL } else { "$RepoUrl/archive/refs/heads/main.zip" }

function Info($m) { Write-Host "[info] $m" -ForegroundColor Cyan }
function Ok($m)   { Write-Host "[ ok ] $m" -ForegroundColor Green }
function Warn($m) { Write-Host "[warn] $m" -ForegroundColor Yellow }
function Err($m)  { Write-Host "[err ] $m" -ForegroundColor Red }

if ($Update) {
    $Force = $true
}

function Get-ArchiveRoot($tmp) {
    $roots = @(Get-ChildItem $tmp -Directory -Recurse | Where-Object {
        Test-Path (Join-Path $_.FullName "dist\skills")
    })
    if ($roots.Count -gt 0) {
        return $roots[0].FullName
    }

    $legacy = @(Get-ChildItem $tmp -Directory -Recurse | Where-Object {
        Test-Path (Join-Path $_.FullName "skills")
    })
    if ($legacy.Count -gt 0) {
        return $legacy[0].FullName
    }

    return $null
}

function Read-IndexRows($indexTsv) {
    if (-not (Test-Path $indexTsv)) {
        return @()
    }
    return @(Import-Csv -Path $indexTsv -Delimiter "`t")
}

function List-Skills($rows, $srcDir) {
    if ($rows.Count -gt 0) {
        $rows | Sort-Object name | ForEach-Object {
            "{0,-36} {1,-38} {2}" -f $_.name, $_.category, $_.description
        }
    } else {
        Get-ChildItem $srcDir -Directory | Sort-Object Name | Select-Object -ExpandProperty Name
    }
}

function List-Categories($rows) {
    if ($rows.Count -eq 0) {
        Warn "Category index not available in this archive."
        return
    }
    $rows | Group-Object category | Sort-Object Count -Descending | ForEach-Object {
        "{0,5}  {1}" -f $_.Count, $_.Name
    }
}

function List-Bundles($bundlesDir) {
    if (-not (Test-Path $bundlesDir)) {
        Warn "Bundle index not available in this archive."
        return
    }
    Get-ChildItem $bundlesDir -Filter "*.txt" | Sort-Object Name | ForEach-Object {
        $count = (Get-Content $_.FullName | Where-Object { $_.Trim() -ne "" }).Count
        "{0,-28} {1} skills" -f $_.BaseName, $count
    }
}

function Search-Skills($rows, $query, $srcDir) {
    $needle = $query.ToLowerInvariant()
    if ($rows.Count -gt 0) {
        $rows | Where-Object {
            ($_.name + " " + $_.category + " " + $_.source_slug + " " + $_.source_label + " " + $_.trust_level + " " + $_.bundles + " " + $_.description).ToLowerInvariant().Contains($needle)
        } | Sort-Object name | ForEach-Object {
            "{0,-36} {1,-38} {2}" -f $_.name, $_.category, $_.description
        }
    } else {
        Get-ChildItem $srcDir -Directory | Where-Object { $_.Name -like "*$query*" } | Sort-Object Name | Select-Object -ExpandProperty Name
    }
}

function List-Quarantine($rows) {
    if ($rows.Count -eq 0) {
        Warn "Quarantine index not available in this archive."
        return
    }
    $rows | Sort-Object name | ForEach-Object {
        "{0,-36} {1,-30} {2}" -f $_.name, $_.status, $_.reason
    }
}

function Search-Quarantine($rows, $query) {
    if ($rows.Count -eq 0) {
        Warn "Quarantine index not available in this archive."
        return
    }
    $needle = $query.ToLowerInvariant()
    $rows | Where-Object {
        ($_.name + " " + $_.status + " " + $_.source_slug + " " + $_.original_path + " " + $_.quarantine_path + " " + $_.reason).ToLowerInvariant().Contains($needle)
    } | Sort-Object name | ForEach-Object {
        "{0,-36} {1,-30} {2}" -f $_.name, $_.status, $_.reason
    }
}

function Find-QuarantineSkill($rows, $name) {
    if ($rows.Count -eq 0) {
        return $null
    }
    return @($rows | Where-Object { $_.name -eq $name } | Select-Object -First 1)
}

function Skills-ForCategory($rows, $category) {
    if ($rows.Count -eq 0) {
        throw "Category filtering requires dist\skills-index.tsv."
    }
    return @($rows | Where-Object { $_.category -eq $category } | Sort-Object name | Select-Object -ExpandProperty name)
}

function Skills-ForBundle($bundlesDir, $bundle) {
    if ($bundle -cnotmatch '^[a-z0-9][a-z0-9-]*$') { throw "Invalid bundle name." }
    $bundleFile = Join-Path $bundlesDir "$bundle.txt"
    if (-not (Test-Path $bundleFile)) {
        Err "Unknown bundle: $bundle"
        Info "Available bundles:"
        List-Bundles $bundlesDir
        exit 1
    }
    return @(Get-Content $bundleFile | Where-Object { $_.Trim() -ne "" })
}

# Download
try {
$tmp = Join-Path $env:TEMP ("ai-skills-" + [guid]::NewGuid())
New-Item -ItemType Directory -Path $tmp | Out-Null
$zipPath = Join-Path $tmp "main.zip"
Info "Downloading skills archive..."
Invoke-WebRequest -Uri $TarUrl -OutFile $zipPath -UseBasicParsing
Expand-Archive -Path $zipPath -DestinationPath $tmp -Force

$archiveRoot = Get-ArchiveRoot $tmp
if (-not $archiveRoot) {
    Err "Could not locate dist\skills in archive."
    exit 1
}

$srcDir = Join-Path $archiveRoot "dist\skills"
if (-not (Test-Path $srcDir)) {
    $srcDir = Join-Path $archiveRoot "skills"
}
if (-not (Test-Path $srcDir)) {
    Err "Could not locate installable skills in archive."
    exit 1
}

$indexTsv = Join-Path $archiveRoot "dist\skills-index.tsv"
$quarantineTsv = Join-Path $archiveRoot "dist\quarantine-index.tsv"
$bundlesDir = Join-Path $archiveRoot "dist\bundles"
$rows = Read-IndexRows $indexTsv
$quarantineRows = Read-IndexRows $quarantineTsv
$retirementTsv = Join-Path $archiveRoot "dist\retirement-index.tsv"
if (-not (Test-Path $retirementTsv)) { throw "Archive lacks retirement policy. Use a current release." }
$retirementRows = Read-IndexRows $retirementTsv
if ((Get-Content $retirementTsv -First 1) -cne "name`tsource_slug`ttools`tstatus`treason") { throw "Invalid retirement policy header." }
if ($retirementRows.Count -eq 0) { throw "Empty retirement policy." }
$seenRetirements = @{}
foreach ($rule in $retirementRows) {
    if ($rule.name -cnotmatch '^[a-z0-9][a-z0-9-]*$' -or $rule.source_slug -cnotmatch '^(\*|[a-z0-9][a-z0-9-]*)$' -or
        -not $rule.tools -or ($rule.source_slug -eq '*' -and $rule.tools -ne 'claude-code') -or
        -not $rule.reason -or $rule.status -cnotmatch '^(retired|quarantine)$' -or $seenRetirements.ContainsKey($rule.name)) {
        throw "Invalid retirement policy."
    }
    foreach ($ruleTool in ($rule.tools -split ',')) {
        if ($ruleTool -cnotmatch '^(\*|claude-code|codex|cursor|windsurf|opencode|antigravity)$') { throw "Invalid retirement tool." }
    }
    $seenRetirements[$rule.name] = $true
}
function Get-RetirementRules($name, $targetTool) {
    $sourceRow = @($rows | Where-Object { $_.name -eq $name })
    return @($retirementRows | Where-Object {
        $_.name -eq $name -and ($sourceRow.Count -eq 0 -or $_.source_slug -eq '*' -or $_.source_slug -eq $sourceRow[0].source_slug) -and
        (($_.tools -split ',') -contains '*' -or ($_.tools -split ',') -contains $targetTool)
    })
}


if ($Categories) {
    Write-Host ""
    Write-Host "Categories"
    List-Categories $rows
    Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
    exit 0
}

if ($Bundles) {
    Write-Host ""
    Write-Host "Starter packs"
    List-Bundles $bundlesDir
    Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
    exit 0
}

if ($List) {
    Write-Host ""
    Write-Host "Skills"
    List-Skills $rows $srcDir
    Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
    exit 0
}

if ($Quarantine) {
    Write-Host ""
    Write-Host "Quarantined and gated skills"
    List-Quarantine $quarantineRows
    Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
    exit 0
}

if ($QuarantineSearch) {
    Write-Host ""
    Write-Host "Quarantine results for `"$QuarantineSearch`""
    Search-Quarantine $quarantineRows $QuarantineSearch
    Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
    exit 0
}

if ($Search -and $Skill.Count -eq 0 -and -not $Bundle -and -not $Category) {
    Write-Host ""
    Write-Host "Search results for `"$Search`""
    Search-Skills $rows $Search $srcDir
    Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
    exit 0
}

$skills = @()
if ($Bundle) {
    $selection = @(Skills-ForBundle $bundlesDir $Bundle)
    if ($selection.Count -eq 0) { throw "Bundle selects no skills." }
    $skills += $selection
}
if ($Category) {
    $selection = @(Skills-ForCategory $rows $Category)
    if ($selection.Count -eq 0) { throw "Category selects no skills." }
    $skills += $selection
}
if ($Skill.Count -gt 0) {
    $skills += $Skill
}
if ($skills.Count -eq 0) {
    if (-not $All) {
        throw "Select skills, -Bundle, or -Category. Bulk installation requires -All."
    }
    $skills = Get-ChildItem $srcDir -Directory | Sort-Object Name | Select-Object -ExpandProperty Name
}

$skills = @($skills | Where-Object { $_.Trim() -ne "" } | Select-Object -Unique)
foreach ($s in $skills) {
    if ($s -cnotmatch '^[a-z0-9][a-z0-9-]*$') { throw "Invalid skill name: $s" }
    $globalRule = @(Get-RetirementRules $s '*')
    if ($globalRule.Count -gt 0) {
        if ($Skill -contains $s) { throw "Retired skill: $s. $($globalRule[0].reason)" }
        continue
    }
    if (-not (Test-Path (Join-Path (Join-Path $srcDir $s) "SKILL.md"))) {
        $blocked = Find-QuarantineSkill $quarantineRows $s
        if ($blocked) {
            Err "Skill blocked by safety policy: $s"
            Info "Status: $($blocked.status)"
            Info "Reason: $($blocked.reason)"
            Info "Use -QuarantineSearch `"$s`" or read docs/SKILLS-SAFETY.md for review and reinstatement rules."
            exit 1
        }
        Err "Skill not found: $s"
        Info "Try -Search `"$s`" or -List."
        exit 1
    }
}

Info "Skills selected: $($skills.Count)"
if ($skills.Count -le 30) {
    $skills | ForEach-Object { Write-Host "  - $_" }
}

# Detect tools
function Detect-Tools {
    $found = @()
    if (Test-Path ".claude")   { $found += "claude-code:project" }
    if (Test-Path ".cursor")   { $found += "cursor:project" }
    if (Test-Path "AGENTS.md") { $found += "codex:project" }
    if (Test-Path ".codex")    { $found += "codex:project" }
    if (Test-Path ".windsurf") { $found += "windsurf:project" }
    if (Test-Path ".opencode") { $found += "opencode:project" }
    if (Test-Path ".agent")    { $found += "antigravity:project" }

    if ($found.Count -eq 0) {
        if (Test-Path "$env:USERPROFILE\.claude")            { $found += "claude-code:global" }
        if (Test-Path "$env:USERPROFILE\.cursor")            { $found += "cursor:global" }
        if (Test-Path "$env:USERPROFILE\.codex")             { $found += "codex:global" }
        if (Test-Path "$env:APPDATA\opencode")               { $found += "opencode:global" }
        if (Test-Path "$env:USERPROFILE\.gemini\antigravity") { $found += "antigravity:global" }
    }
    return ($found | Select-Object -Unique)
}

if ($Tool) {
    $effective = if ($Scope) { $Scope } else { "project" }
    $tools = @("${Tool}:${effective}")
} else {
    $tools = Detect-Tools
}

if ($tools.Count -eq 0) {
    Warn "No supported IDE detected. Re-run with -Tool <name> -Scope project|global."
    exit 2
}

Info ("Detected: " + ($tools -join ", "))

function Target-Dir($tool, $scope) {
    switch ("${tool}:${scope}") {
        "claude-code:project" { return ".claude\skills" }
        "claude-code:global"  { return "$env:USERPROFILE\.claude\skills" }
        "cursor:project"      { return ".cursor\skills" }
        "cursor:global"       { return "$env:USERPROFILE\.cursor\skills" }
        "codex:project"       { return "skills" }
        "codex:global"        { return "$env:USERPROFILE\.codex\skills" }
        "windsurf:project"    { return ".windsurf\skills" }
        "windsurf:global"     { return "$env:USERPROFILE\.windsurf\skills" }
        "opencode:project"    { return ".opencode\skills" }
        "opencode:global"     { return "$env:APPDATA\opencode\skills" }
        "antigravity:project" { return ".agent\skills" }
        "antigravity:global"  { return "$env:USERPROFILE\.gemini\antigravity\skills" }
    }
    return $null
}

# Preflight every destination before copying any files.
$plans = @{}
foreach ($t in $tools) {
    $targetTool = ($t -split ':')[0]
    $allowed = @()
    foreach ($s in $skills) {
        $blocked = @(Get-RetirementRules $s $targetTool)
        if ($blocked.Count -gt 0) {
            if ($Skill -contains $s) { throw "Retired for ${targetTool}: $s. $($blocked[0].reason)" }
            Warn "Skipping $s for ${targetTool}: $($blocked[0].reason)"
        } else {
            $allowed += $s
        }
    }
    $plans[$targetTool] = @($allowed)
}

if ($DryRun) {
    Write-Host ""
    Write-Host "Dry run"
    foreach ($t in $tools) {
        $parts = $t -split ":"
        $toolName = $parts[0]
        $toolScope = if ($Scope) { $Scope } else { $parts[1] }
        $dest = Target-Dir $toolName $toolScope
        Info "Would install $($plans[$toolName].Count) skill(s) into $toolName ($toolScope) at $dest"
    }
    Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
    exit 0
}

$count = 0
foreach ($t in $tools) {
    $parts = $t -split ":"
    $toolName = $parts[0]
    $toolScope = if ($Scope) { $Scope } else { $parts[1] }
    $dest = Target-Dir $toolName $toolScope
    if (-not $dest) { Warn "Unknown tool: $toolName"; continue }

    $targetSkills = @($plans[$toolName])
    if ($targetSkills.Count -eq 0) { Info "No eligible skills for $toolName."; continue }
    Write-Host ""
    Info "Installing into $toolName ($toolScope) -> $dest"
    New-Item -ItemType Directory -Path $dest -Force | Out-Null
    foreach ($s in $targetSkills) {
        $target = Join-Path $dest $s
        if (Test-Path $target) {
            if ($Force) {
                Remove-Item $target -Recurse -Force
            } else {
                Warn "  $s already exists, skipping. Use -Force or -Update to reinstall."
                continue
            }
        }
        Copy-Item (Join-Path $srcDir $s) $target -Recurse
        Ok "  Installed $s"
        $count++
    }

    if ($toolName -eq "codex" -and $toolScope -eq "project" -and -not (Test-Path "AGENTS.md")) {
        $lines = @(
            "# AGENTS.md",
            "",
            "This project uses the AI Agent Skills Library ($RepoUrl).",
            "",
            'Skills live in `skills/`. Each skill is a folder with a `SKILL.md` file and optional `references/`, `scripts/`, and `assets/` directories. Apply the skill''s instructions when the user''s request matches the skill''s description.',
            "",
            "## Installed skills",
            ""
        )
        foreach ($s in $targetSkills) {
            $lines += "- [``$s``](skills/$s/SKILL.md)"
        }
        $lines += ""
        $lines += 'Read each skill''s `SKILL.md` frontmatter to know when to trigger it.'
        Set-Content -Path "AGENTS.md" -Value $lines -Encoding UTF8
        Ok "  Wrote AGENTS.md"
    }
}

Write-Host ""
Ok "$count skill(s) installed."
if ($Update) {
    Info "Update mode was enabled; existing selected skills were refreshed."
}
Info "Restart your IDE for skills to load."
Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue

} finally {
    if ($tmp -and (Test-Path $tmp)) { Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue }
}
