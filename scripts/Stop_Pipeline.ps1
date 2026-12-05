<#
.SYNOPSIS
    Stop the pipeline that runs in the background: the supervisor, the trading desk, the signal
    service and the notification service.

.DESCRIPTION
    Use this when Start_Pipeline.ps1 runs without a console of its own, for example from the
    scheduled task. When it runs in a console, Ctrl+C in that console stops the processes that
    the supervisor started, which is narrower than this script. This script stops a supervisor in
    a PowerShell console as well, and that closes the console, because the supervisor runs in its
    process. A supervisor in another host, such as the ISE, is left running with a warning.

    The scheduled task is stopped first, if it is running, and then every supervisor that is left:
    each one that holds its file supervisor-<process ID>.pid in <repo>\logs open, and any process
    that runs Start_Pipeline.ps1.
    The supervisor goes before the other processes, so that it cannot start them again. The desk
    and the signal sources are found by their command line, whatever arguments follow, the same
    way the supervisor finds leftovers when it starts. Every desk and source of this repository is
    stopped, including the ones of a definition file, and copies from other folders are left
    alone. The stop is written to supervisor.log. When a supervisor is still running at the end,
    a warning says so, because it will start the stopped processes again.

.PARAMETER task_name
    Name of the scheduled task. Defaults to AlgoTradingPipeline.

.PARAMETER log_dir
    Folder that holds supervisor.log. Defaults to <repo>\logs.

.EXAMPLE
    .\scripts\Stop_Pipeline.ps1

.EXAMPLE
    .\scripts\Stop_Pipeline.ps1 -WhatIf
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    $task_name = "AlgoTradingPipeline",
    $log_dir = (Join-Path $PSScriptRoot "..\logs")
)


$ErrorActionPreference = "Stop"

$preview = $WhatIfPreference
$WhatIfPreference = $false

Import-Module CimCmdlets, ScheduledTasks

$WhatIfPreference = $preview

$root = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$pipeline = Join-Path $root "signal-pipeline"

# Start_Pipeline.ps1 keeps its supervisor file here, whatever its log_dir is.
$id_dir = Join-Path $root "logs"

# How long a stopped supervisor may take to end.
$wait_seconds = 10

$targets = @(
    @{ label = "supervisor"; name = "p*sh*.exe"; pattern = "*Start_Pipeline.ps1*" },
    @{ label = "trading desk"; name = "python.exe"; pattern = "*$pipeline\trading-desk\*-m trading_desk*" },
    @{ label = "signal service"; name = "python.exe"; pattern = "*$pipeline\signal-service\*-m signal_service*" },
    @{ label = "notification service"; name = "NotificationService.exe"; pattern = "*$pipeline\notification-service\*" }
)




function write_log($message)
{
    if (Test-Path $log_dir)
    {
        Add-Content -Path (Join-Path $log_dir "supervisor.log") -Value "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] $message"
    }
}


function test_open($path)
{
    # True when another process holds the file open, false when no process does, and null when
    # that cannot be told. A running supervisor keeps its file open, and Windows closes the file
    # however the process ends. Another program, such as a virus scanner, may also hold the file
    # for a moment, so the caller checks the process as well.
    try
    {
        [System.IO.File]::Open($path, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::None).Dispose()
        return $false
    }
    catch [System.IO.FileNotFoundException], [System.IO.DirectoryNotFoundException]
    {
        return $false
    }
    catch [System.IO.IOException]
    {
        # 32 is ERROR_SHARING_VIOLATION. Other errors say nothing about who holds the file.
        if (($_.Exception.HResult -band 0xFFFF) -eq 32)
        {
            return $true
        }

        return $null
    }
    catch
    {
        return $null
    }
}


function read_supervisor_files($directory)
{
    # The supervisor files, supervisor-<process ID>.pid, each with its process ID, the time it was
    # written and whether a running supervisor holds it open.
    foreach ($file in @(Get-ChildItem -LiteralPath $directory -Filter "supervisor-*.pid" -File -ErrorAction silentlycontinue))
    {
        if ($file.Name -match '^supervisor-(\d+)\.pid$')
        {
            @{ id = [int]$Matches[1]; path = $file.FullName; written = $file.LastWriteTimeUtc; open = (test_open $file.FullName) }
        }
    }
}


