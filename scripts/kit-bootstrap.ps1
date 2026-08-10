#Requires -Version 5.1
<#
.SYNOPSIS
  Stable entry for kit sync - always refreshes template-kit.ps1 from remote, then delegates.

.DESCRIPTION
  This file intentionally has NO MetaPaths list. It only:
    1) fetch kit remote
    2) checkout scripts/template-kit.ps1 from remote main
    3) run that script with the same switches

  Use this when a game still has an ancient template-kit.ps1 that cannot self-update
  (e.g. crashes on renamed meta paths). Day-to-day, template-kit.ps1 also self-updates.

.EXAMPLE
  .\scripts\kit-bootstrap.ps1 -Pull -IncludeMeta
  .\scripts\kit-bootstrap.ps1 -PushBack -Topic vfx-fix
  .\scripts\kit-bootstrap.ps1 -PushBack -Topic vfx-fix -IncludeMeta -MergeToMain
#>
[CmdletBinding()]
param(
	[switch]$Pull,
	[switch]$PushBack,
	[string]$Topic = "",
	[switch]$IncludeMeta,
	[switch]$MergeToMain
)

$ErrorActionPreference = "Stop"

if ($Pull -eq $PushBack) {
	throw "Specify exactly one of -Pull or -PushBack."
}
if ($MergeToMain -and -not $PushBack) {
	throw "-MergeToMain requires -PushBack."
}

$root = git rev-parse --show-toplevel 2>$null
if (-not $root) {
	throw "Not inside a git repository."
}
Set-Location $root.Trim()

$names = @(git remote)
if ($names -contains "template") {
	$remote = "template"
}
elseif ($names -contains "origin") {
	$remote = "origin"
}
else {
	throw "No git remote 'template' or 'origin'."
}

$remoteRef = "$remote/main"
$scriptRel = "scripts/template-kit.ps1"

Write-Host "Fetching $remote ..."
git fetch $remote
$null = git rev-parse --verify $remoteRef 2>$null
if ($LASTEXITCODE -ne 0) {
	throw "Missing $remoteRef after fetch."
}

Write-Host "Refreshing $scriptRel from $remoteRef ..."
git checkout $remoteRef -- $scriptRel

$delegate = Join-Path (Get-Location) $scriptRel
$reArgs = @{ SkipSelfUpdate = $true }
if ($Pull) {
	$reArgs.Pull = $true
}
if ($PushBack) {
	$reArgs.PushBack = $true
	if ($Topic) {
		$reArgs.Topic = $Topic
	}
}
if ($IncludeMeta) {
	$reArgs.IncludeMeta = $true
}
if ($MergeToMain) {
	$reArgs.MergeToMain = $true
}

& $delegate @reArgs
exit $LASTEXITCODE
