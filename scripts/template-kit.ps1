#Requires -Version 5.1
<#
.SYNOPSIS
  Sync vendor/StarterKit with the RBXTemplate remote (bidirectional).

.DESCRIPTION
  -Pull         Fetch kit remote and replace vendor/StarterKit from remote main.
  -PushBack     Branch from kit remote main, copy only vendor/StarterKit (+ optional meta), push branch.
  -MergeToMain  With -PushBack: also fast-forward RBXTemplate main (skip PR) and delete the topic branch.

  Self-update: on every Pull/PushBack this script refreshes itself from remote main and
  re-runs so MetaPaths always come from the template tip (not a stale game copy).
  Prefer .\scripts\kit-bootstrap.ps1 when the local script is too old to self-update.
  When *this* script has local commits newer than template tip, use -SkipSelfUpdate for that PushBack
  so an older remote copy is not re-run (unknown params like -MergeToMain would fail).

  In a game repo, add remote:
    git remote add template https://github.com/OnionSamurai/RBXTemplate.git
    git remote set-url --push template DISABLED

  Inside RBXTemplate itself, remote "origin" is used when "template" is missing.

.EXAMPLE
  .\scripts\kit-bootstrap.ps1 -Pull -IncludeMeta
  .\scripts\template-kit.ps1 -Pull
  .\scripts\template-kit.ps1 -PushBack -Topic vfx-fix
  .\scripts\template-kit.ps1 -PushBack -Topic vfx-fix -IncludeMeta -MergeToMain
#>
[CmdletBinding()]
param(
	[switch]$Pull,
	[switch]$PushBack,
	[string]$Topic = "",
	[switch]$IncludeMeta,
	# After PushBack branch push: ff-push that tip to main and delete the remote topic branch.
	[switch]$MergeToMain,
	# Set by self-update / kit-bootstrap after the script file was refreshed from remote.
	[switch]$SkipSelfUpdate
)

$ErrorActionPreference = "Stop"

if ($Pull -eq $PushBack) {
	throw "Specify exactly one of -Pull or -PushBack."
}
if ($MergeToMain -and -not $PushBack) {
	throw "-MergeToMain requires -PushBack."
}

function Get-RepoRoot {
	$root = git rev-parse --show-toplevel 2>$null
	if (-not $root) {
		throw "Not inside a git repository."
	}
	return $root.Trim()
}

function Get-KitRemote {
	$names = @(git remote)
	if ($names -contains "template") {
		return "template"
	}
	if ($names -contains "origin") {
		Write-Host "No remote 'template'; using 'origin' (template repo itself)."
		return "origin"
	}
	throw "No git remote 'template' or 'origin'. Add: git remote add template https://github.com/OnionSamurai/RBXTemplate.git"
}

function Ensure-PushDisabled([string]$Remote) {
	if ($Remote -ne "template") {
		return
	}
	$pushUrl = git remote get-url --push $Remote 2>$null
	if ($pushUrl -and $pushUrl -ne "DISABLED") {
		Write-Host "Setting push URL for 'template' to DISABLED (re-enabled only during PushBack)."
		git remote set-url --push $Remote DISABLED
	}
}

function Get-TemplatePushUrl {
	return "https://github.com/OnionSamurai/RBXTemplate.git"
}

function Test-RemotePathExists([string]$Ref, [string]$Path) {
	# PowerShell Stop + git stderr would otherwise abort the script on missing paths.
	$prev = $ErrorActionPreference
	$ErrorActionPreference = "Continue"
	git cat-file -e "${Ref}:${Path}" 2>$null | Out-Null
	$ok = ($LASTEXITCODE -eq 0)
	$ErrorActionPreference = $prev
	return $ok
}

function Get-RemoteBlobHash([string]$Ref, [string]$Path) {
	$prev = $ErrorActionPreference
	$ErrorActionPreference = "Continue"
	$hash = (git rev-parse "${Ref}:${Path}" 2>$null | Out-String).Trim()
	$ok = ($LASTEXITCODE -eq 0)
	$ErrorActionPreference = $prev
	if (-not $ok) {
		return $null
	}
	return $hash
}

function Invoke-SelfUpdateAndRerun([string]$RemoteRef) {
	if ($SkipSelfUpdate) {
		return
	}
	$scriptRel = "scripts/template-kit.ps1"
	$remoteHash = Get-RemoteBlobHash $RemoteRef $scriptRel
	if (-not $remoteHash) {
		Write-Host "Warning: $scriptRel missing on $RemoteRef; continuing with local script."
		return
	}
	$localPath = Join-Path (Get-Location) $scriptRel
	$localHash = $null
	if (Test-Path $localPath) {
		$localHash = (git hash-object $localPath).Trim()
	}
	if ($localHash -eq $remoteHash) {
		return
	}

	Write-Host "Sync script outdated vs $RemoteRef - updating and re-running..."
	git checkout $RemoteRef -- $scriptRel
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
	& $localPath @reArgs
	exit $LASTEXITCODE
}

