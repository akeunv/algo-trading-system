<#
.SYNOPSIS
    Run the trading desk and the chosen signal sources, and restart any of them when it exits.

.DESCRIPTION
    Starts the Python trading desk first and then the signal sources chosen with -sources: the
    Python signal service, the .NET notification service, or both. The signal service is the
    default. The supervisor then checks every process every few seconds. A process that exits is
    restarted after a delay that doubles on each quick failure (up to max_delay_seconds) and resets
    once the process has stayed up for healthy_seconds. Each start writes its own stdout and stderr
    files, and the supervisor writes every start and exit to supervisor.log. Stopping the script
    with Ctrl+C stops the processes it started.

    With -pipeline, the processes come from a definition file instead: one or more desks, each
    with its own address, settings and signal sources. See pipeline.example.psd1 for the format.
    The file and the environment are checked before anything is stopped or started, and every
    problem is reported at once. The config and strategy files of each desk and signal service
    are always passed on the command line, with the default files of the service folder when the
    file leaves them out. The address of each desk comes from its Url alone: the desk gets
    TRADING_DESK_HOST and TRADING_DESK_PORT, each of its signal services gets SIGNAL_DESK_URL, and
    a notification service gets --Relay:BackendUrl. The log file of each process carries the
    names from the file, such as trading-desk-gold-<time> and signal-service-gold-main-<time>.
    The start check also compares the strategy names: every strategy in the strategy file of a
    signal service must be in the strategy file of its desk. strategy_names.py reads the names
    with the Python of the signal service.

    Every health_seconds, the supervisor also asks each desk's /health endpoint whether it can
    trade. When a desk answers that it cannot (for example, the terminal lost its connection), an
    alert is raised but the desk is left running, since a restart would not fix that. When a desk
    does not answer health_misses times in a row, it is treated as hung and restarted. The desks
    are asked one after another, and a desk that does not answer holds up the next one for up to
    health_timeout_seconds.

    Every health_seconds, the supervisor also checks the heartbeat file of each signal source,
    <log_dir>\<process name>.heartbeat. The supervisor names the file to the source at each start
    (SIGNAL_HEARTBEAT for the signal service, Relay__HeartbeatPath for the notification service),
    and the source moves its modified time while it runs. A source whose file has not moved for
    stall_seconds since the file was last written or the source started is treated as stuck: an
    alert is raised and the source is restarted. A source that waits for data still moves its
    file, so this check does not catch a source that receives no data. When the supervisor itself
    was held up, as when the machine slept, it skips one check and writes a line about it. It
    counts as held up when two checks are further apart than the longer of health_seconds and
    check_seconds, plus check_seconds, health_timeout_seconds for each desk and 30 seconds.

    Alerts appear as a Windows notification and as an ALERT line in supervisor.log. One is raised
    when a desk cannot trade or stops answering, when a signal source is stuck, and when a process
    restarts alert_restarts times within alert_minutes. Each alert is raised once and not repeated
    while the same problem lasts. When a desk can trade again or a stuck source moves its file
    again after an alert, a notification says so as well. When the checks and the build before the
    start fail, as when the definition file has a problem, a notification gives the first line of
    the reason, and supervisor.log has the full text.
    Nothing is sent outside the machine.

    Log files older than keep_days are removed when the supervisor starts and once a day after
    that, except the files of the processes that are running. When supervisor.log has grown past
    supervisor_log_mb, it is renamed with the start time and a new one is begun.

    Processes are found by command line, which also catches the interpreter that the venv
    python.exe launcher starts. A process that the supervisor restarts or stops is one whose
    command line ends with the arguments the supervisor gave it, so a copy started by hand with
    other arguments is left alone. On start, every desk, signal service and notification service
    of this repository that is still running is stopped first, including sources that are not
    chosen this time, so that no source runs twice and sends an order twice. The supervisor and the
    processes that started it are never stopped this way, even when their command lines hold the
    file and the arguments of a service.

    The notification service reads Windows notifications of the signed-in user, so this script
    runs in the user session (see Register_Pipeline_Task.ps1), not as a Windows service.

.PARAMETER sources
    The signal sources to run besides the desk: signal-service, notification-service, or both.
    Defaults to signal-service. The notification service needs Relay:SourcePackage to be set.
    Not allowed with -pipeline.

.PARAMETER pipeline
    A definition file of the desks and their signal sources (see pipeline.example.psd1). When it
    is given, -sources, -desk_arguments, -signal_arguments, -notification_arguments and
    -health_url are not allowed, because the file sets them.

.PARAMETER python
    Python interpreter of the trading desk. Defaults to the desk's .venv.

.PARAMETER desk_arguments
    Arguments for the trading desk. Defaults to "-m trading_desk".

.PARAMETER signal_python
    Python interpreter of the signal service. Defaults to the signal service's .venv.

.PARAMETER signal_arguments
    Arguments for the signal service. Defaults to "-m signal_service". Add --config or
    --strategies to run it with other settings or strategies.

.PARAMETER notification
    NotificationService.exe. Defaults to the Release build output. When the notification service
    is chosen, that output is built first when it is missing or when a source file of the project
    is newer than it, as after an update.

.PARAMETER notification_arguments
    Arguments for the notification service. Defaults to none.

.PARAMETER log_dir
    Folder for the supervisor log and the process output. Defaults to <repo>\logs (git-ignored).
    The file by which Stop_Pipeline.ps1 finds a running supervisor, supervisor-<process ID>.pid,
    is always in <repo>\logs, whatever this folder is.

.PARAMETER check_seconds
    How often the processes are checked, and the first restart delay.

.PARAMETER max_delay_seconds
    Longest delay between restarts of a process that keeps failing.