function test_running($id)
{
    # A process that has just been stopped can still be listed for a moment, while it ends.
    $process = Get-Process -Id $id -ErrorAction silentlycontinue

    if (!$process)
    {
        return $false
    }

    try
    {
        return !$process.HasExited
    }
    catch
    {
        # A process of another user or an elevated one does not tell; it counts as running.
        return $true
    }
}


function wait_ended($process)
{
    # Waits on the process object, whose handle the caller opened before the stop, so that a new
    # process with the same ID cannot answer. Wait-Process gives up at once on a process that is
    # still ending. A process that does not allow waiting is checked by its ID instead.
    try
    {
        return $process.WaitForExit($wait_seconds * 1000)
    }
    catch
    {
        $deadline = (Get-Date).AddSeconds($wait_seconds)

        while (test_running $process.Id)
        {
            if ((Get-Date) -ge $deadline)
            {
                return $false
            }

            Start-Sleep -Milliseconds 200
        }

        return $true
    }
}


function find_supervisor_process($file, $processes)
{
    # The supervisor wrote its file after it started, so a process created later only took the ID of
    # a supervisor that has ended, while another program held the old file open.
    @($processes | Where-Object {
            $_.ProcessId -eq $file.id -and $_.ProcessId -ne $PID -and $_.CreationDate -and
            $_.CreationDate.ToUniversalTime() -le $file.written
        })[0]
}


function stop_supervisor_file($file, $processes, $should, $result, [switch] $preview)
{
    # One supervisor file. Every supervisor found goes into seen, so that the search by command line
    # does not handle it again, and one that is still running at the end goes into left.
    if (!$file.open -and $null -ne $file.open)
    {
        # Left by a supervisor that has ended.
        if (!$preview)
        {
            Remove-Item -LiteralPath $file.path -ErrorAction silentlycontinue -WhatIf:$false -Confirm:$false
        }

        return
    }

    $process = find_supervisor_process $file $processes

    if (!$process)
    {
        Write-Verbose "$($file.path) is held open, but no supervisor with process ID $($file.id) is running."
        return
    }

    if ($null -eq $file.open -and $process.CommandLine -like "*Start_Pipeline.ps1*")
    {
        # The search by command line finds this supervisor, as it did before the files.
        Write-Verbose "Could not tell whether the supervisor (pid $($file.id)) holds $($file.path); it is found by its command line."
        return
    }

    $result.found++
    $result.seen += $file.id

    if ($null -eq $file.open)
    {
        Write-Warning "Could not tell whether the supervisor (pid $($file.id)) holds $($file.path), so it is left running."
        $result.left += $file.id
        return
    }

    # Another host, such as the ISE, holds more than the supervisor.
    if (@("powershell.exe", "pwsh.exe") -notcontains $process.Name)
    {
        Write-Warning "The supervisor (pid $($file.id)) runs in $($process.Name), which is left running. Stop the supervisor there with Ctrl+C."
        $result.left += $file.id
        return
    }

    if (!(& $should "supervisor (pid $($file.id))" "Stop"))
    {
        if (!$preview)
        {
            $result.left += $file.id
        }

        return
    }

    # The process object opens its handle when it is first used, so it is used before the stop, and
    # the wait then follows this process. An elevated process refuses the handle.
    $handle = Get-Process -Id $file.id -ErrorAction silentlycontinue

    if ($handle)
    {
        try
        {
            $null = $handle.Handle
        }
        catch
        {
            Write-Verbose "The supervisor (pid $($file.id)) does not give its handle, so the wait checks its ID."
        }

        try
        {
            Stop-Process -Id $file.id -Force -ErrorAction Stop
        }
        catch
        {
            # A supervisor that ended in the meantime, for example with its scheduled task, is stopped.
            if (test_running $file.id)
            {
                Write-Warning "Could not stop the supervisor (pid $($file.id)): $($_.Exception.Message)"
                $result.left += $file.id
                return
            }
        }

        if (!(wait_ended $handle))
        {
            Write-Warning "The supervisor (pid $($file.id)) has not ended within $wait_seconds seconds."
            $result.left += $file.id
            return
        }
    }

    Write-Host "Stopped supervisor (pid $($file.id))"
    Remove-Item -LiteralPath $file.path -ErrorAction silentlycontinue -WhatIf:$false -Confirm:$false
    $result.stopped++
}


