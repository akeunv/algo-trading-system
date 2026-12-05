<#
.SYNOPSIS
    Check the format of the PowerShell files, then check and test the scripts in this folder.

.DESCRIPTION
    Checks that every PowerShell file in the repository (.ps1, .psd1 and .psm1, as listed by git)
    is formatted with the CodeFormattingAllman preset of Invoke-Formatter, and prints the files
    that are not. With -fix, it formats those files in place instead. Line endings are not
    compared, and fixed files are written as UTF-8 without a BOM and with CRLF line endings.

    It then runs PSScriptAnalyzer over the scripts with the rules in PSScriptAnalyzerSettings.psd1
    and prints every finding, and finally runs the Pester tests in the tests folder. The script
    exits with code 1 when a file is not formatted, when there is a finding or a failed test, or
    when a module is not installed. git must be on the PATH.

    The modules are installed once for the current user:

        Install-Module PSScriptAnalyzer -RequiredVersion 1.25.0 -Scope CurrentUser
        Install-Module Pester -RequiredVersion 6.2.0 -Scope CurrentUser -SkipPublisherCheck

.PARAMETER fix
    Format the files that are not formatted, instead of only listing them.

.EXAMPLE
    .\scripts\Test_Scripts.ps1

.EXAMPLE
    .\scripts\Test_Scripts.ps1 -fix
#>
param(
    [switch] $fix
)


$ErrorActionPreference = "Stop"

$analyzer = Get-Module -ListAvailable PSScriptAnalyzer
$pester = Get-Module -ListAvailable Pester | Where-Object { $_.Version.Major -ge 6 }

if (!$analyzer -or !$pester)
{
    Write-Host "PSScriptAnalyzer and Pester 6 are needed. See Get-Help .\scripts\Test_Scripts.ps1" -ForegroundColor red
    exit 1
}

$root = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$utf8 = New-Object System.Text.UTF8Encoding($false)
$unformatted = @()

Push-Location $root
$files = @(git ls-files "*.ps1" "*.psd1" "*.psm1")
Pop-Location

foreach ($file in $files)
{
    $path = Join-Path $root $file
    $source = [System.IO.File]::ReadAllText($path, $utf8)
    $formatted = Invoke-Formatter -ScriptDefinition $source -Settings CodeFormattingAllman

    if (($formatted -replace "\r\n", "`n") -ne ($source -replace "\r\n", "`n"))
    {
        if ($fix)
        {
            [System.IO.File]::WriteAllText($path, ($formatted -replace "\r?\n", "`r`n"), $utf8)
            Write-Host "Formatted $file" -ForegroundColor yellow
        }
        else
        {
            $unformatted += $file
        }
    }
}

if ($unformatted.Count)
{
    $unformatted | ForEach-Object { Write-Host "Not formatted: $_" }
    Write-Host "$($unformatted.Count) file(s) not formatted. Run .\scripts\Test_Scripts.ps1 -fix" -ForegroundColor red
}
else
{
    Write-Host "All $($files.Count) PowerShell files are formatted" -ForegroundColor green
}

$settings = Join-Path $PSScriptRoot "PSScriptAnalyzerSettings.psd1"
$findings = @(Invoke-ScriptAnalyzer -Path $PSScriptRoot -Recurse -Settings $settings)

if ($findings.Count)
{
    $findings | Format-Table Severity, RuleName, ScriptName, Line, Message -AutoSize -Wrap | Out-Host
    Write-Host "$($findings.Count) finding(s) in the PowerShell scripts" -ForegroundColor red
}
else
{
    Write-Host "No findings in the PowerShell scripts" -ForegroundColor green
}

Import-Module Pester -MinimumVersion 6.0

$configuration = New-PesterConfiguration
$configuration.Run.Path = Join-Path $PSScriptRoot "tests"
$configuration.Run.PassThru = $true
$configuration.Output.Verbosity = "Normal"

$tests = Invoke-Pester -Configuration $configuration

if ($unformatted.Count -or $findings.Count -or $tests.Result -ne "Passed")
{
    exit 1
}