.PARAMETER healthy_seconds
    Uptime after which a process counts as healthy and its restart delay resets.

.PARAMETER health_url
    The desk's health endpoint. Defaults to http://127.0.0.1:5000/health.

.PARAMETER health_seconds
    How often each desk's health is checked, and how long a newly started desk is left alone.

.PARAMETER health_timeout_seconds
    How long one health check waits for the desk's answer before it counts as a miss.

.PARAMETER health_misses
    Health checks in a row without an answer after which a desk is restarted.

.PARAMETER stall_seconds
    How long a signal source may leave its heartbeat file unchanged before it counts as stuck and
    is restarted. Defaults to 180, and at least 60. A strategy that works longer than this on one
    bar counts as stuck as well.

.PARAMETER alert_restarts
    Restarts of one process within alert_minutes that raise an alert.

.PARAMETER alert_minutes
    Time window for counting restarts.

.PARAMETER keep_days
    How many days log files are kept.

.PARAMETER supervisor_log_mb
    Size in megabytes after which supervisor.log is set aside at the next start.

.EXAMPLE
    .\scripts\Start_Pipeline.ps1

.EXAMPLE
    .\scripts\Start_Pipeline.ps1 -sources signal-service, notification-service

.EXAMPLE
    .\scripts\Start_Pipeline.ps1 -pipeline .\scripts\pipeline.psd1

.EXAMPLE
    .\scripts\Start_Pipeline.ps1 -log_dir D:\trading-logs -max_delay_seconds 120
#>
param(
    [ValidateSet("signal-service", "notification-service")]
    [string[]] $sources = @("signal-service"),
    $pipeline = "",
    $python = (Join-Path $PSScriptRoot "..\signal-pipeline\trading-desk\.venv\Scripts\python.exe"),
    $desk_arguments = "-m trading_desk",
    $signal_python = (Join-Path $PSScriptRoot "..\signal-pipeline\signal-service\.venv\Scripts\python.exe"),
    $signal_arguments = "-m signal_service",
    $notification = (Join-Path $PSScriptRoot "..\signal-pipeline\notification-service\src\NotificationService\bin\Release\net10.0-windows10.0.26100.0\NotificationService.exe"),
    $notification_arguments = "",
    $log_dir = (Join-Path $PSScriptRoot "..\logs"),
    [int] $check_seconds = 5,
    [int] $max_delay_seconds = 60,
    [int] $healthy_seconds = 300,
    $health_url = "http://127.0.0.1:5000/health",
    [int] $health_seconds = 30,
    [ValidateRange(1, 3600)]
    [int] $health_timeout_seconds = 5,
    [int] $health_misses = 3,
    [ValidateRange(60, 86400)]
    [int] $stall_seconds = 180,
    [int] $alert_restarts = 3,
    [int] $alert_minutes = 10,
    [int] $keep_days = 14,
    [int] $supervisor_log_mb = 5
)


$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"

$pipeline_dir = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot "..\signal-pipeline"))
$services = @()

# The project whose Release build output is the default notification service program.
$notification_project = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot "..\signal-pipeline\notification-service\src\NotificationService"))

# Reads the strategy names of the strategy files for the start check of a definition file.
$names_script = Join-Path $PSScriptRoot "strategy_names.py"

# The folder of the supervisor files, the same whatever log_dir is, so that Stop_Pipeline.ps1 finds
# every supervisor.
$id_dir = Join-Path $PSScriptRoot "..\logs"

$powershell_app_id = "{1AC14E77-02E7-4E5D-B744-2EB1AE5198B7}\WindowsPowerShell\v1.0\powershell.exe"

# Environment variables that set the symbol of a desk or a signal service. With a definition file
# they would give every desk or every signal service the same symbol, so they must not be set.
$per_desk_variables = @("MT5_SYMBOL", "SIGNAL_MT5_SYMBOL", "SIGNAL_BYBIT_SYMBOL")

# Parameters that a definition file replaces, so they cannot be given together with -pipeline.
$replaced_by_pipeline = @("sources", "desk_arguments", "signal_arguments", "notification_arguments", "health_url")




function write_log($message)
{
    $line = "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] $message"

    Write-Host $line
    Add-Content -Path (Join-Path $log_dir "supervisor.log") -Value $line
}


function remove_old_logs([switch] $rotate)
{
    $supervisor_log = Join-Path $log_dir "supervisor.log"

    if ($rotate -and (Test-Path $supervisor_log) -and (Get-Item $supervisor_log).Length -gt $supervisor_log_mb * 1MB)
    {
        Rename-Item $supervisor_log "supervisor-$(Get-Date -Format 'yyyyMMdd-HHmmss').log"
    }

    $cutoff = (Get-Date).AddDays(-$keep_days)
    $in_use = @($services | Where-Object { $_.output } | ForEach-Object { "$($_.output).out.log", "$($_.output).err.log" })

    $old = @(Get-ChildItem $log_dir -Filter "*.log" |
            Where-Object { $_.Name -ne "supervisor.log" -and $_.LastWriteTime -lt $cutoff -and $in_use -notcontains $_.FullName })

    foreach ($file in $old)
    {
        Remove-Item $file.FullName -ErrorAction silentlycontinue
    }

    if ($old.Count -gt 0)
    {
        write_log "Removed $($old.Count) log files older than $keep_days days"
    }
}


function send_alert($service, $problem, $detail)
{
    write_log "ALERT $($service.name) ${problem}: $detail"
    show_notification "$($service.label) $problem" $detail
}