$KitPaths = @(
	"vendor/StarterKit"
)

# Authoritative on template tip - only used AFTER self-update (or -SkipSelfUpdate).
$MetaPaths = @(
	"Devlog/Kit",
	".cursor/rules/kit",
	".cursor/skills/kit",
	"scripts/template-kit.ps1",
	"scripts/kit-bootstrap.ps1",
	"scripts/asset-catalog-sync.ps1"
)

$repoRoot = Get-RepoRoot
Set-Location $repoRoot

$remote = Get-KitRemote
$remoteRef = "$remote/main"

if ($Pull) {
	Ensure-PushDisabled $remote
	Write-Host "Fetching $remote ..."
	git fetch $remote
	$null = git rev-parse --verify $remoteRef 2>$null
	if ($LASTEXITCODE -ne 0) {
		throw "Missing $remoteRef after fetch."
	}

	Invoke-SelfUpdateAndRerun $remoteRef

	Write-Host "Updating vendor/StarterKit from $remoteRef ..."
	git checkout $remoteRef -- vendor/StarterKit
	if ($IncludeMeta) {
		foreach ($p in $MetaPaths) {
			if (Test-RemotePathExists $remoteRef $p) {
				Write-Host "  meta: $p"
				git checkout $remoteRef -- $p
			}
			else {
				Write-Host "  skip (not on $remoteRef): $p"
			}
		}
	}

	Write-Host "Done. Review changes, then commit on your game branch if desired."
	git status -sb -- vendor/StarterKit
	exit 0
}

if ($PushBack) {
	if (-not $Topic) {
		$Topic = Get-Date -Format "yyyyMMdd-HHmm"
	}
	$branchName = "template-back/$Topic"
	$startBranch = (git branch --show-current).Trim()
	if (-not $startBranch) {
		throw "Detached HEAD - checkout a branch before PushBack."
	}

	Write-Host "Fetching $remote ..."
	git fetch $remote
	$null = git rev-parse --verify $remoteRef 2>$null
	if ($LASTEXITCODE -ne 0) {
		throw "Missing $remoteRef after fetch."
	}

	# Refresh tooling before deciding what to export (current MetaPaths).
	Invoke-SelfUpdateAndRerun $remoteRef

	$pathsToExport = @($KitPaths)
	if ($IncludeMeta) {
		$pathsToExport += $MetaPaths
	}
	foreach ($p in $pathsToExport) {
		if (-not (Test-Path (Join-Path $repoRoot $p))) {
			throw "Missing path to export: $p"
		}
	}

	$exportCommit = (git rev-parse HEAD).Trim()
	Write-Host "Creating $branchName from $remoteRef (export from $exportCommit) ..."
	git checkout -B $branchName $remoteRef

	try {
		foreach ($p in $pathsToExport) {
			git checkout $exportCommit -- $p
		}
		git add -- $pathsToExport
		$status = git status --porcelain -- $pathsToExport
		if (-not $status) {
			Write-Host "No kit changes vs $remoteRef. Nothing to push."
			git checkout $startBranch
			exit 0
		}

		$metaNote = ""
		if ($IncludeMeta) {
			$metaNote = " + meta docs/scripts"
		}
		$msg = "Sync StarterKit vendor from game ($Topic).`n`nExport vendor/StarterKit$metaNote only."
		git commit -m $msg

		$pushRemote = $remote
		if ($remote -eq "template") {
			git remote set-url --push template (Get-TemplatePushUrl)
		}
		try {
			git push -u $pushRemote "HEAD:refs/heads/$branchName"
			Write-Host ""
			Write-Host "Pushed branch '$branchName'."

			if ($MergeToMain) {
				Write-Host "Merging to main (fast-forward only, no PR) ..."
				git push $pushRemote "HEAD:refs/heads/main"
				if ($LASTEXITCODE -ne 0) {
					throw "Fast-forward to main failed (main moved, or non-ff history). Branch is still on remote: $branchName - open a PR or rebase."
				}
				Write-Host "Updated remote main."
				Write-Host "Deleting remote branch '$branchName' ..."
				git push $pushRemote --delete $branchName
				if ($LASTEXITCODE -ne 0) {
					Write-Host "Warning: could not delete remote branch '$branchName' (main already updated)."
				}
				else {
					Write-Host "Deleted remote branch '$branchName'."
				}
			}
			else {
				Write-Host "Open a PR into RBXTemplate main: https://github.com/OnionSamurai/RBXTemplate/compare/main...$branchName"
				Write-Host "Or re-run with -MergeToMain to land on main without a PR."
			}
		}
		finally {
			if ($remote -eq "template") {
				git remote set-url --push template DISABLED
			}
		}
	}
	finally {
		Write-Host "Returning to $startBranch ..."
		git checkout $startBranch
	}

	exit 0
}
