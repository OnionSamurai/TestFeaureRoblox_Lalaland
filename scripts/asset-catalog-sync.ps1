#Requires -Version 5.1
<#
.SYNOPSIS
  Generate Battle entity asset defs from CSV + per-game schema.json.

.DESCRIPTION
  Reads src/server/Battle/Data/_source/schema.json for required/optional columns,
  then syncs monsters.csv / summons.csv / core.csv into generated Luau modules.

  Customize columns per game by editing schema.json (not the script).

.EXAMPLE
  .\scripts\asset-catalog-sync.ps1
  .\scripts\asset-catalog-sync.ps1 -WhatIf
#>
[CmdletBinding()]
param(
	[switch]$WhatIf
)

$ErrorActionPreference = "Stop"

function Get-RepoRoot {
	$root = git rev-parse --show-toplevel 2>$null
	if (-not $root) {
		throw "Not inside a git repository."
	}
	return $root.Trim()
}

function ConvertTo-PascalCaseName {
	param([string]$Text)
	if ([string]::IsNullOrWhiteSpace($Text)) {
		return "Entity"
	}
	$parts = $Text -split '[-_:\s]+' | Where-Object { $_ -ne "" }
	$pascal = ($parts | ForEach-Object {
		if ($_.Length -eq 1) { $_.ToUpper() } else { $_.Substring(0, 1).ToUpper() + $_.Substring(1).ToLower() }
	}) -join ""
	if ($pascal -match '^\d') {
		return "E$pascal"
	}
	return $pascal
}

function Format-LuauString {
	param([string]$Value)
	$escaped = $Value -replace "'", "\\'"
	return "'$escaped'"
}

function Format-AssetIdValue {
	param([string]$Raw)
	if ([string]::IsNullOrWhiteSpace($Raw)) {
		return $null
	}
	$trimmed = $Raw.Trim()
	if ($trimmed -match '^rbxassetid://') {
		return $trimmed
	}
	if ($trimmed -match '^\d+$') {
		return "rbxassetid://$trimmed"
	}
	throw "Invalid asset id '$Raw' - use numeric id or rbxassetid://"
}

function Split-ListCell {
	param([string]$Raw)
	if ([string]::IsNullOrWhiteSpace($Raw)) {
		return @()
	}
	return @($Raw -split '[,;]' | ForEach-Object { $_.Trim() } | Where-Object { $_ -ne "" })
}

function Get-RowProperty {
	param($Row, [string]$Name)
	$prop = $Row.PSObject.Properties[$Name]
	if ($null -eq $prop) {
		return $null
	}
	return $prop.Value
}

function Get-EntityFileStem {
	param(
		[string]$EntityKey,
		[string]$KindId
	)
	if (-not [string]::IsNullOrWhiteSpace($KindId)) {
		return ConvertTo-PascalCaseName $KindId
	}
	$tail = ($EntityKey -split ':', 2)[1]
	if ([string]::IsNullOrWhiteSpace($tail)) {
		return ConvertTo-PascalCaseName $EntityKey
	}
	return ConvertTo-PascalCaseName $tail
}

function Get-AssetColumnNames {
	param($Schema)
	$names = New-Object System.Collections.Generic.List[string]
	foreach ($col in $Schema.assetColumns) {
		[void]$names.Add([string]$col.csv)
	}
	return $names
}

function Get-RowFingerprint {
	param($Row, $Schema)
	$values = New-Object System.Collections.Generic.List[string]
	foreach ($name in @("entityKey", "kindId", "batchTags", "requiredForSpawn", "status", "notes")) {
		$v = Get-RowProperty $Row $name
		[void]$values.Add( $(if ($null -eq $v) { "" } else { [string]$v }) )
	}
	foreach ($csvName in (Get-AssetColumnNames $Schema)) {
		$v = Get-RowProperty $Row $csvName
		[void]$values.Add( $(if ($null -eq $v) { "" } else { [string]$v }) )
	}
	$joined = $values -join "|"
	$bytes = [System.Text.Encoding]::UTF8.GetBytes($joined)
	$hash = [System.Security.Cryptography.SHA256]::Create().ComputeHash($bytes)
	return ([BitConverter]::ToString($hash)).Replace("-", "").ToLower()
}