function describe_duration($duration)
{
    if ($duration.TotalSeconds -lt 60)
    {
        return "$([math]::Max(1, [int]$duration.TotalSeconds)) seconds"
    }

    return "$([math]::Max(1, [int]$duration.TotalMinutes)) minutes"
}


function show_notification($title, $detail)
{
    try
    {
        $manager = [Windows.UI.Notifications.ToastNotificationManager, Windows.UI.Notifications, ContentType = WindowsRuntime]
        $template = $manager::GetTemplateContent([Windows.UI.Notifications.ToastTemplateType]::ToastText02)
        $texts = $template.GetElementsByTagName("text")
        $detail = $detail.Substring(0, 1).ToUpper() + $detail.Substring(1)

        $null = $texts.Item(0).AppendChild($template.CreateTextNode($title))
        $null = $texts.Item(1).AppendChild($template.CreateTextNode($detail))

        $manager::CreateToastNotifier($powershell_app_id).Show([Windows.UI.Notifications.ToastNotification]::new($template))
    }
    catch
    {
        write_log "Could not show a notification: $($_.Exception.Message)"
    }
}


function test_arguments($bound)
{
    # Returns the parameters given together with -pipeline that the definition file replaces.
    @($replaced_by_pipeline | Where-Object { $bound.ContainsKey($_) } | ForEach-Object { "-$_" })
}


function read_pipeline($path)
{
    if (!(Test-Path -LiteralPath $path -PathType leaf))
    {
        throw "Pipeline definition not found: $path"
    }

    try
    {
        Import-PowerShellDataFile -LiteralPath $path -ErrorAction Stop
    }
    catch
    {
        # The message of a parse error can quote the whole file, values included, so it is not
        # written to the log.
        throw "Pipeline definition $path cannot be read; it must be a PowerShell data file of plain values"
    }
}


function resolve_file($directory, $path)
{
    # A relative path is taken from the folder of the service that reads the file.
    [System.IO.Path]::GetFullPath([System.IO.Path]::Combine($directory, $path))
}


function test_keys($table, $allowed, $where)
{
    @($table.Keys | Where-Object { $allowed -notcontains $_ } | ForEach-Object { "$where has an unknown key $_" })
}


function test_loopback_host($url)
{
    # True for a host that only this machine can reach: localhost, or an address of 127.0.0.0/8 or
    # ::1. The desk has no authentication or TLS of its own, and the supervisor runs every part on
    # this machine, so no other host is needed. Three loopback forms are refused because the desk
    # cannot bind them: 127.0.0.0, 127.255.255.255, and an address in the mapped IPv6 form, where
    # the desk listens on IPv6 only.
    if ($url.Host -eq "localhost")
    {
        return $true
    }

    $address = $null

    if (![System.Net.IPAddress]::TryParse($url.DnsSafeHost, [ref] $address))
    {
        return $false
    }

    if ($address.IsIPv4MappedToIPv6 -or ![System.Net.IPAddress]::IsLoopback($address))
    {
        return $false
    }

    $address.AddressFamily -ne "InterNetwork" -or @("127.0.0.0", "127.255.255.255") -notcontains "$address"
}


function test_name($value, $where)
{
    if (!($value -is [string]) -or $value -cnotmatch "^[a-z0-9]+\z")
    {
        return "$where needs a Name of lowercase letters and digits only"
    }
}


function test_file($table, $key, $directory, $where)
{
    # A key that is left out means the default file of the service folder, which is passed on the
    # command line as well, so it must exist too.
    if ($table.ContainsKey($key) -and (!($table[$key] -is [string]) -or !$table[$key]))
    {
        return "$where has an empty $key"
    }

    $path = file_of $table $key $directory

    if (!(Test-Path -LiteralPath $path -PathType leaf))
    {
        return "$where $key not found: $path"
    }
}


