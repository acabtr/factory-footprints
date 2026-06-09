param(
    [string]$FactorioPath,
    [string]$ModsDirectory,
    [string]$ScriptOutputDirectory = "$env:APPDATA\Factorio\script-output",
    [string]$OutputPath,
    [int]$TimeoutSeconds = 120,
    [switch]$SkipLuaCheck
)

$ErrorActionPreference = "Stop"
$repoRoot = Split-Path -Parent $PSScriptRoot
$scenarioName = "factory-footprints-screenshot"
$scenarioSource = Join-Path $repoRoot "scenarios\$scenarioName"
$screenshotName = "factory-footprints-scenario.png"
$scriptOutputPath = Join-Path $ScriptOutputDirectory $screenshotName
$infoPath = Join-Path $repoRoot "info.json"

if (-not $OutputPath) {
    $OutputPath = Join-Path $repoRoot "output\factorio\$screenshotName"
}

if (-not $ModsDirectory) {
    $ModsDirectory = Join-Path ([System.IO.Path]::GetTempPath()) "factory-footprints\mods"
}

function Find-Factorio {
    param([string]$ExplicitPath)

    if ($ExplicitPath) {
        if (-not (Test-Path -LiteralPath $ExplicitPath)) {
            throw "Factorio executable not found at '$ExplicitPath'."
        }

        return (Resolve-Path -LiteralPath $ExplicitPath).Path
    }

    $command = Get-Command factorio -ErrorAction SilentlyContinue
    if ($command) {
        return $command.Source
    }

    $candidates = @(
        "$env:ProgramFiles\Factorio\bin\x64\factorio.exe",
        "${env:ProgramFiles(x86)}\Steam\steamapps\common\Factorio\bin\x64\factorio.exe",
        "$env:APPDATA\Factorio\bin\x64\factorio.exe"
    )

    foreach ($candidate in $candidates) {
        if ($candidate -and (Test-Path -LiteralPath $candidate)) {
            return (Resolve-Path -LiteralPath $candidate).Path
        }
    }

    throw "factorio.exe was not found. Pass -FactorioPath with the full path to factorio.exe."
}

if (-not (Test-Path -LiteralPath $scenarioSource)) {
    throw "Missing scenario source at '$scenarioSource'."
}

if (-not (Test-Path -LiteralPath $infoPath)) {
    throw "Missing info.json at '$infoPath'."
}

$factorio = Find-Factorio -ExplicitPath $FactorioPath
$info = Get-Content -LiteralPath $infoPath -Raw | ConvertFrom-Json
$scenarioArgument = "$($info.name)/$scenarioName"

if (-not $SkipLuaCheck) {
    & (Join-Path $PSScriptRoot "check-lua.ps1")
    if ($LASTEXITCODE -ne 0) {
        exit $LASTEXITCODE
    }
}

& (Join-Path $PSScriptRoot "deploy-mod.ps1") -ModsDirectory $ModsDirectory -SkipCheck

New-Item -ItemType Directory -Force -Path $ScriptOutputDirectory | Out-Null
if (Test-Path -LiteralPath $scriptOutputPath) {
    Remove-Item -LiteralPath $scriptOutputPath -Force
}

$env:SteamAppId = "427520"
$env:SteamGameId = "427520"

$process = Start-Process `
    -FilePath $factorio `
    -ArgumentList @("--mod-directory", $ModsDirectory, "--load-scenario", $scenarioArgument) `
    -WorkingDirectory (Split-Path -Parent $factorio) `
    -WindowStyle Normal `
    -PassThru
$deadline = (Get-Date).AddSeconds($TimeoutSeconds)

while ((Get-Date) -lt $deadline) {
    if (Test-Path -LiteralPath $scriptOutputPath) {
        $firstLength = (Get-Item -LiteralPath $scriptOutputPath).Length
        Start-Sleep -Milliseconds 500
        $secondLength = (Get-Item -LiteralPath $scriptOutputPath).Length
        if ($firstLength -gt 0 -and $secondLength -eq $firstLength) {
            break
        }
    }

    if ($process.HasExited) {
        throw "Factorio exited with code $($process.ExitCode) before writing '$scriptOutputPath'."
    }

    Start-Sleep -Milliseconds 500
}

if ((-not (Test-Path -LiteralPath $scriptOutputPath)) -or (Get-Item -LiteralPath $scriptOutputPath).Length -eq 0) {
    throw "Timed out waiting for screenshot '$scriptOutputPath'."
}

$outputDirectory = Split-Path -Parent $OutputPath
New-Item -ItemType Directory -Force -Path $outputDirectory | Out-Null
Copy-Item -LiteralPath $scriptOutputPath -Destination $OutputPath -Force

if (-not $process.HasExited) {
    $null = $process.CloseMainWindow()
    if (-not $process.WaitForExit(10000)) {
        $process.Kill()
    }
}

Write-Host "Screenshot saved to '$OutputPath'."
