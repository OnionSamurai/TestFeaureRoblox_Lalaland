param(
    [string]$RobloxUserId = "",
    [string]$PluginId = "135581141962270"
)

$ErrorActionPreference = "Stop"

function Resolve-RobloxUserId {
    param([string]$PreferredId)
    if ($PreferredId) { return $PreferredId }
    $candidates = Get-ChildItem "$env:LOCALAPPDATA\Roblox" -Directory -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -match '^\d+$' }
    if ($candidates.Count -eq 1) { return $candidates[0].Name }
    throw "Multiple Roblox user folders found. Pass -RobloxUserId explicitly."
}

$userId = Resolve-RobloxUserId -PreferredId $RobloxUserId
$settingsPath = Join-Path $env:LOCALAPPDATA "Roblox\$userId\InstalledPlugins\$PluginId\settings.json"

if (-not (Test-Path $settingsPath)) {
    throw "Settings not found: $settingsPath"
}

$item = Get-Item $settingsPath
$raw = Get-Content $settingsPath -Raw
$json = $raw | ConvertFrom-Json
$data = $json.VFX_STUDIO_MASTER_DATA_V2

Write-Host "Path: $settingsPath"
Write-Host "Size: $($item.Length) bytes"
Write-Host "Modified: $($item.LastWriteTime)"
if (-not $data) {
    Write-Host "No VFX_STUDIO_MASTER_DATA_V2 key."
    exit 1
}

Write-Host "Version: $($data.lastSeenVersion)"
Write-Host "savedVFX: $($data.savedVFX.Count) | propertySets: $($data.propertySets.Count)"
Write-Host "Presets:"
[regex]::Matches($raw, '"Name":"([^"]+)",\s*"CameraFieldOfView"') | ForEach-Object {
    $name = $_.Groups[1].Value
    $idMatch = [regex]::Match($raw.Substring($_.Index), '"ID":"(\d+)"')
    $id = if ($idMatch.Success) { $idMatch.Groups[1].Value } else { "?" }
    Write-Host " - $name (ID: $id)"
}