function test_pipeline($definition)
{
    # Returns every problem in the definition, so that all of them can be reported at once.
    $problems = @(test_keys $definition @("Desks") "The definition")
    $desks = @(if ($definition.ContainsKey("Desks")) { $definition["Desks"] })

    if ($desks.Count -eq 0)
    {
        return $problems + "The definition needs Desks with at least one desk"
    }

    $names = @()
    $ports = @()
    $notifications = 0

    for ($i = 0; $i -lt $desks.Count; $i++)
    {
        $desk = $desks[$i]
        $where = "Desk $($i + 1)"

        if (!($desk -is [hashtable]))
        {
            $problems += "$where is not a table"
            continue
        }

        $problems += test_name $desk["Name"] $where

        if ($desk["Name"] -is [string])
        {
            $where = "Desk $($desk["Name"])"

            if ($names -contains $desk["Name"])
            {
                $problems += "$where is defined twice"
            }

            $names += $desk["Name"]
        }

        $problems += test_keys $desk @("Name", "Url", "Config", "Strategies", "Sources") $where

        $url = $desk["Url"] -as [uri]

        # The desk listens where its Url says and serves plain HTTP, so the Url holds only http, a
        # loopback host and an explicit port, with no path or user name.
        if (!($desk["Url"] -is [string]) -or !$url -or !$url.IsAbsoluteUri -or $url.Scheme -ne "http" -or
            $desk["Url"] -notmatch ":\d+/?$" -or $url.Port -lt 1 -or !(test_loopback_host $url) -or
            $url.AbsolutePath -ne "/" -or $url.Query -or $url.Fragment -or $url.UserInfo)
        {
            $problems += "$where needs a Url such as http://127.0.0.1:5000, with http, a loopback host and a port"
        }
        elseif ($ports -contains $url.Port)
        {
            # Two desks on one port of this machine would not both start, even with other host names.
            $problems += "$where has the same port as another desk"
        }
        else
        {
            $ports += $url.Port
        }

        $problems += test_file $desk "Config" "$pipeline_dir\trading-desk" $where
        $problems += test_file $desk "Strategies" "$pipeline_dir\trading-desk" $where

        $desk_sources = @(if ($desk.ContainsKey("Sources")) { $desk["Sources"] })

        if ($desk_sources.Count -eq 0)
        {
            $problems += "$where needs Sources with at least one signal source"
            continue
        }

        $source_names = @()

        foreach ($source in $desk_sources)
        {
            if (!($source -is [hashtable]))
            {
                $problems += "$where has a source that is not a table"
                continue
            }

            $source_where = "Source $($source["Name"]) of $where"
            $problems += test_name $source["Name"] $source_where

            if ($source_names -contains $source["Name"])
            {
                $problems += "$source_where is defined twice"
            }

            $source_names += $source["Name"]

            $kind = if ($source["Kind"] -is [string]) { $source["Kind"] } else { "" }

            switch ($kind)
            {
                "signal-service"
                {
                    $problems += test_keys $source @("Kind", "Name", "Config", "Strategies") $source_where
                    $problems += test_file $source "Config" "$pipeline_dir\signal-service" $source_where
                    $problems += test_file $source "Strategies" "$pipeline_dir\signal-service" $source_where
                }
                "notification-service"
                {
                    $problems += test_keys $source @("Kind", "Name", "Arguments") $source_where
                    $notifications++

                    if ($source.ContainsKey("Arguments") -and !($source["Arguments"] -is [string]))
                    {
                        $problems += "$source_where needs Arguments as one string"
                    }
                }
                default
                {
                    $problems += "$source_where needs a Kind of signal-service or notification-service"
                }
            }
        }
    }

    if ($notifications -gt 1)
    {
        # Two copies would read the same notifications and send each signal twice.
        $problems += "The definition has $notifications notification services; at most one is allowed"
    }

    @($problems | Where-Object { $_ })
}


function test_environment
{
    @($per_desk_variables | Where-Object { [System.Environment]::GetEnvironmentVariable($_) } | ForEach-Object {
            "The environment variable $_ is set; with a definition file it would apply to every desk alike, so remove it and set the symbol in each settings file"
        })
}


function existing_strategy_file($table, $directory)
{
    # The strategy file of a desk or source, or nothing when test_pipeline has already reported it
    # as empty or missing.
    if ($table.ContainsKey("Strategies") -and (!($table["Strategies"] -is [string]) -or !$table["Strategies"]))
    {
        return
    }

    $path = file_of $table "Strategies" $directory

    if (Test-Path -LiteralPath $path -PathType leaf)
    {
        $path
    }
}


function read_strategy_names($paths)
{
    # A table from each path to its names or its error, read by strategy_names.py with the Python
    # of the signal service, which has the TOML reader. Throws when the names cannot be read.
    if (!(Test-Path -LiteralPath $signal_python -PathType leaf))
    {
        throw "the Python of the signal service was not found: $signal_python"
    }

    # A line on stderr must not stop the script, so it is dropped here.
    $ErrorActionPreference = "Continue"
    $output = & $signal_python -I $names_script @paths 2>$null

    if ($LASTEXITCODE -ne 0)
    {
        throw "$names_script ended with code $LASTEXITCODE"
    }

    try
    {
        $result = ($output -join "`n") | ConvertFrom-Json -ErrorAction Stop
    }
    catch
    {
        throw "$names_script did not print the names as JSON"
    }

    $table = @{}

    foreach ($property in @($result.PSObject.Properties))
    {
        $table[$property.Name] = $property.Value
    }

    $table
}


function test_strategy_names($definition)
{
    # A desk acts only on the strategies in its own strategy file, so every strategy that a signal
    # service of the desk runs must be there. The names are compared case by case, as the desk does.
    $pairs = @()

    foreach ($desk in @(if ($definition -is [hashtable] -and $definition.ContainsKey("Desks")) { $definition["Desks"] }))
    {
        if (!($desk -is [hashtable]) -or !$desk.ContainsKey("Sources"))
        {
            continue
        }

        $desk_file = existing_strategy_file $desk "$pipeline_dir\trading-desk"

        foreach ($source in @($desk["Sources"]))
        {
            if (!$desk_file -or !($source -is [hashtable]) -or $source["Kind"] -ne "signal-service")
            {
                continue
            }

            $source_file = existing_strategy_file $source "$pipeline_dir\signal-service"

            if ($source_file)
            {
                $pairs += @{ desk = $desk["Name"]; source = $source["Name"]; desk_file = $desk_file; source_file = $source_file }
            }
        }
    }

    if ($pairs.Count -eq 0)
    {
        return
    }

    # Windows paths that differ only in case name one file, and JSON keys must not repeat that way.
    $paths = @()

    foreach ($path in @($pairs | ForEach-Object { $_.desk_file; $_.source_file }))
    {
        if ($paths -notcontains $path)
        {
            $paths += $path
        }
    }

    try
    {
        $read = read_strategy_names $paths
    }
    catch
    {
        return "The strategy names cannot be compared: $($_.Exception.Message)"
    }

    $problems = @()

    foreach ($pair in $pairs)
    {
        $desk_names = $read[$pair.desk_file]
        $source_names = $read[$pair.source_file]

        foreach ($file in @($pair.desk_file, $pair.source_file))
        {
            if (!$read[$file])
            {
                $problems += "Strategy file $file cannot be read: no names came back"
            }
            elseif ($read[$file].error)
            {
                $problems += "Strategy file $file cannot be read: $($read[$file].error)"
            }
        }

        if (!$desk_names -or $desk_names.error -or !$source_names -or $source_names.error)
        {
            continue
        }

        foreach ($name in @($source_names.names))
        {
            if (@($desk_names.names) -cnotcontains $name)
            {
                $problems += "Source $($pair.source) of Desk $($pair.desk) runs strategy $name that the desk's strategy file does not have: $($pair.desk_file)"
            }
        }
    }

    @($problems | Select-Object -Unique)
}


