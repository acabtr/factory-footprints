param(
    [string]$ModsDirectory = "$env:APPDATA\Factorio\mods",
    [switch]$SkipCheck
)

$ErrorActionPreference = "Stop"
$repoRoot = Split-Path -Parent $PSScriptRoot
$infoPath = Join-Path $repoRoot "info.json"

if (-not (Test-Path -LiteralPath $infoPath)) {
    throw "Missing info.json at '$infoPath'."
}

if (-not $SkipCheck) {
    & (Join-Path $PSScriptRoot "check-lua.ps1")
    if ($LASTEXITCODE -ne 0) {
        exit $LASTEXITCODE
    }
}

$info = Get-Content -LiteralPath $infoPath -Raw | ConvertFrom-Json
$target = Join-Path $ModsDirectory $info.name

New-Item -ItemType Directory -Force -Path $ModsDirectory | Out-Null
$resolvedModsDirectory = (Resolve-Path -LiteralPath $ModsDirectory).Path

if (Test-Path -LiteralPath $target) {
    $resolvedTarget = (Resolve-Path -LiteralPath $target).Path
    if (-not $resolvedTarget.StartsWith($resolvedModsDirectory, [System.StringComparison]::OrdinalIgnoreCase)) {
        throw "Refusing to remove deploy target outside mods directory: '$resolvedTarget'."
    }

    Remove-Item -LiteralPath $target -Recurse -Force
}

New-Item -ItemType Directory -Force -Path $target | Out-Null

$excludeDirectories = @(".git", "output")
$excludeFiles = @()

Get-ChildItem -Path $repoRoot -Force | ForEach-Object {
    if ($_.PSIsContainer -and ($excludeDirectories -contains $_.Name)) {
        return
    }

    if (-not $_.PSIsContainer -and ($excludeFiles -contains $_.Name)) {
        return
    }

    $destination = Join-Path $target $_.Name
    Copy-Item -LiteralPath $_.FullName -Destination $destination -Recurse -Force
}

Write-Host "Deployed '$($info.name)' to '$target'."
