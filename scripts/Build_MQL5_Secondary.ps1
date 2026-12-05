<#
.SYNOPSIS
    Build an MQL5 entry for the secondary MT5 terminal.

.DESCRIPTION
    Same as Build_MQL5.ps1, but deploys to the terminal in $env:MT5_SECONDARY_TERMINAL_DATA_PATH
    unless -terminal_data is given.

.EXAMPLE
    .\scripts\Build_MQL5_Secondary.ps1 strategies\Experts\Supertrend_Bull
#>
param(
    $path,
    $metaeditor = $env:MT5_METAEDITOR_PATH,
    $terminal_data = $env:MT5_SECONDARY_TERMINAL_DATA_PATH
)


& (Join-Path $PSScriptRoot "Build_MQL5.ps1") -path $path -metaeditor $metaeditor -terminal_data $terminal_data