function test_services($services)
{
    # Two processes with the same command line read the same files, so they would send each
    # signal twice, and stopping one would stop the other. Two desks with the same settings file
    # trade the same symbol in the same account, and a desk tells its positions apart only by
    # symbol and strategy name, so one desk could close the positions of the other.
    $seen = @{}
    $configs = @{}

    foreach ($service in $services)
    {
        $key = "$($service.file) $($service.arguments)".ToLower()

        if ($seen.ContainsKey($key))
        {
            "$($service.name) would run with the same files as $($seen[$key]); give one of them its own Config or Strategies"
        }
        else
        {
            $seen[$key] = $service.name
        }

        if ($service.config)
        {
            $config = $service.config.ToLower()

            if ($configs.ContainsKey($config))
            {
                "$($service.name) would use the same settings file as $($configs[$config]); give each desk its own Config"
            }
            else
            {
                $configs[$config] = $service.name
            }
        }
    }
}


function uses_notification($definition)
{
    if ($definition)
    {
        return [bool]@($definition["Desks"] | ForEach-Object { $_["Sources"] } | Where-Object { $_["Kind"] -eq "notification-service" }).Count
    }

    return $sources -contains "notification-service"
}


function known_services
{
    # Every kind of process the supervisor can run, chosen or not, with full paths so that
    # leftovers of any of them can be found by command line. The desk comes first.
    @(
        @{ name = "trading-desk"; label = "Trading desk"; file = $python; arguments = $desk_arguments; directory = "$pipeline_dir\trading-desk"; heartbeat = $null },
        @{ name = "signal-service"; label = "Signal service"; file = $signal_python; arguments = $signal_arguments; directory = "$pipeline_dir\signal-service"; heartbeat = "SIGNAL_HEARTBEAT" },
        @{ name = "notification-service"; label = "Notification service"; file = $notification; arguments = $notification_arguments; directory = (Split-Path $notification); heartbeat = "Relay__HeartbeatPath" }
    ) | ForEach-Object {
        $_.file = [System.IO.Path]::GetFullPath($_.file)
        $_.directory = [System.IO.Path]::GetFullPath($_.directory)
        $_
    }
}


function file_of($table, $key, $directory)
{
    # The file named in the definition, or the default file in the folder of the service. It is
    # always passed on the command line, so that an environment variable such as SIGNAL_CONFIG
    # cannot make the process read another file than the one the supervisor compared.
    $default = @{ Config = "config.toml"; Strategies = "strategies.toml" }[$key]
    $name = if ($table.ContainsKey($key)) { $table[$key] } else { $default }

    resolve_file $directory $name
}


function file_arguments($table, $directory)
{
    " --config `"$(file_of $table "Config" $directory)`" --strategies `"$(file_of $table "Strategies" $directory)`""
}


function build_services($known, $definition)
{
    $kinds = @{}

    foreach ($kind in $known)
    {
        $kinds[$kind.name] = $kind
    }

    if (!$definition)
    {
        $desk = $kinds["trading-desk"]
        $chosen = @(new_service $desk.name $desk.label $desk.file $desk.arguments $desk.directory $health_url)

        foreach ($kind in $known | Where-Object { $sources -contains $_.name })
        {
            $chosen += watch_heartbeat (new_service $kind.name $kind.label $kind.file $kind.arguments $kind.directory) $kind.heartbeat
        }

        return $chosen
    }

    $chosen = @()

    foreach ($desk in @($definition["Desks"]))
    {
        $kind = $kinds["trading-desk"]
        $url = $desk["Url"].TrimEnd("/")
        $address = [uri] $url
        $arguments = $kind.arguments + (file_arguments $desk $kind.directory)

        # The Url decides where the desk listens and where its sources send, over the settings
        # files, so the two cannot disagree.
        $service = new_service "$($kind.name)-$($desk["Name"])" "$($kind.label) $($desk["Name"])" $kind.file $arguments $kind.directory "$url/health"
        $service.environment = @{ TRADING_DESK_HOST = $address.Host; TRADING_DESK_PORT = "$($address.Port)" }
        $service.config = file_of $desk "Config" $kind.directory
        $chosen += $service

        foreach ($source in @($desk["Sources"]))
        {
            $kind = $kinds[$source["Kind"]]
            $name = "$($desk["Name"])-$($source["Name"])"

            if ($source["Kind"] -eq "signal-service")
            {
                $arguments = $kind.arguments + (file_arguments $source $kind.directory)
            }
            else
            {
                $arguments = "--Relay:BackendUrl=$url"

                if ($source["Arguments"])
                {
                    $arguments += " $($source["Arguments"])"
                }
            }

            $service = new_service "$($kind.name)-$name" "$($kind.label) $name" $kind.file $arguments.Trim() $kind.directory

            if ($source["Kind"] -eq "signal-service")
            {
                $service.environment = @{ SIGNAL_DESK_URL = "$url/order" }
            }

            $chosen += watch_heartbeat $service $kind.heartbeat
        }
    }

    $chosen
}


function watch_heartbeat($service, $variable)
{
    # A signal source gets the path of its heartbeat file in this variable at each start, and the
    # file is checked every health_seconds.
    $service.heartbeat_variable = $variable
    $service.stall = @{
        next_check = Get-Date
        last_check = $null
        problem    = $null
    }

    $service
}


