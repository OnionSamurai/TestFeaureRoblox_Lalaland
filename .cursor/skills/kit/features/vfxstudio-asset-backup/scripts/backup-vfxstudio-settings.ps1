param(
    [string]$RobloxUserId = "",
    [string]$PluginId = "135581141962270",
    [string]$BackupDir = "$env:USERPROFILE\Documents\VFXStudio_Backup"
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

New-Item -ItemType Directory -Force -Path $BackupDir | Out-Null
$backupPath = Join-Path $BackupDir "VFXStudio_settings_backup.json"
Copy-Item $settingsPath $backupPath -Force

$raw = Get-Content $settingsPath -Raw
$json = $raw | ConvertFrom-Json
$data = $json.VFX_STUDIO_MASTER_DATA_V2
if (-not $data) {
    throw "VFX_STUDIO_MASTER_DATA_V2 not found in settings.json"
}

$presetsOnly = @{
    VFX_STUDIO_MASTER_DATA_V2 = @{
        savedVFX = $data.savedVFX
        propertySets = $data.propertySets
    }
}
$presetsPath = Join-Path $BackupDir "VFXStudio_presets_only.json"
$presetsOnly | ConvertTo-Json -Depth 100 -Compress | Set-Content $presetsPath -Encoding UTF8

Write-Host "Backed up to: $backupPath"
Write-Host "Presets-only: $presetsPath"
Write-Host "Version: $($data.lastSeenVersion)"
Write-Host "savedVFX: $($data.savedVFX.Count) | propertySets: $($data.propertySets.Count)"
[regex]::Matches($raw, '"Name":"([^"]+)",\s*"CameraFieldOfView"') | ForEach-Object {
    Write-Host " - $($_.Groups[1].Value)"
}