function Build-AssetBundleBlock {
	param($Row, $Schema)

	# Collect filled paths: bundlePath -> rbxassetid string
	$filled = @{}
	foreach ($col in $Schema.assetColumns) {
		$csvName = [string]$col.csv
		$bundlePath = [string]$col.bundlePath
		$raw = Get-RowProperty $Row $csvName
		$id = Format-AssetIdValue $raw
		if ($id) {
			$filled[$bundlePath] = $id
		}
		elseif (-not [bool]$col.optional) {
			$entityKey = Get-RowProperty $Row "entityKey"
			throw "[$entityKey] required asset column '$csvName' is empty (schema.optional=false)"
		}
	}

	$lines = New-Object System.Collections.Generic.List[string]
	$lines.Add("`tassetBundle = {")

	# Leaf keys (no dot): model, icon, ...
	$leafKeys = @($filled.Keys | Where-Object { $_ -notmatch '\.' } | Sort-Object)
	foreach ($key in $leafKeys) {
		$lines.Add("`t`t$key = $(Format-LuauString $filled[$key]),")
	}

	# Nested groups: anims.idle -> anims { idle = ... }
	$groups = @{}
	foreach ($path in ($filled.Keys | Where-Object { $_ -match '\.' })) {
		$parts = $path -split '\.', 2
		$group = $parts[0]
		$child = $parts[1]
		if (-not $groups.ContainsKey($group)) {
			$groups[$group] = @{}
		}
		$groups[$group][$child] = $filled[$path]
	}

	foreach ($group in ($groups.Keys | Sort-Object)) {
		$lines.Add("`t`t$group = {")
		foreach ($child in ($groups[$group].Keys | Sort-Object)) {
			$lines.Add("`t`t`t$child = $(Format-LuauString $groups[$group][$child]),")
		}
		$lines.Add("`t`t},")
	}

	$lines.Add("`t},")
	return ($lines -join "`n")
}

function Build-RequiredForSpawnBlock {
	param([string[]]$Paths)
	$quoted = $Paths | ForEach-Object { Format-LuauString $_ }
	return "`trequiredForSpawn = { $($quoted -join ', ') },"
}

function Build-BatchTagsBlock {
	param([string[]]$Tags)
	$quoted = $Tags | ForEach-Object { Format-LuauString $_ }
	return "`tbatchTags = { $($quoted -join ', ') },"
}

function Assert-RequiredIdentity {
	param($Row, $Schema, [string]$EntityKey)

	$id = $Schema.identity
	if ($id.entityKey.required -and [string]::IsNullOrWhiteSpace($EntityKey)) {
		throw "entityKey required"
	}
	if ($id.batchTags.required) {
		$tags = Split-ListCell (Get-RowProperty $Row "batchTags")
		if ($tags.Count -eq 0) {
			throw "[$EntityKey] batchTags required"
		}
	}
	if ($id.requiredForSpawn.required) {
		$paths = Split-ListCell (Get-RowProperty $Row "requiredForSpawn")
		if ($paths.Count -eq 0) {
			throw "[$EntityKey] requiredForSpawn required"
		}
	}
}

function Assert-RequiredForSpawnPathsExist {
	param($Row, $Schema, [string]$EntityKey, [string[]]$RequiredPaths)

	$pathToCsv = @{}
	foreach ($col in $Schema.assetColumns) {
		$pathToCsv[[string]$col.bundlePath] = [string]$col.csv
	}

	foreach ($path in $RequiredPaths) {
		$csvName = $pathToCsv[$path]
		if (-not $csvName) {
			throw "[$EntityKey] requiredForSpawn path '$path' is not defined in schema.assetColumns.bundlePath"
		}
		$raw = Get-RowProperty $Row $csvName
		if ([string]::IsNullOrWhiteSpace($raw)) {
			throw "[$EntityKey] requiredForSpawn includes '$path' but CSV column '$csvName' is empty - fill an id or remove it from requiredForSpawn"
		}
	}
}

function Build-EntityModule {
	param(
		[string]$CategoryKey,
		$CategoryDef,
		[string]$SourceFile,
		$Row,
		$Schema
	)
	$entityKey = (Get-RowProperty $Row "entityKey").Trim()
	Assert-RequiredIdentity -Row $Row -Schema $Schema -EntityKey $entityKey

	$batchTags = Split-ListCell (Get-RowProperty $Row "batchTags")
	$requiredPaths = Split-ListCell (Get-RowProperty $Row "requiredForSpawn")
	Assert-RequiredForSpawnPathsExist -Row $Row -Schema $Schema -EntityKey $entityKey -RequiredPaths $requiredPaths

	$kindId = Get-RowProperty $Row "kindId"
	if ($kindId) { $kindId = $kindId.Trim() } else { $kindId = "" }

	if ([bool]$CategoryDef.kindIdRequired -and [string]::IsNullOrWhiteSpace($kindId)) {
		throw "[$entityKey] kindId required for category '$CategoryKey'"
	}

	$lines = New-Object System.Collections.Generic.List[string]
	$lines.Add("--!strict")
	$lines.Add("-- @generated from _source/$SourceFile - do not edit by hand. Run: .\scripts\asset-catalog-sync.ps1")
	$lines.Add("")
	$lines.Add("local def = {")
	$lines.Add("`tentityKey = $(Format-LuauString $entityKey),")

	$kindField = $CategoryDef.kindIdField
	if ($kindField -and -not [string]::IsNullOrWhiteSpace($kindId)) {
		$lines.Add("`t$kindField = $(Format-LuauString $kindId),")
	}

	$lines.Add((Build-BatchTagsBlock $batchTags))
	$lines.Add((Build-AssetBundleBlock -Row $Row -Schema $Schema))
	$lines.Add((Build-RequiredForSpawnBlock $requiredPaths))
	$lines.Add("}")
	$lines.Add("")
	$lines.Add("return def")
	$lines.Add("")
	return ($lines -join "`n")
}