function new_service($name, $label, $file, $arguments, $directory, $health_url = $null)
{
    if (!(Test-Path $file))
    {
        throw "$name not found: $file"
    }

    $service = @{
        name        = $name
        label       = $label
        file        = (Resolve-Path $file).Path
        arguments   = $arguments
        directory   = $directory
        process     = $null
        started     = $null
        delay       = $check_seconds
        next_start  = Get-Date
        restarts    = @()
        alerted     = $false
        output      = $null
        environment = @{}
    }

    if ($health_url)
    {
        $service.health_url = $health_url
        $service.health = @{
            next_check = Get-Date
            misses     = 0
            problem    = $null
        }
    }

    $service
}


function start_service($service)
{
    $stamp = Get-Date -Format "yyyyMMdd-HHmmss"
    $output = Join-Path $log_dir "$($service.name)-$stamp"

    $options = @{
        FilePath               = $service.file
        WorkingDirectory       = $service.directory
        RedirectStandardOutput = "$output.out.log"
        RedirectStandardError  = "$output.err.log"
        WindowStyle            = "Hidden"
        PassThru               = $true
    }

    if ($service.arguments)
    {
        $options.ArgumentList = $service.arguments
    }

    # Start-Process of Windows PowerShell has no environment parameter, so the variables of the
    # service are set for the moment of the start, which the new process inherits, and then put back.
    $saved = @{}
    $environment = @{}

    if ($service.environment)
    {
        $environment += $service.environment
    }

    if ($service.heartbeat_variable)
    {
        $service.heartbeat = Join-Path $log_dir "$($service.name).heartbeat"
        $environment[$service.heartbeat_variable] = $service.heartbeat
    }

    foreach ($name in @($environment.Keys))
    {
        $saved[$name] = [System.Environment]::GetEnvironmentVariable($name)
        [System.Environment]::SetEnvironmentVariable($name, $environment[$name])
    }

    try
    {
        $service.process = Start-Process @options
    }
    finally
    {
        foreach ($name in $saved.Keys)
        {
            [System.Environment]::SetEnvironmentVariable($name, $saved[$name])
        }
    }
    $service.started = Get-Date
    $service.output = $output
    $null = $service.process.Handle

    write_log "Started $($service.name) (pid $($service.process.Id))"
}


function check_service($service)
{
    if ($service.process -and !$service.process.HasExited)
    {
        return
    }

    if ($service.process)
    {
        $uptime = [int]((Get-Date) - $service.started).TotalSeconds
        $code = $service.process.ExitCode

        if ($uptime -ge $healthy_seconds)
        {
            $service.delay = $check_seconds
        }
        else
        {
            $service.delay = [math]::Min($service.delay * 2, $max_delay_seconds)
        }

        $service.next_start = (Get-Date).AddSeconds($service.delay)
        $service.process = $null

        write_log "$($service.name) exited with code $code after $uptime s; restarting in $($service.delay) s"

        count_restart $service
    }

    if ((Get-Date) -ge $service.next_start)
    {
        start_service $service
    }
}


function count_restart($service)
{
    $since = (Get-Date).AddMinutes(-$alert_minutes)
    $service.restarts = @($service.restarts | Where-Object { $_ -gt $since }) + (Get-Date)

    if ($service.restarts.Count -lt $alert_restarts)
    {
        $service.alerted = $false
    }
    elseif (!$service.alerted)
    {
        $duration = describe_duration ((Get-Date) - $service.restarts[0])

        send_alert $service "keeps failing" "Restarted $($service.restarts.Count) times in $duration"
        $service.alerted = $true
    }
}


function read_health($url)
{
    try
    {
        $null = Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec $health_timeout_seconds

        return @{ answered = $true; ok = $true }
    }
    catch
    {
        $response = $_.Exception.Response

        if (!$response)
        {
            return @{ answered = $false; ok = $false }
        }

        $reason = "status $([int]$response.StatusCode)"

        if ($_.ErrorDetails -and $_.ErrorDetails.Message -match '"reason"\s*:\s*"([^"]+)"')
        {
            $reason = $Matches[1]
        }

        return @{ answered = $true; ok = $false; reason = $reason }
    }
}


function check_health($desk)
{
    $health = $desk.health

    if ((Get-Date) -lt $health.next_check)
    {
        return
    }

    $health.next_check = (Get-Date).AddSeconds($health_seconds)

    if (!$desk.process -or $desk.process.HasExited -or ((Get-Date) - $desk.started).TotalSeconds -lt $health_seconds)
    {
        return
    }

    $result = read_health $desk.health_url

    if ($result.ok)
    {
        if ($health.problem)
        {
            write_log "$($desk.name) is healthy again"
            show_notification "$($desk.label) is healthy again" "Ready to trade"
        }

        $health.misses = 0
        $health.problem = $null
    }
    elseif ($result.answered)
    {
        $health.misses = 0

        if ($health.problem -ne "cannot trade: $($result.reason)")
        {
            send_alert $desk "cannot trade" $result.reason
            $health.problem = "cannot trade: $($result.reason)"
        }
    }
    else
    {
        $health.misses++
        write_log "$($desk.name) did not answer the health check ($($health.misses) of $health_misses)"

        if ($health.misses -ge $health_misses)
        {
            $health.misses = 0

            if ($health.problem -ne "not answering")
            {
                send_alert $desk "is not answering" "Restarted after $health_misses missed health checks"
                $health.problem = "not answering"
            }

            stop_service $desk
        }
    }
}


