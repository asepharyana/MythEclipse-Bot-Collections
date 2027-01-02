<#
.SYNOPSIS
    Windows uninstaller for booster-role.

.DESCRIPTION
    Removes the optional "booster-role" Scheduled Task, deletes booster-role.exe and bundled assets
    from InstallDir, removes InstallDir from User PATH, and preserves %APPDATA%\booster-role unless
    -PurgeData is set.
#>

[CmdletBinding()]
param(
    [string]$InstallDir = $(if ($env:BOOSTER_ROLE_INSTALL_DIR) { $env:BOOSTER_ROLE_INSTALL_DIR } else { Join-Path $env:LOCALAPPDATA "booster-role\bin" }),
    [string]$DataDir = $(if ($env:DATA_DIR) { $env:DATA_DIR } else { Join-Path $env:APPDATA "booster-role" }),
    [switch]$PurgeData,
    [switch]$DryRun,
    [switch]$Help
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"

function Write-Info {
    param([string]$Message)
    Write-Host "[booster-role] $Message"
}

if ($Help) {
    @"
Usage: uninstall.ps1 [OPTIONS]

Uninstall booster-role.exe, bundled assets, and optional Windows Scheduled Task.
User data (%APPDATA%\booster-role) is preserved unless -PurgeData is specified.

Parameters:
  -InstallDir <PATH>   Install directory [default: %LOCALAPPDATA%\booster-role\bin]
  -DataDir <PATH>      Data directory to delete when -PurgeData is set [default: %APPDATA%\booster-role]
  -PurgeData           Also delete booster-role data directory
  -DryRun              Print actions without removing files
  -Help                Show this help
"@ | Write-Host
    exit 0
}

$taskName = "booster-role"
try {
    $existingTask = Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue
    if ($existingTask) {
        if ($DryRun) {
            Write-Info "[dry-run] Would unregister Scheduled Task '$taskName'"
        } else {
            Unregister-ScheduledTask -TaskName $taskName -Confirm:$false
            Write-Info "Removed Scheduled Task '$taskName'"
        }
    }
} catch {
    # ScheduledTasks module unavailable or no permission.
}

foreach ($item in @("booster-role.exe", "public", "resources", "database", "config", "sql", "profiles", "fastvpnrelay.toml", "scrape_media.py", ".env.example", "CHANGELOG.md", "README.md", "LICENSE.md")) {
    $targetPath = Join-Path $InstallDir $item
    if (Test-Path -LiteralPath $targetPath) {
        if ($DryRun) {
            Write-Info "[dry-run] Would remove: $targetPath"
        } else {
            Remove-Item -LiteralPath $targetPath -Recurse -Force
            Write-Info "Removed: $targetPath"
        }
    }
}

$normDir = $InstallDir.TrimEnd('\')
$userPath = [Environment]::GetEnvironmentVariable("Path", "User")
if ($userPath) {
    $kept = @()
    $changed = $false
    foreach ($seg in ($userPath -split ';')) {
        if (-not $seg -or $seg.Trim() -eq "") { continue }
        if ($seg.Trim().TrimEnd('\').Equals($normDir, [System.StringComparison]::OrdinalIgnoreCase)) {
            $changed = $true
        } else {
            $kept += $seg
        }
    }
    if ($changed) {
        if ($DryRun) {
            Write-Info "[dry-run] Would remove '$normDir' from User PATH"
        } else {
            [Environment]::SetEnvironmentVariable("Path", ($kept -join ';'), "User")
            Write-Info "Removed '$normDir' from User PATH"
        }
    }
}

if ($PurgeData) {
    if (Test-Path -LiteralPath $DataDir) {
        if ($DryRun) {
            Write-Info "[dry-run] Would delete data directory: $DataDir"
        } else {
            Remove-Item -LiteralPath $DataDir -Recurse -Force
            Write-Info "Deleted data directory: $DataDir"
        }
    }
} else {
    Write-Info "Data directory preserved at: $DataDir (pass -PurgeData to delete)"
}

Write-Info "Uninstall complete."
