<#
.SYNOPSIS
    Compile one MQL5 entry file with a staged include tree and deploy the .ex5 to an MT5 terminal.

.DESCRIPTION
    MetaEditor resolves #include <...> against a single include root. The sources are split
    into components (mt5-tools/shared, grid-auto, grid-simulator, trading-panel, strategies,
    tests), so this script merges the MQL5 standard library and every component's Include
    folder into a temporary staging folder, compiles the entry there, waits for the compiler,
    prints its errors, and copies the .ex5 into the terminal's matching MQL5 folder (Experts,
    Scripts, Services). The script exits with code 1 when the compiler writes no .ex5. The
    source tree is never modified.

.PARAMETER path
    Entry file relative to mt5-tools, without extension. Example: grid-auto\Experts\Grid_Auto

.PARAMETER metaeditor
    Path to MetaEditor64.exe. Defaults to $env:MT5_METAEDITOR_PATH.

.PARAMETER terminal_data
    Terminal data folder (the folder that contains MQL5). Defaults to $env:MT5_TERMINAL_DATA_PATH.
    The MQL5 standard library is read from <terminal_data>\MQL5\Include.

.EXAMPLE
    .\scripts\Build_MQL5.ps1 grid-auto\Experts\Grid_Auto
#>
param(
    $path,
    $metaeditor = $env:MT5_METAEDITOR_PATH,
    $terminal_data = $env:MT5_TERMINAL_DATA_PATH
)


if (!$path -or !$metaeditor -or !$terminal_data)
{
    throw "Set -path, and -metaeditor and -terminal_data or MT5_METAEDITOR_PATH and MT5_TERMINAL_DATA_PATH."
}


Clear-Host

Write-Host "[$(Get-Date -Format 'HH:mm:ss')]" $path


$source = Join-Path $PSScriptRoot "..\mt5-tools"
$stage = Join-Path $env:TEMP ("mql5-build-" + [guid]::NewGuid().ToString("N").Substring(0, 8))

New-Item -ItemType directory -Path "$stage\Include" | Out-Null

Copy-Item "$terminal_data\MQL5\Include\*" "$stage\Include" -Recurse -Force

Get-ChildItem -Path $source -Directory |
    Where-Object { Test-Path "$($_.FullName)\Include" } |
    ForEach-Object { Copy-Item "$($_.FullName)\Include\*" "$stage\Include" -Recurse -Force }


$entry = Join-Path $stage "src\$path"

New-Item -ItemType directory -Path (Split-Path $entry) -Force | Out-Null

Copy-Item "$source\$path.mq5" "$entry.mq5"


$arguments = "/compile:`"$entry.mq5`"", "/log", "/include:`"$stage`""

Start-Process -FilePath $metaeditor -ArgumentList $arguments -Wait

Get-Content -Path "$entry.log"      |
    Select-String "ERROR"           |
    ForEach-Object { Write-Host $_.line }


if (!(Test-Path -Path "$entry.ex5"))
{
    Remove-Item -Path $stage -Recurse -Force
    Write-Host "Compiling $path failed" -ForegroundColor red
    exit 1
}


$target = ($path.split('\') | Select-Object -Skip 1) -join '\'
$destination = "$terminal_data\MQL5\$target"
$destination = ($destination.split('\') | Select-Object -SkipLast 1) -join '\'


if (!(Test-Path -PathType container $destination))
{
    New-Item -ItemType directory -Path $destination | Out-Null
}


Copy-Item "$entry.ex5" `
    -Destination  $destination `
    -Force


Remove-Item -Path $stage -Recurse -Force