function check_stall($service)
{
    # The age of the heartbeat counts from the newer of the last write and this start, so a file
    # left by an earlier process does not count, and a source that has not written yet has until
    # stall_seconds after its start.
    $stall = $service.stall
    $now = Get-Date

    if ($now -lt $stall.next_check)
    {
        return
    }

    $last = $stall.last_check
    $stall.last_check = $now
    $stall.next_check = $now.AddSeconds($health_seconds)

    # After the machine slept or the supervisor was held up, every file is old for that reason.
    # Two checks are apart by the longer of the two periods, plus up to one more loop round and a
    # health check that waits for the full time limit on each desk. Over that and half a minute
    # more, the supervisor was held up.
    $desks = @($services | Where-Object { $_.health }).Count
    $longest = [math]::Max($health_seconds, $check_seconds) + $check_seconds + $health_timeout_seconds * $desks + 30

    if ($last -and ($now - $last).TotalSeconds -gt $longest)
    {
        write_log "Skipped the heartbeat check of $($service.name) after the supervisor was held up for $([int]($now - $last).TotalSeconds) s"
        return
    }

    if (!$service.process -or $service.process.HasExited)
    {
        return
    }

    $started = $service.started.ToUniversalTime()
    $file = Get-Item -LiteralPath $service.heartbeat -ErrorAction SilentlyContinue
    $written = if ($file -and $file.LastWriteTimeUtc -gt $started) { $file.LastWriteTimeUtc } else { $null }
    $since = if ($written) { $written } else { $started }
    $age = [math]::Max(0, ($now.ToUniversalTime() - $since).TotalSeconds)

    if ($age -gt $stall_seconds)
    {
        write_log "$($service.name) has not moved its heartbeat file for $([int]$age) s"

        if ($stall.problem -ne "stalled")
        {
            send_alert $service "is stuck" "Restarted after its heartbeat stopped for $(describe_duration ([timespan]::FromSeconds($age)))"
            $stall.problem = "stalled"
        }

        stop_service $service
    }
    elseif ($stall.problem -and $written)
    {
        write_log "$($service.name) is running again"
        show_notification "$($service.label) is running again" "Its heartbeat moves again"
        $stall.problem = $null
    }
}


function test_command_line($command_line, $file, $arguments)
{
    # True when the command line runs the file with exactly these arguments at its end. The venv
    # launcher and the interpreter it starts both carry the launcher's command line.
    $line = "$command_line".Trim()
    $arguments = "$arguments".Trim()

    if ($line.IndexOf($file, [System.StringComparison]::OrdinalIgnoreCase) -lt 0)
    {
        return $false
    }

    if ($arguments)
    {
        return $line.EndsWith(" $arguments", [System.StringComparison]::OrdinalIgnoreCase)
    }

    return $line -match ([regex]::Escape($file) + '"?$')
}


function own_process_ids($processes)
{
    # The supervisor and the processes that started it. Their command lines can hold the file and
    # the arguments of a service, when those were given to the supervisor, so they are never stopped
    # as a service. A parent counts only when it was created before its child, because Windows can
    # give the ID of a parent that has ended to a new process. The search stops at the first parent
    # that is missing or has no creation date, so the processes above it are not protected.
    $ids = @($PID)
    $child = @($processes | Where-Object { $_.ProcessId -eq $PID })[0]

    while ($child -and $child.ParentProcessId -and $ids -notcontains $child.ParentProcessId)
    {
        $parent = @($processes | Where-Object { $_.ProcessId -eq $child.ParentProcessId })[0]

        if (!$parent -or !$parent.CreationDate -or !$child.CreationDate -or $parent.CreationDate -gt $child.CreationDate)
        {
            break
        }

        $ids += $parent.ProcessId
        $child = $parent
    }

    $ids
}


function stop_service($service)
{
    $processes = @(Get-CimInstance win32_process)
    $own = own_process_ids $processes

    $processes |
        Where-Object { $own -notcontains $_.ProcessId -and (test_command_line $_.CommandLine $service.file $service.arguments) } |
        ForEach-Object {
            Stop-Process -Id $_.ProcessId -Force -ErrorAction silentlycontinue
            write_log "Stopped $($service.name) (pid $($_.ProcessId))"
        }
}


function stop_leftovers($known)
{
    # Any copy of a process this repository runs, whatever arguments follow, so that a source
    # left over from a killed supervisor cannot send orders next to the new one.
    $all = @(Get-CimInstance win32_process)
    $own = own_process_ids $all
    $processes = @($all | Where-Object { $own -notcontains $_.ProcessId })

    foreach ($kind in $known)
    {
        $processes |
            Where-Object { $_.CommandLine -like "*$([WildcardPattern]::Escape($kind.file))*$([WildcardPattern]::Escape($kind.arguments))*" } |
            ForEach-Object {
                Stop-Process -Id $_.ProcessId -Force -ErrorAction silentlycontinue
                write_log "Stopped $($kind.name) (pid $($_.ProcessId))"
            }
    }
}


function build_notification
{
    write_log "Building the notification service"
    dotnet build $notification_project --configuration Release | Out-Null

    if ($LASTEXITCODE -ne 0)
    {
        throw "Building the notification service failed; run dotnet build $notification_project to see why"
    }
}