function Build-InitModule {
	param(
		[string]$SourceFile,
		[string[]]$ModuleNames
	)
	$sorted = $ModuleNames | Sort-Object
	$lines = New-Object System.Collections.Generic.List[string]
	$lines.Add("-- @generated from _source/$SourceFile - do not edit by hand. Run: .\scripts\asset-catalog-sync.ps1")
	$lines.Add("")
	foreach ($name in $sorted) {
		$lines.Add("local $name = require(script.Parent.$name)")
	}
	$lines.Add("")
	$lines.Add("return {")
	foreach ($name in $sorted) {
		$lines.Add("`t$name = $name,")
	}
	$lines.Add("}")
	$lines.Add("")
	return ($lines -join "`n")
}

function Sync-Category {
	param(
		[string]$CategoryKey,
		$CategoryDef,
		$Schema
	)

	$csvName = [string]$CategoryDef.csv
	$outputFolder = Join-Path $DataDir ([string]$CategoryDef.outputFolder)
	$csvPath = Join-Path $SourceDir $csvName

	if (-not (Test-Path $csvPath)) {
		Write-Warning "Missing $csvName - skipping $CategoryKey"
		return @{
			Updated = @()
			Removed = @()
			Unchanged = @()
			Incomplete = @()
		}
	}

	if (-not (Test-Path $outputFolder)) {
		New-Item -ItemType Directory -Path $outputFolder -Force | Out-Null
	}

	$rows = @(Import-Csv -Path $csvPath)
	$expectedFiles = @{}
	$moduleNames = New-Object System.Collections.Generic.List[string]
	$result = @{
		Updated = New-Object System.Collections.Generic.List[string]
		Removed = New-Object System.Collections.Generic.List[string]
		Unchanged = New-Object System.Collections.Generic.List[string]
		Incomplete = New-Object System.Collections.Generic.List[string]
	}

	$assetCsvNames = Get-AssetColumnNames $Schema

	foreach ($row in $rows) {
		$ek = Get-RowProperty $row "entityKey"
		if ([string]::IsNullOrWhiteSpace($ek)) {
			continue
		}

		$entityKey = $ek.Trim()
		$fingerprint = Get-RowFingerprint -Row $row -Schema $Schema
		$previous = $null
		if ($State.entities.ContainsKey($entityKey)) {
			$previous = $State.entities[$entityKey]
		}

		$kindId = Get-RowProperty $row "kindId"
		$stem = Get-EntityFileStem $entityKey $kindId
		$fileName = "$stem.luau"
		$expectedFiles[$fileName] = $true
		[void]$moduleNames.Add($stem)

		foreach ($field in $assetCsvNames) {
			$raw = Get-RowProperty $row $field
			if (-not [string]::IsNullOrWhiteSpace($raw)) {
				$trimmed = $raw.Trim()
				if ($trimmed -eq "0" -or $trimmed -eq "rbxassetid://0") {
					[void]$result.Incomplete.Add("$entityKey ($field)")
				}
			}
		}

		$content = Build-EntityModule -CategoryKey $CategoryKey -CategoryDef $CategoryDef -SourceFile $csvName -Row $row -Schema $Schema
		$outPath = Join-Path $outputFolder $fileName
		$changed = ($null -eq $previous) -or ($previous.fingerprint -ne $fingerprint)

		if ($changed) {
			if ($WhatIf) {
				Write-Host "[whatif] update $outPath"
			}
			else {
				Set-Content -Path $outPath -Value $content -Encoding UTF8 -NoNewline
			}
			[void]$result.Updated.Add($entityKey)
			$State.entities[$entityKey] = @{
				fingerprint = $fingerprint
				file = "$CategoryKey/$fileName"
				category = $CategoryKey
			}
		}
		else {
			[void]$result.Unchanged.Add($entityKey)
		}
	}

	$initContent = Build-InitModule -SourceFile $csvName -ModuleNames $moduleNames.ToArray()
	$initPath = Join-Path $outputFolder "init.luau"
	if ($WhatIf) {
		Write-Host "[whatif] update $initPath"
	}
	else {
		Set-Content -Path $initPath -Value $initContent -Encoding UTF8 -NoNewline
	}

	Get-ChildItem -Path $outputFolder -Filter "*.luau" |
		Where-Object { $_.Name -ne "init.luau" } |
		ForEach-Object {
			if (-not $expectedFiles.ContainsKey($_.Name)) {
				if ($WhatIf) {
					Write-Host "[whatif] remove $($_.FullName)"
				}
				else {
					Remove-Item -Path $_.FullName -Force
				}
				[void]$result.Removed.Add($_.Name)
			}
		}

	$rowKeys = @($rows | ForEach-Object {
		$v = Get-RowProperty $_ "entityKey"
		if ($v) { $v.Trim() }
	} | Where-Object { $_ })

	$staleKeys = @($State.entities.Keys | Where-Object {
		$State.entities[$_].category -eq $CategoryKey -and
		($rowKeys -notcontains $_)
	})
	foreach ($key in $staleKeys) {
		$State.entities.Remove($key) | Out-Null
	}

	return $result
}