function stop_supervisors($files, $processes, $should, $result, [switch] $preview)
{
    # Stops the supervisor of each open file before anything else, so that it cannot start the desks
    # and sources again. A supervisor in a console has no Start_Pipeline.ps1 on its command line, so
    # only its file finds it. Stopping it closes the console, as the supervisor runs in its process.
    # The counts go into $result as they happen, and a problem with one file does not stop the rest.
    foreach ($file in $files)
    {
        try
        {
            stop_supervisor_file $file $processes $should $result -preview:$preview
        }
        catch
        {
            Write-Warning "Could not handle $($file.path): $($_.Exception.Message)"

            if ($result.seen -contains $file.id -and $result.left -notcontains $file.id -and (test_running $file.id))
            {
                $result.left += $file.id
            }
        }
    }
}


function stop_targets($targets, $processes, $skip, $should, $result)
{
    # Every process of a target, found by its name and command line. Supervisors in $skip were
    # already handled by their files.
    foreach ($target in $targets)
    {
        $matching = @($processes | Where-Object {
                $_.ProcessId -ne $PID -and $skip -notcontains $_.ProcessId -and $_.Name -like $target.name -and $_.CommandLine -like $target.pattern
            })

        foreach ($process in $matching)
        {
            $result.found++

            if (& $should "$($target.label) (pid $($process.ProcessId))" "Stop")
            {
                Stop-Process -Id $process.ProcessId -Force -ErrorAction silentlycontinue
                Write-Host "Stopped $($target.label) (pid $($process.ProcessId))"
                $result.stopped++
            }
        }
    }
}


function stop_processes($directory, $targets, $should, [switch] $preview)
{
    # The supervisors first, then the other processes. A problem with the supervisor files must not
    # keep the desks and sources running.
    $result = @{ found = 0; stopped = 0; seen = @(); left = @() }

    try
    {
        stop_supervisors @(read_supervisor_files $directory) @(Get-CimInstance win32_process) $should $result -preview:$preview
    }
    catch
    {
        Write-Warning "Could not check the supervisor files in ${directory}: $($_.Exception.Message)"
    }

    stop_targets $targets @(Get-CimInstance win32_process) $result.seen $should $result

    $result
}


function report_result($found, $stopped, $left, [switch] $preview)
{
    if ($found -eq 0)
    {
        Write-Host "Nothing to stop"
    }

    # A preview stops nothing, so no supervisor will start anything again.
    if ($preview)
    {
        return
    }

    if (@($left).Count -gt 0)
    {
        $names = (@($left) | ForEach-Object { "pid $_" }) -join ", "
        Write-Warning "A supervisor is still running ($names) and will start the stopped processes again. Stop it with Ctrl+C where it runs."

        if ($stopped -gt 0)
        {
            write_log "Pipeline stopped by Stop_Pipeline.ps1, but the supervisor ($names) is still running"
        }
    }
    elseif ($stopped -gt 0)
    {
        write_log "Pipeline stopped by Stop_Pipeline.ps1"
    }
}




$found = 0
$stopped = 0
$task = Get-ScheduledTask -TaskName $task_name -ErrorAction silentlycontinue

if ($task -and $task.State -eq "Running")
{
    $found++

    if ($PSCmdlet.ShouldProcess($task_name, "Stop scheduled task"))
    {
        Stop-ScheduledTask -TaskName $task_name
        Write-Host "Stopped task $task_name"
        $stopped++
    }
}

$should = { param($target, $action) $PSCmdlet.ShouldProcess($target, $action) }
$result = stop_processes $id_dir $targets $should -preview:$WhatIfPreference

report_result -found ($found + $result.found) -stopped ($stopped + $result.stopped) -left $result.left -preview:$WhatIfPreference