function test_notification_build
{
    # True when the notification service must be built first: its program is missing, or it is the
    # Release build output of the project and a source file is newer than the built assembly. A Debug
    # build or a program elsewhere is left as it is, since only the Release build is made. An older
    # build would run without the settings that the supervisor relies on, such as the heartbeat.
    if (!(Test-Path -LiteralPath $notification -PathType leaf))
    {
        return $true
    }

    $program = [System.IO.Path]::GetFullPath($notification)

    if (!$program.StartsWith("$notification_project\bin\Release\", [System.StringComparison]::OrdinalIgnoreCase))
    {
        return $false
    }

    $built = Get-Item -LiteralPath ([System.IO.Path]::ChangeExtension($program, ".dll")) -ErrorAction silentlycontinue

    if (!$built)
    {
        return $true
    }

    $newer = @(Get-ChildItem -LiteralPath $notification_project -Recurse -File -Include "*.cs", "*.csproj" |
            Where-Object { $_.FullName.Substring($notification_project.Length) -notmatch "^\\(bin|obj)\\" -and $_.LastWriteTimeUtc -gt $built.LastWriteTimeUtc })

    $newer.Count -gt 0
}


function prepare_services($bound)
{
    # Everything that can fail before a process is touched: the arguments, the definition file,
    # the build of the notification service and the files of every process. Only a build that
    # replaces an older program touches a process: it stops a notification service that is still
    # running, which holds the program open, once every check has passed.
    $definition = $null

    if ($pipeline)
    {
        $conflicts = test_arguments $bound

        if ($conflicts.Count -gt 0)
        {
            throw "-pipeline cannot be given together with $($conflicts -join ', '); the definition file sets them"
        }

        $definition = read_pipeline $pipeline
        $problems = @(test_pipeline $definition) + @(test_environment) + @(test_strategy_names $definition)

        if ($problems.Count -gt 0)
        {
            throw "Pipeline definition $pipeline has problems:`n  $($problems -join "`n  ")"
        }
    }

    $build = (uses_notification $definition) -and (test_notification_build)

    if ($build -and !(Test-Path -LiteralPath $notification -PathType leaf))
    {
        build_notification
        $build = $false
    }

    $known = known_services
    $services = @(build_services $known $definition)
    $problems = @(if ($definition) { test_services $services })

    if ($problems.Count -gt 0)
    {
        throw "Pipeline definition $pipeline has problems:`n  $($problems -join "`n  ")"
    }

    if ($build)
    {
        stop_leftovers @($known | Where-Object { $_.name -eq "notification-service" })

        try
        {
            build_notification
        }
        catch
        {
            throw "$($_.Exception.Message); any notification service that was still running has been stopped for the build"
        }
    }

    @{ known = $known; services = $services }
}


function open_supervisor_id
{
    # Stop_Pipeline.ps1 finds a running supervisor by supervisor-<process ID>.pid, because a
    # supervisor in a console has no Start_Pipeline.ps1 on the command line of its process. The
    # file stays open until the supervisor ends, and Windows closes it however the process ends, so
    # a file that is open belongs to a running supervisor. The pipeline runs on without the file.
    # The handle is not inheritable (no FileShare.Inheritable), so the processes that the
    # supervisor starts do not keep the file open after it ends.
    try
    {
        New-Item -ItemType directory -Path $id_dir -Force | Out-Null
        $path = Join-Path $id_dir "supervisor-$PID.pid"
        $stream = [System.IO.File]::Open($path, [System.IO.FileMode]::Create, [System.IO.FileAccess]::Write, [System.IO.FileShare]::Read)
        $script:id_file = @{ path = $path; stream = $stream }
    }
    catch
    {
        write_log "Could not open the supervisor file in $id_dir, so Stop_Pipeline.ps1 finds this supervisor only by its command line: $($_.Exception.Message)"
    }
}


function close_supervisor_id
{
    if ($script:id_file)
    {
        $id_file.stream.Dispose()
        Remove-Item -LiteralPath $id_file.path -ErrorAction silentlycontinue
        $script:id_file = $null
    }
}


function run_supervisor($bound)
{
    try
    {
        $prepared = prepare_services $bound
    }
    catch
    {
        # A scheduled task runs the supervisor without a window, so the reason is also shown as a
        # notification: its first line, with the full text in supervisor.log.
        write_log "Supervisor could not start: $($_.Exception.Message)"
        $reason = "$($_.Exception.Message)".Split("`n")[0].Trim().TrimEnd(":").TrimEnd()
        show_notification "Pipeline did not start" "See supervisor.log. $reason"
        throw
    }

    $script:services = $prepared.services

    remove_old_logs -rotate

    $next_cleanup = (Get-Date).AddDays(1)
    $from = if ($pipeline) { " from $((Resolve-Path -LiteralPath $pipeline).ProviderPath)" } else { "" }

    write_log "Supervisor started with $(($services | ForEach-Object { $_.name }) -join ', ')$from"

    stop_leftovers $prepared.known

    try
    {
        while ($true)
        {
            foreach ($service in $services)
            {
                check_service $service
            }

            foreach ($desk in @($services | Where-Object { $_.health }))
            {
                check_health $desk
            }

            foreach ($source in @($services | Where-Object { $_.stall }))
            {
                check_stall $source
            }

            if ((Get-Date) -ge $next_cleanup)
            {
                remove_old_logs
                $next_cleanup = (Get-Date).AddDays(1)
            }

            Start-Sleep -Seconds $check_seconds
        }
    }
    finally
    {
        foreach ($service in $services)
        {
            stop_service $service
        }

        write_log "Supervisor stopped"
    }
}


function start_supervisor($bound)
{
    # The supervisor file is open from the first check to the end, so that Stop_Pipeline.ps1 can
    # stop a supervisor that is still checking or building.
    try
    {
        open_supervisor_id
        run_supervisor $bound
    }
    finally
    {
        close_supervisor_id
    }
}




Clear-Host

New-Item -ItemType directory -Path $log_dir -Force | Out-Null

$log_dir = (Resolve-Path $log_dir).Path

start_supervisor $PSBoundParameters
