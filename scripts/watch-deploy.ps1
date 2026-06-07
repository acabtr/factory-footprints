param(
    [string]$ModsDirectory = "$env:APPDATA\Factorio\mods"
)

$ErrorActionPreference = "Stop"
$repoRoot = Split-Path -Parent $PSScriptRoot
$script:DeployScript = Join-Path $PSScriptRoot "deploy-mod.ps1"
$script:ModsDirectory = $ModsDirectory
$script:LastRun = Get-Date "2000-01-01"

function Invoke-Deploy {
    try {
        & $script:DeployScript -ModsDirectory $script:ModsDirectory
    } catch {
        Write-Warning $_.Exception.Message
    }
}

Invoke-Deploy

$watcher = New-Object System.IO.FileSystemWatcher
$watcher.Path = $repoRoot
$watcher.IncludeSubdirectories = $true
$watcher.EnableRaisingEvents = $true

$events = @()
$events += Register-ObjectEvent -InputObject $watcher -EventName Changed -SourceIdentifier "FactoryFootprints.Changed"
$events += Register-ObjectEvent -InputObject $watcher -EventName Created -SourceIdentifier "FactoryFootprints.Created"
$events += Register-ObjectEvent -InputObject $watcher -EventName Deleted -SourceIdentifier "FactoryFootprints.Deleted"
$events += Register-ObjectEvent -InputObject $watcher -EventName Renamed -SourceIdentifier "FactoryFootprints.Renamed"

Write-Host "Watching '$repoRoot'. Press Ctrl+C to stop."

try {
    while ($true) {
        $event = Wait-Event -Timeout 1
        if (-not $event) {
            continue
        }

        Remove-Event -EventIdentifier $event.EventIdentifier
        $path = $event.SourceEventArgs.FullPath

        while ($pending = Wait-Event -Timeout 0) {
            Remove-Event -EventIdentifier $pending.EventIdentifier
        }

        if ($path -match "\\\.git\\" -or $path -match "\\scripts\\.*\.ps1$") {
            continue
        }

        $now = Get-Date
        if (($now - $script:LastRun).TotalMilliseconds -lt 500) {
            continue
        }

        $script:LastRun = $now
        Invoke-Deploy
    }
} finally {
    $events | ForEach-Object { Unregister-Event -SubscriptionId $_.Id }
    $watcher.Dispose()
}
