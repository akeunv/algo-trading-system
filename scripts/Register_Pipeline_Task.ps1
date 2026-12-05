<#
.SYNOPSIS
    Register (or remove) a Task Scheduler task that runs Start_Pipeline.ps1 when the user signs in.

.DESCRIPTION
    The notification service, when chosen, must run in the signed-in user's session, so the
    pipeline starts at logon instead of as a Windows service. The task runs with normal
    (limited) rights, keeps running on battery, has no time limit, ignores a second start while
    it is running, and restarts the supervisor up to restart_count times if the supervisor
    itself fails.

    The task calls Start_Pipeline.ps1 through -Command rather than -File, because -File would
    pass a list of sources as one string.

    With -pipeline, the task passes the full path of the definition file instead of -sources, so
    the supervisor reads the desks and their sources from that file at every start.

.PARAMETER sources
    The signal sources that the task passes to Start_Pipeline.ps1: signal-service,
    notification-service, or both. Defaults to signal-service. Not allowed with -pipeline.

.PARAMETER pipeline
    A definition file for Start_Pipeline.ps1 -pipeline (see pipeline.example.psd1). The file must
    exist when the task is registered.

.PARAMETER task_name
    Name of the scheduled task. Defaults to AlgoTradingPipeline.

.PARAMETER restart_count
    How many times Task Scheduler restarts a failed supervisor.

.PARAMETER stall_seconds
    Passed on to Start_Pipeline.ps1 -stall_seconds when it is given: how long a signal source may
    leave its heartbeat file unchanged before it is restarted. Between 60 and 86400. When it is
    left out, the task runs the supervisor with the supervisor's own default.

.PARAMETER unregister
    Remove the task instead of registering it.

.EXAMPLE
    .\scripts\Register_Pipeline_Task.ps1

.EXAMPLE
    .\scripts\Register_Pipeline_Task.ps1 -sources signal-service, notification-service

.EXAMPLE
    .\scripts\Register_Pipeline_Task.ps1 -pipeline .\scripts\pipeline.psd1

.EXAMPLE
    .\scripts\Register_Pipeline_Task.ps1 -pipeline .\scripts\pipeline.psd1 -stall_seconds 600

.EXAMPLE
    .\scripts\Register_Pipeline_Task.ps1 -unregister
#>
param(
    [ValidateSet("signal-service", "notification-service")]
    [string[]] $sources = @("signal-service"),
    $pipeline = "",
    $task_name = "AlgoTradingPipeline",
    [int] $restart_count = 3,
    [ValidateRange(60, 86400)]
    [int] $stall_seconds,
    [switch] $unregister
)


$ErrorActionPreference = "Stop"


if ($unregister)
{
    Unregister-ScheduledTask -TaskName $task_name -Confirm:$false
    Write-Host "Removed task $task_name"
    return
}


$user = "$env:USERDOMAIN\$env:USERNAME"
$script = (Resolve-Path (Join-Path $PSScriptRoot "Start_Pipeline.ps1")).Path -replace "'", "''"

if ($pipeline)
{
    if ($PSBoundParameters.ContainsKey("sources"))
    {
        throw "-pipeline cannot be given together with -sources; the definition file sets the sources"
    }

    if (!(Test-Path -LiteralPath $pipeline -PathType leaf))
    {
        throw "Pipeline definition not found: $pipeline"
    }

    $definition = (Resolve-Path -LiteralPath $pipeline).ProviderPath -replace "'", "''"
    $options = "-pipeline '$definition'"
}
else
{
    $options = "-sources $(($sources | ForEach-Object { "'$_'" }) -join ",")"
}

if ($PSBoundParameters.ContainsKey("stall_seconds"))
{
    $options += " -stall_seconds $stall_seconds"
}

$action = New-ScheduledTaskAction `
    -Execute    "powershell.exe" `
    -Argument   "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -Command `"& '$script' $options`""

$trigger = New-ScheduledTaskTrigger -AtLogOn -User $user
$principal = New-ScheduledTaskPrincipal -UserId $user -LogonType interactive -RunLevel limited

$settings = New-ScheduledTaskSettingsSet `
    -RestartCount               $restart_count `
    -RestartInterval            (New-TimeSpan -Minutes 1) `
    -ExecutionTimeLimit         ([timespan]::Zero) `
    -MultipleInstances          ignorenew `
    -AllowStartIfOnBatteries `
    -DontStopIfGoingOnBatteries `
    -StartWhenAvailable

Register-ScheduledTask `
    -TaskName       $task_name `
    -Action         $action `
    -Trigger        $trigger `
    -Principal      $principal `
    -Settings       $settings `
    -Description    "Runs the trading desk and the chosen signal sources and restarts them when they exit." `
    -Force | Out-Null

Write-Host "Registered task $task_name for $user"