$Root = Get-RepoRoot
$DataDir = Join-Path $Root "src/server/Battle/Data"
$SourceDir = Join-Path $DataDir "_source"
$SchemaPath = Join-Path $SourceDir "schema.json"
$StatePath = Join-Path $SourceDir ".asset-catalog-sync-state.json"

if (-not (Test-Path $SourceDir)) {
	throw "Missing source folder: $SourceDir"
}
if (-not (Test-Path $SchemaPath)) {
	throw "Missing schema: $SchemaPath - copy template schema.json into _source/"
}

$Schema = Get-Content -Path $SchemaPath -Raw | ConvertFrom-Json
if (-not $Schema.assetColumns -or $Schema.assetColumns.Count -eq 0) {
	throw "schema.json must define assetColumns"
}
if (-not $Schema.categories) {
	throw "schema.json must define categories"
}

$State = @{ entities = @{} }
if (Test-Path $StatePath) {
	$loaded = Get-Content -Path $StatePath -Raw | ConvertFrom-Json
	if ($loaded.entities) {
		$map = @{}
		$loaded.entities.PSObject.Properties | ForEach-Object {
			$map[$_.Name] = @{
				fingerprint = $_.Value.fingerprint
				file = $_.Value.file
				category = $_.Value.category
			}
		}
		$State.entities = $map
	}
}

$allUpdated = New-Object System.Collections.Generic.List[string]
$allRemoved = New-Object System.Collections.Generic.List[string]
$allUnchanged = New-Object System.Collections.Generic.List[string]
$allIncomplete = New-Object System.Collections.Generic.List[string]

foreach ($catProp in $Schema.categories.PSObject.Properties) {
	$catKey = $catProp.Name
	$catDef = $catProp.Value
	$syncResult = Sync-Category -CategoryKey $catKey -CategoryDef $catDef -Schema $Schema
	$syncResult.Updated | ForEach-Object { [void]$allUpdated.Add($_) }
	$syncResult.Removed | ForEach-Object { [void]$allRemoved.Add($_) }
	$syncResult.Unchanged | ForEach-Object { [void]$allUnchanged.Add($_) }
	$syncResult.Incomplete | ForEach-Object { [void]$allIncomplete.Add($_) }
}

if (-not $WhatIf) {
	$export = @{
		entities = $State.entities
		lastSync = (Get-Date).ToString("o")
		schemaVersion = $Schema.version
	}
	$export | ConvertTo-Json -Depth 6 | Set-Content -Path $StatePath -Encoding UTF8
}

Write-Host ""
Write-Host "Asset catalog sync complete (schema v$($Schema.version))."
if ($allUpdated.Count -gt 0) {
	Write-Host "  Updated:   $($allUpdated -join ', ')"
}
else {
	Write-Host "  Updated:   (none)"
}
if ($allUnchanged.Count -gt 0) {
	Write-Host "  Unchanged: $($allUnchanged.Count) row(s)"
}
if ($allRemoved.Count -gt 0) {
	Write-Host "  Removed:   $($allRemoved -join ', ')"
}
if ($allIncomplete.Count -gt 0) {
	Write-Host "  Incomplete (placeholder 0):"
	$allIncomplete | ForEach-Object { Write-Host "    - $_" }
}
Write-Host ""
