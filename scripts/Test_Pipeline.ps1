<#
.SYNOPSIS
    Run the same checks as CI on the local machine.

.DESCRIPTION
    Checks the format of the notification service, then builds and tests it, then checks the
    format of the MQL5 sources with clang-format, then runs ruff (lint and format check), mypy
    and pytest for the signal service, the trading desk, the analytics package and the Pine lint,
    then the Pine lint itself, then Test_Scripts.ps1 for the format of the PowerShell files and
    for the scripts themselves, then Test_Docs.ps1 for the English and Korean versions of the
    Markdown documents, and finally scans the git history for secrets with gitleaks.
    clang-format and gitleaks must be on the PATH.

    The .NET tests and pytest also measure coverage, and fail when the tests reach less than 90%
    of the lines, as in CI. Every check runs even if an earlier one fails, and a summary is printed
    at the end. The script exits with code 1 when any check fails.

    Each Python component uses its own .venv when it has one, and the python parameter otherwise.
    The MQL5 sources are only checked for format here; they are built with Build_MQL5.ps1.

.PARAMETER python
    Python interpreter for components without a .venv. Defaults to the trading desk's .venv,
    or python on the PATH.

.EXAMPLE
    .\scripts\Test_Pipeline.ps1
#>
param(
    $python = $null
)


$root = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$desk = Join-Path $root "signal-pipeline\trading-desk\.venv\Scripts\python.exe"

if (!$python)
{
    if (Test-Path $desk) { $python = $desk } else { $python = "python" }
}




function python_of($directory)
{
    $venv = Join-Path $root "$directory\.venv\Scripts\python.exe"

    if (Test-Path $venv) { return $venv }

    return $python
}


function python_checks($directory)
{
    $py = python_of $directory

    @(
        @($py, "-m", "ruff", "check", "."),
        @($py, "-m", "ruff", "format", "--check", "."),
        @($py, "-m", "mypy"),
        @($py, "-m", "pytest", "-q", "--cov")
    )
}


function mql5_sources
{
    Push-Location (Join-Path $root "mt5-tools")

    $files = @(git ls-files "*.mq5" "*.mqh" "*.h" "*.hpp" "*.c" "*.cpp")

    Pop-Location

    return $files
}




$checks = @(
    @{
        component = "notification-service"
        directory = "signal-pipeline\notification-service"
        commands  = @(
            @("dotnet", "format", "NotificationService.slnx", "--verify-no-changes"),
            @("dotnet", "build", "NotificationService.slnx", "--configuration", "Release"),
            @("dotnet", "test", "NotificationService.slnx", "--configuration", "Release", "--no-build", "-p:CollectCoverage=true")
        )
    },
    @{
        component = "mt5-tools"
        directory = "mt5-tools"
        text      = "clang-format --dry-run --Werror"
        commands  = , (@("clang-format", "--dry-run", "--Werror") + (mql5_sources))
    },
    @{ component = "signal-service"; directory = "signal-pipeline\signal-service"; commands = (python_checks "signal-pipeline\signal-service") },
    @{ component = "trading-desk"; directory = "signal-pipeline\trading-desk"; commands = (python_checks "signal-pipeline\trading-desk") },
    @{ component = "analytics"; directory = "signal-pipeline\analytics"; commands = (python_checks "signal-pipeline\analytics") },
    @{ component = "pine"; directory = "pine"; commands = (python_checks "pine") + , @((python_of "pine"), "pine_lint.py") },
    @{ component = "scripts"; directory = "scripts"; commands = , @("powershell", "-NoProfile", "-File", "Test_Scripts.ps1") },
    @{ component = "docs"; directory = "scripts"; commands = , @("powershell", "-NoProfile", "-File", "Test_Docs.ps1") },
    @{ component = "repository"; directory = "."; commands = , @("gitleaks", "git", ".", "--redact", "--no-banner", "--ignore-gitleaks-allow") }
)

$results = @()


foreach ($check in $checks)
{
    Push-Location (Join-Path $root $check.directory)

    foreach ($command in $check.commands)
    {
        $text = (($command | Select-Object -Skip 1) -join " ") -replace "^-m ", ""

        if ($check.text) { $text = $check.text }

        Write-Host ""
        Write-Host "[$($check.component)] $text" -ForegroundColor cyan

        $global:LASTEXITCODE = 1

        & $command[0] ($command | Select-Object -Skip 1)

        $results += [pscustomobject]@{
            Component = $check.component
            Check     = $text
            Result    = $(if ($LASTEXITCODE -eq 0) { "pass" } else { "FAIL" })
        }
    }

    Pop-Location
}


Write-Host ""
$results | Format-Table -AutoSize | Out-Host

$failed = @($results | Where-Object { $_.Result -ne "pass" }).Count

if ($failed)
{
    Write-Host "$failed check(s) failed" -ForegroundColor red
    exit 1
}

Write-Host "All checks passed" -ForegroundColor green
