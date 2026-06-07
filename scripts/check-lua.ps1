param(
    [string]$LuaCompiler
)

$ErrorActionPreference = "Stop"
$repoRoot = Split-Path -Parent $PSScriptRoot

function Find-LuaCompiler {
    param([string]$ExplicitPath)

    if ($ExplicitPath) {
        if (-not (Test-Path -LiteralPath $ExplicitPath)) {
            throw "Lua compiler not found at '$ExplicitPath'."
        }

        return (Resolve-Path -LiteralPath $ExplicitPath).Path
    }

    $command = Get-Command luac -ErrorAction SilentlyContinue
    if ($command) {
        return $command.Source
    }

    $candidates = @(
        "$env:LOCALAPPDATA\Microsoft\WinGet\Packages\DEVCOM.Lua_Microsoft.Winget.Source_8wekyb3d8bbwe\bin\luac.exe",
        "$env:LOCALAPPDATA\Microsoft\WinGet\Links\luac.exe",
        "$env:LOCALAPPDATA\Microsoft\WindowsApps\luac.exe"
    )

    foreach ($candidate in $candidates) {
        if ($candidate -and (Test-Path -LiteralPath $candidate)) {
            return $candidate
        }
    }

    throw "luac was not found. Install Lua with: winget install --id DEVCOM.Lua --source winget --scope user"
}

$luac = Find-LuaCompiler -ExplicitPath $LuaCompiler
$luaFiles = Get-ChildItem -Path $repoRoot -Filter "*.lua" -File -Recurse |
    Where-Object { $_.FullName -notmatch "\\\.git\\" }

if (-not $luaFiles) {
    Write-Host "No Lua files found."
    exit 0
}

foreach ($file in $luaFiles) {
    & $luac -p $file.FullName
    if ($LASTEXITCODE -ne 0) {
        throw "Lua syntax check failed: $($file.FullName)"
    }
}

Write-Host "Lua syntax check passed for $($luaFiles.Count) file(s)."
