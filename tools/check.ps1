# MARKETFLIP check: headless import, compile every script, run all GUT tests.
# Usage: pwsh tools/check.ps1   (exit code 0 means everything passed)
# Override the Godot path with the GODOT environment variable if needed.

$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$godot = if ($env:GODOT) { $env:GODOT } else { 'D:\Godot_v4.7.2-stable_win64_console.exe' }

if (-not (Test-Path $godot)) {
    Write-Host "FAIL: Godot not found at $godot (set GODOT to override)" -ForegroundColor Red
    exit 1
}

function Invoke-Step {
    param([string]$Name, [string[]]$GodotArgs)
    Write-Host "== $Name ==" -ForegroundColor Cyan
    $output = & $godot --headless --path $projectRoot @GodotArgs 2>&1 | ForEach-Object { "$_" }
    $code = $LASTEXITCODE
    $output | ForEach-Object { Write-Host $_ }
    $errors = @($output | Where-Object { $_ -match 'SCRIPT ERROR|Parse Error|^ERROR:' })
    if ($code -ne 0 -or $errors.Count -gt 0) {
        Write-Host "FAIL: $Name (exit $code, $($errors.Count) error lines)" -ForegroundColor Red
        exit 1
    }
    Write-Host "PASS: $Name" -ForegroundColor Green
}

# Priming import. In a fresh checkout Godot loads the project theme before it
# has imported the theme's font, so the first import reports errors that are
# gone once the font is in .godot/imported. This pass fills the import cache;
# its output is not judged. The checked import below must then be clean.
Write-Host '== Priming import ==' -ForegroundColor Cyan
& $godot --headless --path $projectRoot --import 2>&1 | Out-Null

Invoke-Step -Name 'Import' -GodotArgs @('--import')
Invoke-Step -Name 'Compile scripts' -GodotArgs @('--script', 'res://tools/compile_all.gd')
Invoke-Step -Name 'Tests' -GodotArgs @('--script', 'res://addons/gut/gut_cmdln.gd', '-gconfig=res://.gutconfig.json')

Write-Host 'ALL CHECKS PASSED' -ForegroundColor Green
exit 0
