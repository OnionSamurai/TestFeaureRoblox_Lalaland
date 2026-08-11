# Verify project skills are registered in route shards (+ guideline registry for architecture/coding-practice).
# Run from repo root:
#   .cursor/skills/kit/assistant/meta/guideline-skills-sync/scripts/verify-guideline-skills.ps1

$ErrorActionPreference = "Stop"
# scripts → guideline-skills-sync → meta → assistant → kit → skills → .cursor → repo (7 levels)
$repoRoot = Resolve-Path (Join-Path $PSScriptRoot "..\..\..\..\..\..\..")
Set-Location $repoRoot

$skillsKit = ".cursor/skills/kit"

$categoryFolders = @{
	"architecture"    = "$skillsKit/architecture"
	"coding-practice" = "$skillsKit/coding-practice"
	"features"        = "$skillsKit/features"
	"devlog"          = "$skillsKit/devlog"
	"assistant"       = "$skillsKit/assistant"
}

$readmePath = "$skillsKit/README.md"
$registryPath = "Devlog/Kit/Guideline/Guideline-Skills-Registry.md"
$routeDir = "$skillsKit/_route"
$readme = Get-Content $readmePath -Raw
$registry = Get-Content $registryPath -Raw

$routeTextByCategory = @{}
$allRouteNames = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
$fail = $false

foreach ($cat in $categoryFolders.Keys) {
	$shardPath = Join-Path $routeDir "$cat.yaml"
	if (-not (Test-Path $shardPath)) {
		Write-Host "FAIL: Missing route shard $shardPath" -ForegroundColor Red
		$fail = $true
		continue
	}
	$text = Get-Content $shardPath -Raw
	$routeTextByCategory[$cat] = $text
	foreach ($m in [regex]::Matches($text, '(?m)^\s*-\s*name:\s*([a-z0-9-]+)\s*$')) {
		[void]$allRouteNames.Add($m.Groups[1].Value)
	}
}

$diskNames = [System.Collections.Generic.List[string]]::new()
$guidelineDiskNames = [System.Collections.Generic.List[string]]::new()

foreach ($cat in $categoryFolders.Keys) {
	$folder = $categoryFolders[$cat]
	if (-not (Test-Path $folder)) { continue }

	$skillFiles = Get-ChildItem -Path $folder -Recurse -Filter "SKILL.md"
	foreach ($file in $skillFiles) {
		$content = Get-Content $file.FullName -Raw
		if ($content -match '(?m)^name:\s*([a-z0-9-]+)') {
			$name = $Matches[1]
			[void]$diskNames.Add($name)

			$rel = $file.FullName.Substring((Resolve-Path $skillsKit).Path.Length).TrimStart('\', '/') -replace '\\', '/'
			$shard = $routeTextByCategory[$cat]
			if (-not $shard) {
				Write-Host "FAIL: No shard loaded for category '$cat' ($name)" -ForegroundColor Red
				$fail = $true
				continue
			}

			if ($shard -notmatch "(?m)^\s*-\s*name:\s*$([regex]::Escape($name))\s*$") {
				Write-Host "FAIL: Route shard '$cat.yaml' missing name '$name' ($rel)" -ForegroundColor Red
				$fail = $true
			} else {
				$bodyMatch = [regex]::Match(
					$shard,
					"(?ms)-\s*name:\s*$([regex]::Escape($name))\s*\r?\n(?:\s+[^\r\n]+\r?\n)*?\s*body:\s*([^\r\n]+)"
				)
				if ($bodyMatch.Success) {
					$bodyRel = $bodyMatch.Groups[1].Value.Trim()
					$bodyFull = Join-Path $skillsKit $bodyRel
					if (-not (Test-Path $bodyFull)) {
						Write-Host "FAIL: Route body missing for '$name': $bodyRel (under $skillsKit)" -ForegroundColor Red
						$fail = $true
					}
				} else {
					Write-Host "FAIL: Route row for '$name' has no body: field in $cat.yaml" -ForegroundColor Red
					$fail = $true
				}
			}

			if ($readme -notmatch "`|$name`|") {
				Write-Host "FAIL: README missing row for '$name' ($rel)" -ForegroundColor Red
				$fail = $true
			}

			if ($cat -eq "architecture" -or $cat -eq "coding-practice") {
				[void]$guidelineDiskNames.Add($name)
				if ($registry -notmatch "`|$name`|") {
					Write-Host "FAIL: Registry missing row for '$name' ($rel)" -ForegroundColor Red
					$fail = $true
				}
			}
		} else {
			Write-Host "FAIL: No name in frontmatter: $($file.FullName)" -ForegroundColor Red
			$fail = $true
		}
	}
}

foreach ($routeName in $allRouteNames) {
	if ($diskNames -notcontains $routeName) {
		Write-Host "WARN: Route lists '$routeName' but no SKILL.md found on disk" -ForegroundColor Yellow
	}
}

$registryMatches = [regex]::Matches($registry, '\|\s*`([a-z0-9-]+)`\s*\|\s*`(?:architecture|coding-practice)/')
foreach ($m in $registryMatches) {
	$regName = $m.Groups[1].Value
	if ($guidelineDiskNames -notcontains $regName) {
		Write-Host "WARN: Registry lists '$regName' but no guideline SKILL.md found on disk" -ForegroundColor Yellow
	}
}

if (-not $fail) {
	Write-Host "OK: $($diskNames.Count) skills - route shards + README aligned; $($guidelineDiskNames.Count) guideline skills also in registry." -ForegroundColor Green
	exit 0
}
exit 1
