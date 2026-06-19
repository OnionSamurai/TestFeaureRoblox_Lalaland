# Verify architecture + coding-practice skills are registered.
# Run from repo root: .cursor/skills/assistant/guideline-skills-sync/scripts/verify-guideline-skills.ps1

$ErrorActionPreference = "Stop"
$repoRoot = Resolve-Path (Join-Path $PSScriptRoot "..\..\..\..\..")
Set-Location $repoRoot

$folders = @(
    ".cursor/skills/architecture",
    ".cursor/skills/coding-practice"
)

$readmePath = ".cursor/skills/README.md"
$registryPath = "Devlog/Guideline/Guideline-Skills-Registry.md"
$readme = Get-Content $readmePath -Raw
$registry = Get-Content $registryPath -Raw

$diskNames = [System.Collections.Generic.List[string]]::new()
$fail = $false

foreach ($folder in $folders) {
    $skillFiles = Get-ChildItem -Path $folder -Recurse -Filter "SKILL.md"
    foreach ($file in $skillFiles) {
        $content = Get-Content $file.FullName -Raw
        if ($content -match '(?m)^name:\s*([a-z0-9-]+)') {
            $name = $Matches[1]
            [void]$diskNames.Add($name)

            if ($readme -notmatch "`|$name`|") {
                Write-Host "FAIL: README missing row for '$name' ($($file.FullName))" -ForegroundColor Red
                $fail = $true
            }
            if ($registry -notmatch "`|$name`|") {
                Write-Host "FAIL: Registry missing row for '$name' ($($file.FullName))" -ForegroundColor Red
                $fail = $true
            }
        } else {
            Write-Host "FAIL: No name in frontmatter: $($file.FullName)" -ForegroundColor Red
            $fail = $true
        }
    }
}

# Orphan registry rows (inventory tables only — path column must cite architecture/ or coding-practice/)
$registryMatches = [regex]::Matches($registry, '\|\s*`([a-z0-9-]+)`\s*\|\s*`(?:architecture|coding-practice)/')
foreach ($m in $registryMatches) {
    $regName = $m.Groups[1].Value
    if ($diskNames -notcontains $regName) {
        Write-Host "WARN: Registry lists '$regName' but no SKILL.md found on disk" -ForegroundColor Yellow
    }
}

if (-not $fail) {
    Write-Host "OK: $($diskNames.Count) guideline skills - README and registry aligned." -ForegroundColor Green
    exit 0
}
exit 1
