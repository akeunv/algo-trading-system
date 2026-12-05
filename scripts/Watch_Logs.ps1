<#
.SYNOPSIS
    Follow the newest log of the signal service, the trading desk, the notification service or
    the supervisor.

.DESCRIPTION
    Clears the console, shows which log is being followed, and then prints each new line as it
    is written, until Ctrl+C. Run one script per console pane to watch several logs side by side.

    Each start of the desk or of a signal source writes a new log file whose name ends with the
    start time. The newest file is the one with the latest time in its name. Every few seconds the
    script looks for a newer file, and when a process has restarted, it prints a line that names
    the new file and goes on with that one, from its first line.

    When Start_Pipeline.ps1 runs with a definition file, the log names also carry the names from
    that file, such as trading-desk-gold-<time> and signal-service-gold-main-<time>. Without
    -name, the script follows the newest log of that kind from any desk; with -name, only the
    logs of that one process.

.PARAMETER log
    Which log to follow: signal (the signal service), desk (the trading desk), notification (the
    notification service) or supervisor. Defaults to signal.

.PARAMETER name
    The name of one process from the definition file: the desk name for desk (gold), and the desk
    and source names for signal and notification (gold-main). Not used for supervisor.

.PARAMETER lines
    How many existing lines to show before following. Defaults to 0, so only new lines appear.

.PARAMETER log_dir
    Folder that holds the logs. Defaults to <repo>\logs, where Start_Pipeline.ps1 writes them.

.EXAMPLE
    .\scripts\Watch_Logs.ps1 desk

.EXAMPLE
    .\scripts\Watch_Logs.ps1 signal -name gold-main

.EXAMPLE
    .\scripts\Watch_Logs.ps1 supervisor -lines 20
#>
param(
    [ValidateSet("signal", "desk", "notification", "supervisor")]
    [string] $log = "signal",
    [string] $name = "",
    [int] $lines = 0,
    $log_dir = (Join-Path $PSScriptRoot "..\logs")
)


$ErrorActionPreference = "Stop"

$logs = @{
    signal       = @{ prefix = "signal-service"; suffix = ".err.log"; title = "Signal service log" }
    desk         = @{ prefix = "trading-desk"; suffix = ".err.log"; title = "Trading desk log" }
    notification = @{ prefix = "notification-service"; suffix = ".out.log"; title = "Notification service log" }
    supervisor   = @{ file = "supervisor.log"; title = "Supervisor log" }
}

$poll_ms = 500
$check_seconds = 2




function find_newest($selected, $name)
{
    if ($selected.file)
    {
        return Get-ChildItem (Join-Path $log_dir $selected.file) -ErrorAction silentlycontinue
    }

    # The start time comes right before the suffix; with a name, right after the name.
    $middle = if ($name) { "-$([regex]::Escape($name))" } else { "(?:-.+)?" }
    $pattern = "^$([regex]::Escape($selected.prefix))$middle-(\d{8}-\d{6})$([regex]::Escape($selected.suffix))$"

    Get-ChildItem $log_dir -Filter "$($selected.prefix)-*$($selected.suffix)" -ErrorAction silentlycontinue |
        Where-Object { $_.Name -match $pattern } |
        Sort-Object { [regex]::Match($_.Name, $pattern).Groups[1].Value }, Name |
        Select-Object -Last 1
}


function find_next($selected, $name, $file)
{
    # The log to go on with after a restart: a newer file of the same process, or nothing.
    $newest = find_newest $selected $name

    if ($newest -and $newest.Name -ne $file.Name)
    {
        return $newest
    }
}


function open_log($file)
{
    $stream = [IO.File]::Open($file.FullName, "Open", "Read", "ReadWrite, Delete")

    New-Object IO.StreamReader($stream, [Text.Encoding]::UTF8)
}


function write_complete_lines($text)
{
    $parts = @($text -split "`r?`n")

    for ($i = 0; $i -lt $parts.Count - 1; $i++)
    {
        Write-Host $parts[$i]
    }

    return $parts[-1]
}


function follow_log($selected, $name)
{
    if ($name -and $selected.file)
    {
        throw "-name does not apply to the supervisor log"
    }

    $file = find_newest $selected $name

    if (!$file)
    {
        $which = if ($name) { "$log log named $name" } else { "$log log" }

        throw "No $which found in $log_dir; start the pipeline with Start_Pipeline.ps1 first"
    }

    $title = if ($name) { "$($selected.title) $name" } else { $selected.title }

    $host.UI.RawUI.WindowTitle = $title

    Clear-Host
    Write-Host $title -ForegroundColor cyan
    Write-Host ""

    $reader = open_log $file
    $existing = $reader.ReadToEnd() -split "`r?`n"
    $pending = $existing[-1]

    if ($lines -gt 0 -and $existing.Count -gt 1)
    {
        $existing[0..($existing.Count - 2)] | Select-Object -Last $lines | ForEach-Object { Write-Host $_ }
    }

    $next_check = (Get-Date).AddSeconds($check_seconds)

    try
    {
        while ($true)
        {
            $pending = write_complete_lines ($pending + $reader.ReadToEnd())

            if ((Get-Date) -ge $next_check)
            {
                $next_check = (Get-Date).AddSeconds($check_seconds)
                $newest = find_next $selected $name $file

                if ($newest)
                {
                    $pending = write_complete_lines ($pending + $reader.ReadToEnd())

                    if ($pending)
                    {
                        Write-Host $pending
                        $pending = ""
                    }

                    $reader.Dispose()

                    Write-Host ""
                    Write-Host "--- now following $($newest.Name) ---" -ForegroundColor cyan

                    $file = $newest
                    $reader = open_log $file
                }
            }

            Start-Sleep -Milliseconds $poll_ms
        }
    }
    finally
    {
        $reader.Dispose()
    }
}




follow_log $logs[$log] $name
