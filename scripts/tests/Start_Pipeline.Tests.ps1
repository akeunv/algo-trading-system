# Pester tests for the rules of the supervisor in Start_Pipeline.ps1.
#
# The script starts its loop as soon as it runs, so the tests read only its function definitions
# and set the script variables those functions use. Starting and stopping processes, notifications
# and the health request are replaced with mocks.

BeforeAll {
    $source = Join-Path $PSScriptRoot "..\Start_Pipeline.ps1"
    $tree = [System.Management.Automation.Language.Parser]::ParseFile($source, [ref] $null, [ref] $null)

    foreach ($function in $tree.FindAll({ $args[0] -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $false))
    {
        . ([scriptblock]::Create($function.Extent.Text))
    }

    $list = $tree.Find({ $args[0] -is [System.Management.Automation.Language.AssignmentStatementAst] -and $args[0].Left.Extent.Text -eq '$replaced_by_pipeline' }, $false)
    $script:replaced_by_pipeline = $list.Right.Expression.SafeGetValue()
    $list = $tree.Find({ $args[0] -is [System.Management.Automation.Language.AssignmentStatementAst] -and $args[0].Left.Extent.Text -eq '$per_desk_variables' }, $false)
    $script:per_desk_variables = $list.Right.Expression.SafeGetValue()
    $script:parameters = $tree.ParamBlock.Parameters

    # The variables that the tests change, saved before each test and put back after it, so that
    # a variable set in the shell that runs the tests is neither lost nor seen by a test.
    $script:touched_variables = $per_desk_variables + @("TRADING_DESK_HOST", "TRADING_DESK_PORT", "SIGNAL_DESK_URL", "SIGNAL_HEARTBEAT", "Relay__HeartbeatPath")


    function save_variables
    {
        $saved = @{}

        foreach ($name in $touched_variables)
        {
            $saved[$name] = [System.Environment]::GetEnvironmentVariable($name)
            [System.Environment]::SetEnvironmentVariable($name, $null)
        }

        $saved
    }


    function restore_variables($saved)
    {
        foreach ($name in $saved.Keys)
        {
            [System.Environment]::SetEnvironmentVariable($name, $saved[$name])
        }
    }


    function exited_service($uptime, $delay)
    {
        @{
            name       = "trading-desk"
            process    = [pscustomobject]@{ HasExited = $true; ExitCode = 1 }
            started    = (Get-Date).AddSeconds(-$uptime)
            delay      = $delay
            next_start = Get-Date
        }
    }


    function new_desk($name)
    {
        @{
            name       = $name
            label      = "Trading desk"
            process    = [pscustomobject]@{ HasExited = $false }
            started    = (Get-Date).AddMinutes(-5)
            health_url = "http://127.0.0.1:5000/health"
            health     = @{
                next_check = Get-Date
                misses     = 0
                problem    = $null
            }
        }
    }


    function check_health_now($service = $desk)
    {
        $service.health.next_check = (Get-Date).AddSeconds(-1)

        check_health $service
    }


    function new_log($name, $days_old)
    {
        $file = New-Item (Join-Path $log_dir $name) -ItemType file -Value "line" -Force

        $file.LastWriteTime = (Get-Date).AddDays(-$days_old)
    }


    function write_definition($text)
    {
        $path = Join-Path (Get-PSDrive TestDrive).Root "pipeline.psd1"

        Set-Content -Path $path -Value $text

        $path
    }


    function one_desk($desk = "", $source = "")
    {
        "@{ Desks = @( @{ Name = 'gold'; Url = 'http://127.0.0.1:5000'; $desk Sources = @( @{ Kind = 'signal-service'; Name = 'main'; $source } ) } ) }"
    }


    function problems_of($text)
    {
        test_pipeline (read_pipeline (write_definition $text))
    }


    function new_source($name)
    {
        @{
            name      = $name
            label     = "Signal service"
            process   = [pscustomobject]@{ HasExited = $false }
            started   = $now.AddMinutes(-10)
            heartbeat = Join-Path (Get-PSDrive TestDrive).Root "$name.heartbeat"
            stall     = @{
                next_check = $now
                last_check = $null
                problem    = $null
            }
        }
    }


    function beat_at($seconds_ago, $service = $signal)
    {
        if (!(Test-Path $service.heartbeat))
        {
            New-Item $service.heartbeat -ItemType file | Out-Null
        }

        (Get-Item $service.heartbeat).LastWriteTimeUtc = $now.ToUniversalTime().AddSeconds(-$seconds_ago)
    }


    function check_stall_after($seconds, $service = $signal)
    {
        $script:now = $now.AddSeconds($seconds)

        check_stall $service
    }


    function new_default_files
    {
        foreach ($folder in "trading-desk", "signal-service")
        {
            foreach ($name in "config.toml", "strategies.toml")
            {
                New-Item "$pipeline_dir\$folder\$name" -ItemType file -Force | Out-Null
            }
        }
    }
}




Describe "parameters" {
    It "types <name> as a whole number" -ForEach @(
        @{ name = "check_seconds" },
        @{ name = "max_delay_seconds" },
        @{ name = "healthy_seconds" },
        @{ name = "health_seconds" },
        @{ name = "health_timeout_seconds" },
        @{ name = "health_misses" },
        @{ name = "stall_seconds" },
        @{ name = "alert_restarts" },
        @{ name = "alert_minutes" },
        @{ name = "keep_days" },
        @{ name = "supervisor_log_mb" }
    ) {
        $parameter = $parameters | Where-Object { $_.Name.VariablePath.UserPath -eq $name }

        $parameter.StaticType | Should -Be ([int])
    }

    It "waits 5 seconds for a health answer by default, and at least 1 second" {
        $parameter = $parameters | Where-Object { $_.Name.VariablePath.UserPath -eq "health_timeout_seconds" }
        $range = $parameter.Attributes | Where-Object { $_.TypeName.Name -eq "ValidateRange" }

        $parameter.DefaultValue.Value                                | Should -Be 5
        $range.PositionalArguments[0].SafeGetValue()                 | Should -Be 1
        $range.PositionalArguments[1].SafeGetValue()                 | Should -Be 3600
    }

    It "takes a source as stuck after 180 seconds by default, and after 60 seconds at the least" {
        $parameter = $parameters | Where-Object { $_.Name.VariablePath.UserPath -eq "stall_seconds" }
        $range = $parameter.Attributes | Where-Object { $_.TypeName.Name -eq "ValidateRange" }

        $parameter.DefaultValue.Value                                | Should -Be 180
        $range.PositionalArguments[0].SafeGetValue()                 | Should -Be 60
        $range.PositionalArguments[1].SafeGetValue()                 | Should -Be 86400
    }
}




Describe "describe_duration" {
    It "shows <seconds> seconds as '<text>'" -ForEach @(
        @{ seconds = 0.4; text = "1 seconds" },
        @{ seconds = 45; text = "45 seconds" },
        @{ seconds = 60; text = "1 minutes" },
        @{ seconds = 600; text = "10 minutes" }
    ) {
        describe_duration ([timespan]::FromSeconds($seconds)) | Should -Be $text
    }
}




Describe "check_service" {
    BeforeEach {
        $script:check_seconds = 5
        $script:max_delay_seconds = 60
        $script:healthy_seconds = 300

        Mock write_log {}
        Mock start_service {}
        Mock count_restart {}
    }

    It "doubles the delay after a quick failure and waits before starting again" {
        $service = exited_service -uptime 10 -delay 5

        check_service $service

        $service.delay      | Should -Be 10
        $service.process    | Should -BeNullOrEmpty
        Should -Invoke count_restart -Times 1 -Exactly
        Should -Invoke start_service -Times 0 -Exactly
    }

    It "stops growing the delay at max_delay_seconds" {
        $service = exited_service -uptime 10 -delay 40

        check_service $service

        $service.delay | Should -Be 60
    }

    It "starts over from check_seconds after the process stayed up" {
        $service = exited_service -uptime 400 -delay 40

        check_service $service

        $service.delay | Should -Be 5
    }

    It "leaves a running process alone" {
        $service = exited_service -uptime 10 -delay 5
        $service.process = [pscustomobject]@{ HasExited = $false }

        check_service $service

        $service.delay | Should -Be 5
        Should -Invoke count_restart -Times 0 -Exactly
        Should -Invoke start_service -Times 0 -Exactly
    }

    It "starts the process once the delay has passed" {
        $service = exited_service -uptime 10 -delay 5
        $service.process = $null
        $service.next_start = (Get-Date).AddSeconds(-1)

        check_service $service

        Should -Invoke start_service -Times 1 -Exactly
    }
}




Describe "count_restart" {
    BeforeEach {
        $script:alert_minutes = 10
        $script:alert_restarts = 3

        Mock send_alert {}
    }

    It "alerts once when alert_restarts restarts pile up" {
        $service = @{ restarts = @(); alerted = $false }

        1..4 | ForEach-Object { count_restart $service }

        $service.alerted | Should -BeTrue
        Should -Invoke send_alert -Times 1 -Exactly -ParameterFilter { $problem -eq "keeps failing" }
    }

    It "does not count restarts older than alert_minutes" {
        $service = @{ restarts = @((Get-Date).AddMinutes(-20), (Get-Date).AddMinutes(-15)); alerted = $false }

        count_restart $service

        $service.restarts.Count | Should -Be 1
        Should -Invoke send_alert -Times 0 -Exactly
    }

    It "can alert again once the restarts have settled" {
        $service = @{ restarts = @(); alerted = $true }

        count_restart $service

        $service.alerted | Should -BeFalse
    }
}




Describe "read_health" {
    It "waits health_timeout_seconds for the answer" {
        $script:health_timeout_seconds = 7
        Mock Invoke-WebRequest { "ok" }

        (read_health "http://127.0.0.1:5000/health").ok | Should -BeTrue

        Should -Invoke Invoke-WebRequest -Times 1 -Exactly -ParameterFilter { $TimeoutSec -eq 7 -and $Uri -eq "http://127.0.0.1:5000/health" }
        $script:health_timeout_seconds = 5
    }

    It "counts no answer as a miss" {
        Mock Invoke-WebRequest { throw [System.Net.WebException]::new("timed out") }

        (read_health "http://127.0.0.1:5000/health").answered | Should -BeFalse
    }
}




Describe "check_health" {
    BeforeEach {
        $script:health_seconds = 30
        $script:health_misses = 3
        $script:reason = "algo trading disabled"
        $script:desk = new_desk "trading-desk"

        Mock write_log {}
        Mock show_notification {}
        Mock send_alert {}
        Mock stop_service {}
    }

    It "waits while the desk is still starting" {
        Mock read_health { @{ answered = $true; ok = $true } }
        $desk.started = (Get-Date).AddSeconds(-10)

        check_health_now

        Should -Invoke read_health -Times 0 -Exactly
    }

    It "alerts once while the desk cannot trade for the same reason" {
        Mock read_health { @{ answered = $true; ok = $false; reason = $script:reason } }

        check_health_now
        check_health_now

        Should -Invoke send_alert -Times 1 -Exactly -ParameterFilter { $problem -eq "cannot trade" }
    }

    It "alerts again when the reason changes" {
        Mock read_health { @{ answered = $true; ok = $false; reason = $script:reason } }

        check_health_now
        $script:reason = "terminal disconnected"
        check_health_now

        Should -Invoke send_alert -Times 2 -Exactly
    }

    It "reports the recovery once the desk can trade again" {
        Mock read_health { @{ answered = $true; ok = $true } }
        $desk.health.problem = "cannot trade: algo trading disabled"

        check_health_now

        $desk.health.problem | Should -BeNullOrEmpty
        Should -Invoke show_notification -Times 1 -Exactly -ParameterFilter { $title -eq "Trading desk is healthy again" }
    }

    It "alerts and stops the desk after health_misses missed checks" {
        Mock read_health { @{ answered = $false; ok = $false } }

        check_health_now
        check_health_now

        Should -Invoke stop_service -Times 0 -Exactly

        check_health_now

        Should -Invoke send_alert -Times 1 -Exactly -ParameterFilter { $problem -eq "is not answering" }
        Should -Invoke stop_service -Times 1 -Exactly
    }

    It "asks each desk at its own address" {
        Mock read_health { @{ answered = $true; ok = $true } }
        $desk.health_url = "http://127.0.0.1:5001/health"

        check_health_now

        Should -Invoke read_health -Times 1 -Exactly -ParameterFilter { $url -eq "http://127.0.0.1:5001/health" }
    }

    It "keeps the state of each desk apart when both are asked in turn" {
        $other = new_desk "trading-desk-silver"
        $other.health_url = "http://127.0.0.1:5001/health"
        Mock read_health { if ($url -like "*:5001/*") { @{ answered = $true; ok = $true } } else { @{ answered = $false; ok = $false } } }

        1..3 | ForEach-Object {
            check_health_now $desk
            check_health_now $other
        }

        Should -Invoke stop_service -Times 1 -Exactly
        Should -Invoke stop_service -Times 1 -Exactly -ParameterFilter { $service.name -eq "trading-desk" }
        $desk.health.problem  | Should -Be "not answering"
        $other.health.problem | Should -BeNullOrEmpty
        $other.health.misses  | Should -Be 0
    }

    It "restarts only the desk that stops answering and keeps the state of the other" {
        $other = new_desk "trading-desk-silver"
        $other.health.problem = "cannot trade: algo trading disabled"
        $other.health.misses = 1
        Mock read_health { @{ answered = $false; ok = $false } }

        1..3 | ForEach-Object { check_health_now $desk }

        Should -Invoke stop_service -Times 1 -Exactly -ParameterFilter { $service.name -eq "trading-desk" }
        $other.health.problem | Should -Be "cannot trade: algo trading disabled"
        $other.health.misses  | Should -Be 1
    }
}




Describe "check_stall" {
    BeforeEach {
        $script:health_seconds = 30
        $script:check_seconds = 5
        $script:health_timeout_seconds = 5
        $script:services = @()
        $script:stall_seconds = 180
        $script:now = [datetime]::new(2026, 1, 5, 9, 30, 0, [System.DateTimeKind]::Local)
        $script:signal = new_source "signal-service-gold-main"
        Remove-Item $signal.heartbeat -ErrorAction silentlycontinue

        Mock Get-Date { $script:now }
        Mock write_log {}
        Mock show_notification {}
        Mock send_alert {}
        Mock stop_service {}
    }

    It "restarts a source whose heartbeat is <age> s old: <stuck>" -ForEach @(
        @{ age = 179; stuck = $false },
        @{ age = 180; stuck = $false },
        @{ age = 181; stuck = $true }
    ) {
        beat_at $age

        check_stall $signal

        Should -Invoke stop_service -Times ([int]$stuck) -Exactly
        Should -Invoke send_alert -Times ([int]$stuck) -Exactly -ParameterFilter { $problem -eq "is stuck" }
    }

    It "counts from the start of a source that has not written its file yet" {
        $signal.started = $now.AddSeconds(-170)

        check_stall $signal

        Should -Invoke stop_service -Times 0 -Exactly

        check_stall_after 30

        Should -Invoke stop_service -Times 1 -Exactly
    }

    It "counts a file with a time ahead of the clock as just written" {
        beat_at -300

        check_stall $signal

        Should -Invoke stop_service -Times 0 -Exactly
    }

    It "does not skip a check after exactly the hold-up limit, 65 s by default" {
        beat_at 1000
        $signal.stall.last_check = $now.AddSeconds(-65)

        check_stall $signal

        Should -Invoke stop_service -Times 1 -Exactly
    }

    It "does not count a file that an earlier process left" {
        $signal.started = $now.AddSeconds(-100)
        beat_at 1000

        check_stall $signal

        Should -Invoke stop_service -Times 0 -Exactly
    }

    It "alerts once while the source stays stuck across its restarts" {
        beat_at 200

        check_stall $signal
        $signal.started = $now
        1..7 | ForEach-Object { check_stall_after 30 }

        Should -Invoke stop_service -Times 2 -Exactly
        Should -Invoke send_alert -Times 1 -Exactly
    }

    It "reports the recovery once, and alerts again when the source gets stuck again" {
        $signal.stall.problem = "stalled"
        $signal.started = $now.AddSeconds(-60)
        beat_at 5

        check_stall $signal
        check_stall_after 30

        $signal.stall.problem | Should -BeNullOrEmpty
        Should -Invoke show_notification -Times 1 -Exactly -ParameterFilter { $title -eq "Signal service is running again" }

        1..6 | ForEach-Object { check_stall_after 30 }

        Should -Invoke send_alert -Times 1 -Exactly -ParameterFilter { $problem -eq "is stuck" }
    }

    It "does not report a recovery before the new process has written its file" {
        $signal.stall.problem = "stalled"
        $signal.started = $now.AddSeconds(-10)
        beat_at 300

        check_stall $signal

        $signal.stall.problem | Should -Be "stalled"
        Should -Invoke show_notification -Times 0 -Exactly
    }

    It "leaves a source alone while it waits for its restart" {
        beat_at 1000
        $signal.process = $null

        check_stall $signal
        $signal.process = [pscustomobject]@{ HasExited = $true }
        check_stall_after 30

        Should -Invoke stop_service -Times 0 -Exactly
    }

    It "checks every health_seconds only" {
        beat_at 1000
        $signal.stall.next_check = $now.AddSeconds(10)

        check_stall $signal

        Should -Invoke stop_service -Times 0 -Exactly
    }

    It "skips one check after the supervisor was held up, as when the machine slept" {
        beat_at 1000
        $signal.stall.last_check = $now.AddSeconds(-66)

        check_stall $signal

        Should -Invoke stop_service -Times 0 -Exactly

        check_stall_after 30

        Should -Invoke stop_service -Times 1 -Exactly
    }

    It "allows for check_seconds twice when it is long: <gap> s with check_seconds <check>" -ForEach @(
        @{ check = 20; gap = 80; skipped = $false },
        @{ check = 20; gap = 81; skipped = $true },
        @{ check = 61; gap = 152; skipped = $false },
        @{ check = 61; gap = 153; skipped = $true }
    ) {
        beat_at 1000
        $script:check_seconds = $check
        $signal.stall.last_check = $now.AddSeconds(-$gap)

        check_stall $signal

        Should -Invoke stop_service -Times ([int](!$skipped)) -Exactly
    }

    It "allows health_timeout_seconds for each desk before it skips: <gap> s with <count> desks" -ForEach @(
        @{ gap = 70; count = 0; skipped = $true },
        @{ gap = 70; count = 2; skipped = $false },
        @{ gap = 75; count = 2; skipped = $false },
        @{ gap = 76; count = 2; skipped = $true }
    ) {
        beat_at 1000
        $script:services = @(@(1..$count | Where-Object { $count } | ForEach-Object { new_desk "trading-desk-$_" }) + $signal)
        $signal.stall.last_check = $now.AddSeconds(-$gap)

        check_stall $signal

        Should -Invoke stop_service -Times ([int](!$skipped)) -Exactly
        Should -Invoke write_log -Times ([int]$skipped) -Exactly -ParameterFilter { $message -eq "Skipped the heartbeat check of signal-service-gold-main after the supervisor was held up for $gap s" }
    }

    It "keeps the state of each source apart" {
        $other = new_source "notification-service-gold-alerts"
        beat_at 1000
        beat_at 5 $other

        check_stall $signal
        check_stall $other

        Should -Invoke stop_service -Times 1 -Exactly -ParameterFilter { $service.name -eq "signal-service-gold-main" }
        $other.stall.problem | Should -BeNullOrEmpty
    }
}




Describe "remove_old_logs" {
    BeforeEach {
        $script:log_dir = (New-Item "TestDrive:\logs" -ItemType directory -Force).FullName
        $script:keep_days = 14
        $script:supervisor_log_mb = 5
        $script:services = @()

        Get-ChildItem $log_dir | Remove-Item

        Mock write_log {}
    }

    It "removes logs older than keep_days and keeps the others" {
        new_log "trading-desk-old.out.log"  -days_old 20
        new_log "trading-desk-new.out.log"  -days_old 1
        new_log "supervisor.log"            -days_old 20

        remove_old_logs

        (Get-ChildItem $log_dir).Name | Sort-Object | Should -Be @("supervisor.log", "trading-desk-new.out.log")
    }

    It "keeps the logs of a process that is still running" {
        $script:services = @(@{ output = Join-Path $log_dir "trading-desk-running" })
        new_log "trading-desk-running.out.log" -days_old 20

        remove_old_logs

        (Get-ChildItem $log_dir).Name | Should -Be "trading-desk-running.out.log"
    }

    It "rotates supervisor.log once it is larger than supervisor_log_mb" {
        $script:supervisor_log_mb = 0
        new_log "supervisor.log" -days_old 0

        remove_old_logs -rotate

        (Get-ChildItem $log_dir).Name | Should -Match "^supervisor-\d{8}-\d{6}\.log$"
    }

    It "does not rotate supervisor.log without -rotate" {
        $script:supervisor_log_mb = 0
        new_log "supervisor.log" -days_old 0

        remove_old_logs

        (Get-ChildItem $log_dir).Name | Should -Be "supervisor.log"
    }
}




Describe "known_services and build_services" {
    BeforeEach {
        $script:python = (New-Item "TestDrive:\desk\python.exe" -ItemType file -Force).FullName
        $script:desk_arguments = "-m trading_desk"
        $script:signal_python = (New-Item "TestDrive:\signal\python.exe" -ItemType file -Force).FullName
        $script:signal_arguments = "-m signal_service"
        $script:notification = Join-Path (Get-PSDrive TestDrive).Root "notification\NotificationService.exe"
        $script:notification_arguments = ""
        $script:health_url = "http://127.0.0.1:5000/health"
        $script:check_seconds = 5
        $script:pipeline_dir = (Get-PSDrive TestDrive).Root
    }

    It "knows every process, chosen or not, by its full path" {
        $known = known_services

        $known.name | Should -Be @("trading-desk", "signal-service", "notification-service")
        $known.file | Should -Not -Match "\\.\.\\"
    }

    It "runs the desk and the signal service by default" {
        $script:sources = @("signal-service")

        (build_services (known_services) $null).name | Should -Be @("trading-desk", "signal-service")
    }

    It "keeps the arguments and labels of the parameters without a definition" {
        $script:sources = @("signal-service")

        $chosen = build_services (known_services) $null

        $chosen.arguments | Should -Be @("-m trading_desk", "-m signal_service")
        $chosen.label     | Should -Be @("Trading desk", "Signal service")
    }

    It "runs the notification service only when it is chosen" {
        New-Item $notification -ItemType file -Force | Out-Null
        $script:sources = @("signal-service", "notification-service")

        (build_services (known_services) $null).name | Should -Be @("trading-desk", "signal-service", "notification-service")
    }

    It "does not need the notification service to be built when it is not chosen" {
        $script:sources = @("signal-service")

        { build_services (known_services) $null } | Should -Not -Throw
    }

    It "checks the health of the desk only, at health_url" {
        $script:sources = @("signal-service")

        $chosen = build_services (known_services) $null

        $chosen[0].health_url | Should -Be "http://127.0.0.1:5000/health"
        $chosen[1].health     | Should -BeNullOrEmpty
    }

    It "names every process of a definition after its desk and source" {
        New-Item $notification -ItemType file -Force | Out-Null
        $gold = @{
            Name    = "gold"
            Url     = "http://127.0.0.1:5000/"
            Sources = @(
                @{ Kind = "signal-service"; Name = "main" },
                @{ Kind = "notification-service"; Name = "alerts"; Arguments = "--Relay:Timeout=10" }
            )
        }
        $silver = @{
            Name    = "silver"
            Url     = "http://127.0.0.1:5001"
            Config  = "silver.toml"
            Sources = @(@{ Kind = "signal-service"; Name = "main"; Strategies = "D:\s.toml" })
        }

        $chosen = build_services (known_services) @{ Desks = @($gold, $silver) }
        $by_name = @{}
        $chosen | ForEach-Object { $by_name[$_.name] = $_ }
        $desk_dir = Join-Path $pipeline_dir "trading-desk"
        $signal_dir = Join-Path $pipeline_dir "signal-service"

        $chosen.name | Should -Be @("trading-desk-gold", "signal-service-gold-main", "notification-service-gold-alerts", "trading-desk-silver", "signal-service-silver-main")
        $by_name["trading-desk-gold"].arguments                | Should -Be "-m trading_desk --config `"$desk_dir\config.toml`" --strategies `"$desk_dir\strategies.toml`""
        $by_name["trading-desk-gold"].health_url               | Should -Be "http://127.0.0.1:5000/health"
        $by_name["notification-service-gold-alerts"].arguments | Should -Be "--Relay:BackendUrl=http://127.0.0.1:5000 --Relay:Timeout=10"
        $by_name["trading-desk-silver"].arguments              | Should -Be "-m trading_desk --config `"$desk_dir\silver.toml`" --strategies `"$desk_dir\strategies.toml`""
        $by_name["trading-desk-silver"].health_url             | Should -Be "http://127.0.0.1:5001/health"
        $by_name["signal-service-silver-main"].arguments       | Should -Be "-m signal_service --config `"$signal_dir\config.toml`" --strategies `"D:\s.toml`""
        $by_name["signal-service-silver-main"].label           | Should -Be "Signal service silver-main"
        $by_name["signal-service-silver-main"].health          | Should -BeNullOrEmpty
    }

    It "passes the default files when the definition leaves them out" {
        $desk = @{ Name = "gold"; Url = "http://127.0.0.1:5000"; Sources = @(@{ Kind = "signal-service"; Name = "main"; Config = "config.toml" }, @{ Kind = "signal-service"; Name = "more" }) }

        $chosen = build_services (known_services) @{ Desks = @($desk) }

        $chosen[0].arguments | Should -Be "-m trading_desk --config `"$(Join-Path $pipeline_dir "trading-desk\config.toml")`" --strategies `"$(Join-Path $pipeline_dir "trading-desk\strategies.toml")`""
        $chosen[1].arguments | Should -Be $chosen[2].arguments
        test_services $chosen | Should -BeLike "signal-service-gold-more would run with the same files as signal-service-gold-main*"
    }

    It "refuses two desks with one settings file, even with different strategy files" {
        $gold = @{ Name = "gold"; Url = "http://127.0.0.1:5000"; Sources = @(@{ Kind = "signal-service"; Name = "main" }) }
        $silver = @{ Name = "silver"; Url = "http://127.0.0.1:5001"; Strategies = "s.toml"; Sources = @(@{ Kind = "signal-service"; Name = "main"; Config = "silver.toml" }) }

        $chosen = build_services (known_services) @{ Desks = @($gold, $silver) }

        test_services $chosen | Should -BeLike "trading-desk-silver would use the same settings file as trading-desk-gold*"
    }

    It "accepts desks with their own settings files" {
        $gold = @{ Name = "gold"; Url = "http://127.0.0.1:5000"; Sources = @(@{ Kind = "signal-service"; Name = "main" }) }
        $silver = @{ Name = "silver"; Url = "http://127.0.0.1:5001"; Config = "silver.toml"; Sources = @(@{ Kind = "signal-service"; Name = "main"; Config = "silver.toml" }) }

        test_services (build_services (known_services) @{ Desks = @($gold, $silver) }) | Should -BeNullOrEmpty
    }

    It "gives each desk the host and port of its Url and each signal service the address of its desk" {
        New-Item $notification -ItemType file -Force | Out-Null
        $gold = @{ Name = "gold"; Url = "http://127.0.0.1:5000/"; Sources = @(@{ Kind = "signal-service"; Name = "main" }, @{ Kind = "notification-service"; Name = "alerts" }) }
        $silver = @{ Name = "silver"; Url = "http://localhost:5001"; Sources = @(@{ Kind = "signal-service"; Name = "main"; Config = "silver.toml" }) }

        $chosen = build_services (known_services) @{ Desks = @($gold, $silver) }

        $chosen[0].environment.TRADING_DESK_HOST | Should -Be "127.0.0.1"
        $chosen[0].environment.TRADING_DESK_PORT | Should -Be "5000"
        $chosen[1].environment.SIGNAL_DESK_URL   | Should -Be "http://127.0.0.1:5000/order"
        $chosen[2].environment.Count             | Should -Be 0
        $chosen[3].environment.TRADING_DESK_HOST | Should -Be "localhost"
        $chosen[3].environment.TRADING_DESK_PORT | Should -Be "5001"
        $chosen[4].environment.SIGNAL_DESK_URL   | Should -Be "http://localhost:5001/order"
    }

    It "takes the host of <url> as <expected>" -ForEach @(
        @{ url = "HTTP://LocalHost:5000"; expected = "localhost" },
        @{ url = "http://192.168.0.10:5002/"; expected = "192.168.0.10" }
    ) {
        $desk = @{ Name = "gold"; Url = $url; Sources = @(@{ Kind = "signal-service"; Name = "main" }) }

        $chosen = build_services (known_services) @{ Desks = @($desk) }

        $chosen[0].environment.TRADING_DESK_HOST | Should -Be $expected
    }

    It "watches the heartbeat of the signal sources and not of the desks" {
        New-Item $notification -ItemType file -Force | Out-Null
        $script:sources = @("signal-service", "notification-service")
        $gold = @{ Name = "gold"; Url = "http://127.0.0.1:5000"; Sources = @(@{ Kind = "signal-service"; Name = "main" }, @{ Kind = "notification-service"; Name = "alerts" }) }

        foreach ($chosen in @((build_services (known_services) $null), (build_services (known_services) @{ Desks = @($gold) })))
        {
            $chosen.heartbeat_variable | Should -Be @("SIGNAL_HEARTBEAT", "Relay__HeartbeatPath")
            $chosen[0].stall           | Should -BeNullOrEmpty
            $chosen[1].stall.problem   | Should -BeNullOrEmpty
            $chosen[2].stall           | Should -Not -BeNullOrEmpty
        }
    }

    It "sets no environment variable without a definition file" {
        $script:sources = @("signal-service")

        (build_services (known_services) $null) | ForEach-Object { $_.environment.Count | Should -Be 0 }
    }

    It "takes relative paths from the folder of each service, config before strategies" {
        $desk = @{ Name = "gold"; Url = "http://127.0.0.1:5000"; Strategies = "s.toml"; Config = "c.toml"; Sources = @(@{ Kind = "signal-service"; Name = "main"; Config = "c.toml" }) }

        $chosen = build_services (known_services) @{ Desks = @($desk) }

        $chosen[0].arguments | Should -Be "-m trading_desk --config `"$(Join-Path $pipeline_dir "trading-desk\c.toml")`" --strategies `"$(Join-Path $pipeline_dir "trading-desk\s.toml")`""
        $chosen[1].arguments | Should -Be "-m signal_service --config `"$(Join-Path $pipeline_dir "signal-service\c.toml")`" --strategies `"$(Join-Path $pipeline_dir "signal-service\strategies.toml")`""
    }
}




Describe "test_arguments" {
    It "turns down -<name> with a definition file" -ForEach @(
        @{ name = "sources" },
        @{ name = "desk_arguments" },
        @{ name = "signal_arguments" },
        @{ name = "notification_arguments" },
        @{ name = "health_url" }
    ) {
        test_arguments @{ pipeline = "p.psd1"; $name = "x" } | Should -Be "-$name"
    }

    It "names the parameters that the definition file replaces" {
        test_arguments @{ pipeline = "p.psd1"; sources = @("signal-service"); health_url = "x"; log_dir = "logs" } |
            Sort-Object | Should -Be @("-health_url", "-sources")
    }

    It "allows the parameters that the definition file does not set" {
        test_arguments @{ pipeline = "p.psd1"; python = "python.exe"; log_dir = "logs" } | Should -BeNullOrEmpty
    }
}




Describe "read_pipeline and test_pipeline" {
    BeforeEach {
        $script:pipeline_dir = (New-Item "TestDrive:\pipeline" -ItemType directory -Force).FullName
        New-Item "$pipeline_dir\trading-desk\silver.toml" -ItemType file -Force | Out-Null
        New-Item "$pipeline_dir\signal-service\silver.toml" -ItemType file -Force | Out-Null
        new_default_files
    }

    It "reports a default file that is missing when Config is left out" {
        Remove-Item "$pipeline_dir\signal-service\config.toml"

        problems_of (one_desk) | Should -BeLike "Source main of Desk gold Config not found*signal-service\config.toml"
    }

    It "accepts a definition with one desk and one source" {
        problems_of (one_desk) | Should -BeNullOrEmpty
    }

    It "accepts config files that exist, from the folder of each service" {
        problems_of (one_desk "Config = 'silver.toml';" "Config = 'silver.toml';") | Should -BeNullOrEmpty
    }

    It "accepts the example file once its config files exist" {
        foreach ($folder in "trading-desk", "signal-service")
        {
            New-Item "$pipeline_dir\$folder\config.silver.toml" -ItemType file -Force | Out-Null
            New-Item "$pipeline_dir\$folder\strategies.silver.toml" -ItemType file -Force | Out-Null
        }

        test_pipeline (read_pipeline (Join-Path $PSScriptRoot "..\pipeline.example.psd1")) | Should -BeNullOrEmpty
    }

    It "reports a missing file" {
        { read_pipeline "TestDrive:\missing.psd1" } | Should -Throw "Pipeline definition not found*"
    }

    It "reports a file that is not a data file" {
        { read_pipeline (write_definition "@{ Desks = ") } | Should -Throw "*cannot be read*"
    }

    It "does not repeat the content of a file that cannot be read" {
        $path = write_definition "@{ Desks = @( @{ Name = 'gold'; Secret = 'SECRET123' + `$env:X } ) }"
        $message = ""

        try { read_pipeline $path } catch { $message = $_.Exception.Message }

        $message | Should -BeLike "*cannot be read*"
        $message | Should -Not -BeLike "*SECRET123*"
    }

    It "reads a file whose path holds brackets" {
        $path = Join-Path (Get-PSDrive TestDrive).Root "pipeline[1].psd1"
        Set-Content -LiteralPath $path -Value (one_desk)

        test_pipeline (read_pipeline $path) | Should -BeNullOrEmpty
    }

    It "takes a desk config from the desk folder and a source config from the signal service folder" {
        New-Item "$pipeline_dir\signal-service\only-signal.toml" -ItemType file -Force | Out-Null

        problems_of (one_desk "" "Config = 'only-signal.toml';") | Should -BeNullOrEmpty
        problems_of (one_desk "Config = 'only-signal.toml';") | Should -BeLike "Desk gold Config not found*"
    }

    It "finds a config file under a folder with brackets" {
        New-Item -Path "$pipeline_dir\signal-service\[old]" -ItemType directory -Force | Out-Null
        New-Item -Path (Join-Path "$pipeline_dir\signal-service" "[old]\c.toml") -ItemType file -Force | Out-Null

        problems_of (one_desk "" "Config = '[old]\c.toml';") | Should -BeNullOrEmpty
    }

    It "reports a folder given as the definition file" {
        { read_pipeline $pipeline_dir } | Should -Throw "Pipeline definition not found*"
    }

    It "allows the same source name under two desks" {
        $silver = "@{ Name = 'silver'; Url = 'http://127.0.0.1:5001'; Sources = @( @{ Kind = 'signal-service'; Name = 'main' } ) }"

        problems_of "@{ Desks = @( @{ Name = 'gold'; Url = 'http://127.0.0.1:5000'; Sources = @( @{ Kind = 'signal-service'; Name = 'main' } ) }, $silver ) }" | Should -BeNullOrEmpty
    }

    It "reports <case>" -ForEach @(
        @{ case = "no Desks"; text = "@{ }"; problem = "*needs Desks*" },
        @{ case = "empty Desks"; text = "@{ Desks = @() }"; problem = "*needs Desks*" },
        @{ case = "an unknown top key"; text = "@{ Desk = 1; Desks = @( @{ Name = 'gold'; Url = 'http://127.0.0.1:5000'; Sources = @( @{ Kind = 'signal-service'; Name = 'main' } ) } ) }"; problem = "The definition has an unknown key Desk" },
        @{ case = "no Sources"; text = "@{ Desks = @( @{ Name = 'gold'; Url = 'http://127.0.0.1:5000' } ) }"; problem = "Desk gold needs Sources*" },
        @{ case = "an uppercase name"; text = "@{ Desks = @( @{ Name = 'Gold'; Url = 'http://127.0.0.1:5000'; Sources = @( @{ Kind = 'signal-service'; Name = 'main' } ) } ) }"; problem = "Desk 1 needs a Name*" },
        @{ case = "a name with a dash"; text = "@{ Desks = @( @{ Name = 'gold'; Url = 'http://127.0.0.1:5000'; Sources = @( @{ Kind = 'signal-service'; Name = 'main-2' } ) } ) }"; problem = "Source main-2 of Desk gold needs a Name*" },
        @{ case = "an unknown desk key"; text = "@{ Desks = @( @{ Name = 'gold'; Url = 'http://127.0.0.1:5000'; Port = 5000; Sources = @( @{ Kind = 'signal-service'; Name = 'main' } ) } ) }"; problem = "Desk gold has an unknown key Port" },
        @{ case = "an unknown source key"; text = "@{ Desks = @( @{ Name = 'gold'; Url = 'http://127.0.0.1:5000'; Sources = @( @{ Kind = 'signal-service'; Name = 'main'; Arguments = '-x' } ) } ) }"; problem = "Source main of Desk gold has an unknown key Arguments" },
        @{ case = "a missing config file"; text = "@{ Desks = @( @{ Name = 'gold'; Url = 'http://127.0.0.1:5000'; Config = 'none.toml'; Sources = @( @{ Kind = 'signal-service'; Name = 'main' } ) } ) }"; problem = "Desk gold Config not found*none.toml" },
        @{ case = "an unknown kind"; text = "@{ Desks = @( @{ Name = 'gold'; Url = 'http://127.0.0.1:5000'; Sources = @( @{ Kind = 'webhook'; Name = 'main' } ) } ) }"; problem = "Source main of Desk gold needs a Kind*" },
        @{ case = "a Url that is not an address"; text = "@{ Desks = @( @{ Name = 'gold'; Url = '5000'; Sources = @( @{ Kind = 'signal-service'; Name = 'main' } ) } ) }"; problem = "Desk gold needs a Url*" },
        @{ case = "a Url with a path"; text = "@{ Desks = @( @{ Name = 'gold'; Url = 'http://127.0.0.1:5000/health'; Sources = @( @{ Kind = 'signal-service'; Name = 'main' } ) } ) }"; problem = "Desk gold needs a Url*" },
        @{ case = "a Url with a user name"; text = "@{ Desks = @( @{ Name = 'gold'; Url = 'http://u:p@127.0.0.1:5000'; Sources = @( @{ Kind = 'signal-service'; Name = 'main' } ) } ) }"; problem = "Desk gold needs a Url*" },
        @{ case = "a Url of another scheme"; text = "@{ Desks = @( @{ Name = 'gold'; Url = 'ftp://127.0.0.1:5000'; Sources = @( @{ Kind = 'signal-service'; Name = 'main' } ) } ) }"; problem = "Desk gold needs a Url*" },
        @{ case = "an https Url"; text = "@{ Desks = @( @{ Name = 'gold'; Url = 'https://127.0.0.1:5000'; Sources = @( @{ Kind = 'signal-service'; Name = 'main' } ) } ) }"; problem = "Desk gold needs a Url*" },
        @{ case = "a Url without a port"; text = "@{ Desks = @( @{ Name = 'gold'; Url = 'http://127.0.0.1'; Sources = @( @{ Kind = 'signal-service'; Name = 'main' } ) } ) }"; problem = "Desk gold needs a Url*" },
        @{ case = "a Url on every address of the machine"; text = "@{ Desks = @( @{ Name = 'gold'; Url = 'http://0.0.0.0:5000'; Sources = @( @{ Kind = 'signal-service'; Name = 'main' } ) } ) }"; problem = "Desk gold needs a Url*" },
        @{ case = "a Url on every IPv6 address"; text = "@{ Desks = @( @{ Name = 'gold'; Url = 'http://[::]:5000'; Sources = @( @{ Kind = 'signal-service'; Name = 'main' } ) } ) }"; problem = "Desk gold needs a Url*" },
        @{ case = "a Url on every address with a final dot"; text = "@{ Desks = @( @{ Name = 'gold'; Url = 'http://0.0.0.0.:5000'; Sources = @( @{ Kind = 'signal-service'; Name = 'main' } ) } ) }"; problem = "Desk gold needs a Url*" },
        @{ case = "a Url on every address in the mapped IPv6 form"; text = "@{ Desks = @( @{ Name = 'gold'; Url = 'http://[::ffff:0.0.0.0]:5000'; Sources = @( @{ Kind = 'signal-service'; Name = 'main' } ) } ) }"; problem = "Desk gold needs a Url*" },
        @{ case = "a Url with a path that ends like a port"; text = "@{ Desks = @( @{ Name = 'gold'; Url = 'http://127.0.0.1:5000/x/:5000'; Sources = @( @{ Kind = 'signal-service'; Name = 'main' } ) } ) }"; problem = "Desk gold needs a Url*" },
        @{ case = "a Url on port 0"; text = "@{ Desks = @( @{ Name = 'gold'; Url = 'http://127.0.0.1:0'; Sources = @( @{ Kind = 'signal-service'; Name = 'main' } ) } ) }"; problem = "Desk gold needs a Url*" },
        @{ case = "a Url on an address of the local network"; text = "@{ Desks = @( @{ Name = 'gold'; Url = 'http://192.168.0.10:5000'; Sources = @( @{ Kind = 'signal-service'; Name = 'main' } ) } ) }"; problem = "Desk gold needs a Url*" },
        @{ case = "a Url on a host name"; text = "@{ Desks = @( @{ Name = 'gold'; Url = 'http://example.com:5000'; Sources = @( @{ Kind = 'signal-service'; Name = 'main' } ) } ) }"; problem = "Desk gold needs a Url*" },
        @{ case = "a Url on localhost with a final dot"; text = "@{ Desks = @( @{ Name = 'gold'; Url = 'http://localhost.:5000'; Sources = @( @{ Kind = 'signal-service'; Name = 'main' } ) } ) }"; problem = "Desk gold needs a Url*" },
        @{ case = "a Url on a network address in the mapped IPv6 form"; text = "@{ Desks = @( @{ Name = 'gold'; Url = 'http://[::ffff:192.168.0.10]:5000'; Sources = @( @{ Kind = 'signal-service'; Name = 'main' } ) } ) }"; problem = "Desk gold needs a Url*" },
        @{ case = "a Url on a name under localhost"; text = "@{ Desks = @( @{ Name = 'gold'; Url = 'http://foo.localhost:5000'; Sources = @( @{ Kind = 'signal-service'; Name = 'main' } ) } ) }"; problem = "Desk gold needs a Url*" },
        @{ case = "a Url on the loopback address with a final dot"; text = "@{ Desks = @( @{ Name = 'gold'; Url = 'http://127.0.0.1.:5000'; Sources = @( @{ Kind = 'signal-service'; Name = 'main' } ) } ) }"; problem = "Desk gold needs a Url*" },
        @{ case = "a Url on the address after 127.0.0.0/8"; text = "@{ Desks = @( @{ Name = 'gold'; Url = 'http://128.0.0.1:5000'; Sources = @( @{ Kind = 'signal-service'; Name = 'main' } ) } ) }"; problem = "Desk gold needs a Url*" },
        @{ case = "a Url on an IPv6 address next to ::1"; text = "@{ Desks = @( @{ Name = 'gold'; Url = 'http://[::2]:5000'; Sources = @( @{ Kind = 'signal-service'; Name = 'main' } ) } ) }"; problem = "Desk gold needs a Url*" },
        @{ case = "a Url on the loopback address in the mapped IPv6 form"; text = "@{ Desks = @( @{ Name = 'gold'; Url = 'http://[::ffff:127.0.0.1]:5000'; Sources = @( @{ Kind = 'signal-service'; Name = 'main' } ) } ) }"; problem = "Desk gold needs a Url*" },
        @{ case = "a Url on the network address of 127.0.0.0/8"; text = "@{ Desks = @( @{ Name = 'gold'; Url = 'http://127.0.0.0:5000'; Sources = @( @{ Kind = 'signal-service'; Name = 'main' } ) } ) }"; problem = "Desk gold needs a Url*" },
        @{ case = "a Url on the broadcast address of 127.0.0.0/8"; text = "@{ Desks = @( @{ Name = 'gold'; Url = 'http://127.255.255.255:5000'; Sources = @( @{ Kind = 'signal-service'; Name = 'main' } ) } ) }"; problem = "Desk gold needs a Url*" },
        @{ case = "a name that ends with a line break"; text = "@{ Desks = @( @{ Name = `"gold``n`"; Url = 'http://127.0.0.1:5000'; Sources = @( @{ Kind = 'signal-service'; Name = 'main' } ) } ) }"; problem = "Desk 1 needs a Name*" },
        @{ case = "an empty desk"; text = "@{ Desks = @( `$null ) }"; problem = "Desk 1 is not a table" },
        @{ case = "an empty source"; text = "@{ Desks = @( @{ Name = 'gold'; Url = 'http://127.0.0.1:5000'; Sources = @( `$null ) } ) }"; problem = "Desk gold has a source that is not a table" },
        @{ case = "a list as Kind"; text = "@{ Desks = @( @{ Name = 'gold'; Url = 'http://127.0.0.1:5000'; Sources = @( @{ Kind = @('signal-service', 'signal-service'); Name = 'main' } ) } ) }"; problem = "Source main of Desk gold needs a Kind*" },
        @{ case = "two sources with one name"; text = "@{ Desks = @( @{ Name = 'gold'; Url = 'http://127.0.0.1:5000'; Sources = @( @{ Kind = 'signal-service'; Name = 'main' }, @{ Kind = 'notification-service'; Name = 'main' } ) } ) }"; problem = "Source main of Desk gold is defined twice" },
        @{ case = "an empty Config"; text = "@{ Desks = @( @{ Name = 'gold'; Url = 'http://127.0.0.1:5000'; Sources = @( @{ Kind = 'signal-service'; Name = 'main'; Config = '' } ) } ) }"; problem = "Source main of Desk gold has an empty Config" },
        @{ case = "a missing source strategy file"; text = "@{ Desks = @( @{ Name = 'gold'; Url = 'http://127.0.0.1:5000'; Sources = @( @{ Kind = 'signal-service'; Name = 'main'; Strategies = 'none.toml' } ) } ) }"; problem = "Source main of Desk gold Strategies not found*" },
        @{ case = "Arguments that are not one string"; text = "@{ Desks = @( @{ Name = 'gold'; Url = 'http://127.0.0.1:5000'; Sources = @( @{ Kind = 'notification-service'; Name = 'alerts'; Arguments = @('-a', '-b') } ) } ) }"; problem = "Source alerts of Desk gold needs Arguments as one string" }
    ) {
        $problems = @(problems_of $text)

        $problems.Count | Should -Be 1
        $problems[0]    | Should -BeLike $problem
    }

    It "accepts a Url of <url>" -ForEach @(
        @{ url = "http://localhost:5000" },
        @{ url = "http://[::1]:5000/" },
        @{ url = "http://127.0.0.2:5000" },
        @{ url = "http://LOCALHOST:5000" },
        @{ url = "http://127.255.255.254:5000" }
    ) {
        problems_of "@{ Desks = @( @{ Name = 'gold'; Url = '$url'; Sources = @( @{ Kind = 'signal-service'; Name = 'main' } ) } ) }" |
            Should -BeNullOrEmpty
    }

    It "refuses two desks on one port, also under another host name" {
        $gold = "@{ Name = 'gold'; Url = 'http://127.0.0.1:5000'; Sources = @( @{ Kind = 'signal-service'; Name = 'main' } ) }"
        $silver = "@{ Name = 'silver'; Url = 'HTTP://localhost:5000/'; Sources = @( @{ Kind = 'signal-service'; Name = 'main' } ) }"

        problems_of "@{ Desks = @( $gold, $silver ) }" | Should -Be "Desk silver has the same port as another desk"
    }

    It "counts the notification services of all desks together" {
        $gold = "@{ Name = 'gold'; Url = 'http://127.0.0.1:5000'; Sources = @( @{ Kind = 'notification-service'; Name = 'alerts' } ) }"
        $silver = "@{ Name = 'silver'; Url = 'http://127.0.0.1:5001'; Sources = @( @{ Kind = 'notification-service'; Name = 'alerts' } ) }"

        problems_of "@{ Desks = @( $gold, $silver ) }" | Should -BeLike "*2 notification services*"
    }

    It "reports two desks with the same name or the same Url" {
        $desk = "@{ Name = 'gold'; Url = 'http://127.0.0.1:5000'; Sources = @( @{ Kind = 'signal-service'; Name = 'main' } ) }"

        $problems = problems_of "@{ Desks = @( $desk, $desk ) }"

        $problems | Should -Contain "Desk gold is defined twice"
        $problems | Should -Contain "Desk gold has the same port as another desk"
    }

    It "reports more than one notification service" {
        $source = "@{ Kind = 'notification-service'; Name = 'alerts' }"

        problems_of "@{ Desks = @( @{ Name = 'gold'; Url = 'http://127.0.0.1:5000'; Sources = @( $source, $($source.Replace('alerts', 'more')) ) } ) }" |
            Should -BeLike "*2 notification services*"
    }

    It "reports every problem at once" {
        (problems_of "@{ Desks = @( @{ Name = 'Gold'; Url = '5000'; Sources = @( @{ Kind = 'webhook'; Name = 'main' } ) } ) }").Count |
            Should -Be 3
    }
}




Describe "test_environment" {
    BeforeEach {
        $script:saved = save_variables
    }

    AfterEach {
        restore_variables $saved
    }

    It "reports <name> when it is set" -ForEach @(
        @{ name = "MT5_SYMBOL" },
        @{ name = "SIGNAL_MT5_SYMBOL" },
        @{ name = "SIGNAL_BYBIT_SYMBOL" }
    ) {
        [System.Environment]::SetEnvironmentVariable($name, "XAUUSD")

        test_environment | Should -BeLike "The environment variable $name is set*"
    }

    It "reports nothing when none of them is set" {
        test_environment | Should -BeNullOrEmpty
    }
}




Describe "test_services" {
    It "reports two processes with the same command line" {
        $services = @(
            @{ name = "signal-service-gold-main"; file = "C:\p.exe"; arguments = "-m signal_service" },
            @{ name = "signal-service-silver-main"; file = "C:\P.exe"; arguments = "-m signal_service" }
        )

        test_services $services | Should -BeLike "signal-service-silver-main would run with the same files as signal-service-gold-main*"
    }

    It "takes arguments that differ only in case as the same, as Windows paths do" {
        $services = @(
            @{ name = "signal-service-gold-main"; file = "C:\p.exe"; arguments = "-m signal_service --config `"C:\Config.toml`"" },
            @{ name = "signal-service-silver-main"; file = "C:\p.exe"; arguments = "-m signal_service --config `"C:\config.TOML`"" }
        )

        test_services $services | Should -BeLike "signal-service-silver-main would run with the same files*"
    }

    It "accepts different programs with the same arguments" {
        $services = @(
            @{ name = "trading-desk-gold"; file = "C:\desk.exe"; arguments = "-m x" },
            @{ name = "signal-service-gold-main"; file = "C:\signal.exe"; arguments = "-m x" }
        )

        test_services $services | Should -BeNullOrEmpty
    }

    It "accepts processes that differ in their arguments" {
        $services = @(
            @{ name = "trading-desk-gold"; file = "C:\p.exe"; arguments = "-m trading_desk" },
            @{ name = "trading-desk-silver"; file = "C:\p.exe"; arguments = "-m trading_desk --config `"C:\s.toml`"" }
        )

        test_services $services | Should -BeNullOrEmpty
    }
}




Describe "uses_notification" {
    It "follows -sources without a definition" {
        $script:sources = @("signal-service", "notification-service")

        uses_notification $null | Should -BeTrue
    }

    It "follows the definition when there is one" {
        $script:sources = @("signal-service", "notification-service")

        uses_notification @{ Desks = @(@{ Sources = @(@{ Kind = "signal-service" }) }) } | Should -BeFalse
        uses_notification @{ Desks = @(@{ Sources = @(@{ Kind = "signal-service" }) }, @{ Sources = @(@{ Kind = "notification-service" }) }) } | Should -BeTrue
    }
}




Describe "test_command_line, own_process_ids, stop_service and stop_leftovers" {
    BeforeAll {
        $script:file = "C:\repo\signal-service\.venv\Scripts\python.exe"
    }

    It "matches <case>: <expected>" -ForEach @(
        @{ case = "the launcher with a trailing space"; line = "`"C:\repo\signal-service\.venv\Scripts\python.exe`" -m signal_service "; arguments = "-m signal_service"; expected = $true },
        @{ case = "the same file with more arguments"; line = "`"C:\repo\signal-service\.venv\Scripts\python.exe`" -m signal_service --config `"x.toml`""; arguments = "-m signal_service"; expected = $false },
        @{ case = "another config file"; line = "`"C:\repo\signal-service\.venv\Scripts\python.exe`" -m signal_service --config `"C:\b\xa.toml`""; arguments = "-m signal_service --config `"C:\b\a.toml`""; expected = $false },
        @{ case = "another file with the same arguments"; line = "`"C:\other\python.exe`" -m signal_service"; arguments = "-m signal_service"; expected = $false },
        @{ case = "no arguments, quoted"; line = "`"C:\repo\signal-service\.venv\Scripts\python.exe`" "; arguments = ""; expected = $true },
        @{ case = "no arguments, but the process has some"; line = "`"C:\repo\signal-service\.venv\Scripts\python.exe`" --x"; arguments = ""; expected = $false },
        @{ case = "no arguments, unquoted"; line = "C:\repo\signal-service\.venv\Scripts\python.exe"; arguments = ""; expected = $true },
        @{ case = "arguments given with a trailing space"; line = "`"C:\repo\signal-service\.venv\Scripts\python.exe`" -m signal_service "; arguments = "-m signal_service "; expected = $true }
    ) {
        test_command_line $line $file $arguments | Should -Be $expected
    }

    It "stops only the copy started with the same arguments" {
        Mock Get-CimInstance {
            [pscustomobject]@{ ProcessId = 1; CommandLine = "`"$file`" -m signal_service " },
            [pscustomobject]@{ ProcessId = 2; CommandLine = "`"$file`" -m signal_service --config `"x.toml`"" },
            [pscustomobject]@{ ProcessId = 3; CommandLine = $null }
        }
        Mock Stop-Process {}
        Mock write_log {}

        stop_service @{ name = "signal-service"; file = $file; arguments = "-m signal_service" }

        Should -Invoke Stop-Process -Times 1 -Exactly
        Should -Invoke Stop-Process -Times 1 -Exactly -ParameterFilter { $Id -eq 1 }
    }

    It "stops every leftover on start, whatever arguments follow" {
        Mock Get-CimInstance {
            [pscustomobject]@{ ProcessId = 1; CommandLine = "`"$file`" -m signal_service " },
            [pscustomobject]@{ ProcessId = 2; CommandLine = "`"$file`" -m signal_service --config `"x.toml`"" },
            [pscustomobject]@{ ProcessId = 3; CommandLine = "`"$file`" -m pytest" }
        }
        Mock Stop-Process {}
        Mock write_log {}

        stop_leftovers @(@{ name = "signal-service"; file = $file; arguments = "-m signal_service" })

        Should -Invoke Stop-Process -Times 2 -Exactly
        Should -Invoke Stop-Process -Times 0 -Exactly -ParameterFilter { $Id -eq 3 }
    }

    It "finds leftovers whose arguments hold brackets" {
        $arguments = "-m signal_service --config `"C:\x [1]\a.toml`""
        Mock Get-CimInstance {
            [pscustomobject]@{ ProcessId = 1; CommandLine = "`"$file`" $arguments " }
        }
        Mock Stop-Process {}
        Mock write_log {}

        stop_leftovers @(@{ name = "signal-service"; file = $file; arguments = $arguments })

        Should -Invoke Stop-Process -Times 1 -Exactly
    }

    It "finds leftovers under a folder with brackets, and any copy of a file without arguments" {
        $bracketed = "C:\work [old]\NotificationService.exe"
        Mock Get-CimInstance {
            [pscustomobject]@{ ProcessId = 1; CommandLine = "`"$bracketed`" " },
            [pscustomobject]@{ ProcessId = 2; CommandLine = "`"$bracketed`" --Relay:BackendUrl=http://127.0.0.1:5001" },
            [pscustomobject]@{ ProcessId = 3; CommandLine = $null }
        }
        Mock Stop-Process {}
        Mock write_log {}

        stop_leftovers @(@{ name = "notification-service"; file = $bracketed; arguments = "" })

        Should -Invoke Stop-Process -Times 2 -Exactly
        Should -Invoke Stop-Process -Times 0 -Exactly -ParameterFilter { $Id -eq 3 }
    }

    Context "when the supervisor was given the file and the arguments of a service" {
        BeforeAll {
            # The supervisor (this process), the shell that started it and that shell's parent carry the
            # service's file and arguments on their command lines; 901 is a real leftover, and 902 took
            # the ID of the supervisor's ended parent.
            $script:own_line = "powershell.exe -File Start_Pipeline.ps1 -signal_python `"$file`" -signal_arguments -m signal_service"
            $script:start = Get-Date "2026-12-02 12:00:00"
            $script:known = @{ name = "signal-service"; file = $file; arguments = "-m signal_service" }

            function script:stop_with($function)
            {
                if ($function -eq "stop_leftovers")
                {
                    stop_leftovers @($known)
                }
                else
                {
                    stop_service $known
                }
            }
        }

        It "<function> stops the leftover but not the supervisor or the processes that started it" -ForEach @(
            @{ function = "stop_leftovers" },
            @{ function = "stop_service" }
        ) {
            Mock Get-CimInstance {
                [pscustomobject]@{ ProcessId = 800; ParentProcessId = 1; CreationDate = $start; CommandLine = "cmd.exe /c cmd.exe /c $own_line" },
                [pscustomobject]@{ ProcessId = 900; ParentProcessId = 800; CreationDate = $start.AddSeconds(1); CommandLine = "cmd.exe /c $own_line" },
                [pscustomobject]@{ ProcessId = $PID; ParentProcessId = 900; CreationDate = $start.AddSeconds(2); CommandLine = $own_line },
                [pscustomobject]@{ ProcessId = 901; ParentProcessId = 1; CreationDate = $start; CommandLine = "`"$file`" -m signal_service" }
            }
            Mock Stop-Process {}
            Mock write_log {}

            stop_with $function

            Should -Invoke Stop-Process -Times 1 -Exactly
            Should -Invoke Stop-Process -Times 1 -Exactly -ParameterFilter { $Id -eq 901 }
            Should -Invoke Stop-Process -Times 0 -Exactly -ParameterFilter { $Id -eq $PID -or $Id -eq 900 -or $Id -eq 800 }
        }

        It "<function> stops a process that took the ID of the supervisor's ended parent" -ForEach @(
            @{ function = "stop_leftovers" },
            @{ function = "stop_service" }
        ) {
            Mock Get-CimInstance {
                [pscustomobject]@{ ProcessId = $PID; ParentProcessId = 902; CreationDate = $start; CommandLine = $own_line },
                [pscustomobject]@{ ProcessId = 902; ParentProcessId = 1; CreationDate = $start.AddSeconds(1); CommandLine = "`"$file`" -m signal_service" }
            }
            Mock Stop-Process {}
            Mock write_log {}

            stop_with $function

            Should -Invoke Stop-Process -Times 1 -Exactly
            Should -Invoke Stop-Process -Times 1 -Exactly -ParameterFilter { $Id -eq 902 }
        }
    }

    It "own_process_ids <case>" -ForEach @(
        @{ case = "is only the supervisor when it is not in the list"; list = @(); expected = @($PID) },
        @{ case = "is only the supervisor when its parent is not in the list"; list = @(
                [pscustomobject]@{ ProcessId = $PID; ParentProcessId = 5; CreationDate = (Get-Date "2026-12-02 12:00:01") }
            ); expected = @($PID)
        },
        @{ case = "stops at a parent without a creation date"; list = @(
                [pscustomobject]@{ ProcessId = $PID; ParentProcessId = 5; CreationDate = (Get-Date "2026-12-02 12:00:01") },
                [pscustomobject]@{ ProcessId = 5; ParentProcessId = 1; CreationDate = $null }
            ); expected = @($PID)
        },
        @{ case = "stops when the supervisor has no creation date"; list = @(
                [pscustomobject]@{ ProcessId = $PID; ParentProcessId = 5; CreationDate = $null },
                [pscustomobject]@{ ProcessId = 5; ParentProcessId = 1; CreationDate = (Get-Date "2026-12-02 12:00:00") }
            ); expected = @($PID)
        },
        @{ case = "skips a parent created after its child"; list = @(
                [pscustomobject]@{ ProcessId = $PID; ParentProcessId = 5; CreationDate = (Get-Date "2026-12-02 12:00:00") },
                [pscustomobject]@{ ProcessId = 5; ParentProcessId = 1; CreationDate = (Get-Date "2026-12-02 12:00:01") }
            ); expected = @($PID)
        },
        @{ case = "takes a parent created at the same time as its child"; list = @(
                [pscustomobject]@{ ProcessId = $PID; ParentProcessId = 5; CreationDate = (Get-Date "2026-12-02 12:00:00") },
                [pscustomobject]@{ ProcessId = 5; ParentProcessId = 0; CreationDate = (Get-Date "2026-12-02 12:00:00") }
            ); expected = @($PID, 5)
        },
        @{ case = "stops at a parent ID of 0"; list = @(
                [pscustomobject]@{ ProcessId = $PID; ParentProcessId = 0; CreationDate = (Get-Date "2026-12-02 12:00:00") }
            ); expected = @($PID)
        },
        @{ case = "stops at a process that is its own parent"; list = @(
                [pscustomobject]@{ ProcessId = $PID; ParentProcessId = $PID; CreationDate = (Get-Date "2026-12-02 12:00:00") }
            ); expected = @($PID)
        },
        @{ case = "follows every parent and stops at a loop"; list = @(
                [pscustomobject]@{ ProcessId = $PID; ParentProcessId = 5; CreationDate = (Get-Date "2026-12-02 12:00:02") },
                [pscustomobject]@{ ProcessId = 5; ParentProcessId = 6; CreationDate = (Get-Date "2026-12-02 12:00:01") },
                [pscustomobject]@{ ProcessId = 6; ParentProcessId = 5; CreationDate = (Get-Date "2026-12-02 12:00:00") }
            ); expected = @($PID, 5, 6)
        }
    ) {
        $ids = @(own_process_ids $list)

        $ids.Count | Should -Be $expected.Count
        $ids | Should -Be $expected
    }
}




Describe "open_supervisor_id and close_supervisor_id" {
    BeforeEach {
        $script:id_dir = Join-Path (Get-PSDrive TestDrive).Root "ids"
        $script:path = Join-Path $id_dir "supervisor-$PID.pid"
        $script:id_file = $null

        Remove-Item $id_dir -Recurse -ErrorAction silentlycontinue
        Mock write_log {}
    }

    AfterEach {
        close_supervisor_id
    }

    It "creates the folder and holds supervisor-<pid>.pid open, so that no other process can open it for writing" {
        open_supervisor_id

        Test-Path -LiteralPath $path | Should -BeTrue
        { [System.IO.File]::Open($path, [System.IO.FileMode]::Open, [System.IO.FileAccess]::ReadWrite, [System.IO.FileShare]::None).Dispose() } |
            Should -Throw
        Should -Invoke write_log -Times 0 -Exactly
    }

    It "closes and removes the file" {
        open_supervisor_id
        close_supervisor_id

        Test-Path -LiteralPath $path | Should -BeFalse
        $id_file | Should -BeNullOrEmpty
    }

    It "does nothing on close when no file was opened" {
        Mock Remove-Item {}

        close_supervisor_id

        Should -Invoke Remove-Item -Times 0 -Exactly
    }

    It "logs and goes on when the file cannot be opened" {
        # A file in place of the folder makes both the folder and the file fail.
        New-Item $id_dir -ItemType file -Force | Out-Null

        { open_supervisor_id } | Should -Not -Throw

        $id_file | Should -BeNullOrEmpty
        Should -Invoke write_log -Times 1 -Exactly -ParameterFilter { $message -like "Could not open the supervisor file in $id_dir*" }
    }
}




Describe "start_service" {
    BeforeEach {
        $script:log_dir = (New-Item "TestDrive:\logs" -ItemType directory -Force).FullName

        Mock Start-Process { [pscustomobject]@{ Id = 7; Handle = 1 } }
        Mock write_log {}
        $script:saved = @{}
    }

    AfterEach {
        restore_variables $saved
    }

    It "sets the environment of the service for the start and then puts it back" {
        $script:saved = save_variables
        [System.Environment]::SetEnvironmentVariable("TRADING_DESK_PORT", "4000")
        $script:seen = $null
        Mock Start-Process {
            $script:seen = @([System.Environment]::GetEnvironmentVariable("TRADING_DESK_HOST"), [System.Environment]::GetEnvironmentVariable("TRADING_DESK_PORT"))
            [pscustomobject]@{ Id = 7; Handle = 1 }
        }
        $service = @{ name = "trading-desk-gold"; file = "python.exe"; arguments = "-m trading_desk"; directory = $log_dir; environment = @{ TRADING_DESK_HOST = "127.0.0.1"; TRADING_DESK_PORT = "5001" } }

        start_service $service

        $script:seen                                                       | Should -Be @("127.0.0.1", "5001")
        [System.Environment]::GetEnvironmentVariable("TRADING_DESK_PORT") | Should -Be "4000"
        [System.Environment]::GetEnvironmentVariable("TRADING_DESK_HOST") | Should -BeNullOrEmpty
    }

    It "puts the environment back when the start fails" {
        $script:saved = save_variables
        [System.Environment]::SetEnvironmentVariable("TRADING_DESK_PORT", "4000")
        Mock Start-Process { throw "cannot start" }
        $service = @{ name = "trading-desk-gold"; file = "python.exe"; arguments = "-m trading_desk"; directory = $log_dir; environment = @{ TRADING_DESK_HOST = "127.0.0.1"; TRADING_DESK_PORT = "5001" } }

        { start_service $service } | Should -Throw "cannot start"

        [System.Environment]::GetEnvironmentVariable("TRADING_DESK_PORT") | Should -Be "4000"
        [System.Environment]::GetEnvironmentVariable("TRADING_DESK_HOST") | Should -BeNullOrEmpty
    }

    It "gives a signal source the path of its heartbeat file for the start, besides its environment" {
        $script:saved = save_variables
        [System.Environment]::SetEnvironmentVariable("SIGNAL_HEARTBEAT", "elsewhere.heartbeat")
        $script:seen = $null
        Mock Start-Process {
            $script:seen = @([System.Environment]::GetEnvironmentVariable("SIGNAL_HEARTBEAT"), [System.Environment]::GetEnvironmentVariable("SIGNAL_DESK_URL"))
            [pscustomobject]@{ Id = 7; Handle = 1 }
        }
        $environment = @{ SIGNAL_DESK_URL = "http://127.0.0.1:5000/order" }
        $service = @{ name = "signal-service-gold-main"; file = "python.exe"; arguments = "-m signal_service"; directory = $log_dir; environment = $environment; heartbeat_variable = "SIGNAL_HEARTBEAT" }

        start_service $service

        $script:seen                                                      | Should -Be @("$log_dir\signal-service-gold-main.heartbeat", "http://127.0.0.1:5000/order")
        $service.heartbeat                                                | Should -Be "$log_dir\signal-service-gold-main.heartbeat"
        $service.environment.Keys                                         | Should -Be @("SIGNAL_DESK_URL")
        [System.Environment]::GetEnvironmentVariable("SIGNAL_HEARTBEAT")  | Should -Be "elsewhere.heartbeat"
        [System.Environment]::GetEnvironmentVariable("SIGNAL_DESK_URL")   | Should -BeNullOrEmpty
    }

    It "puts the heartbeat variable back when the start fails" {
        $script:saved = save_variables
        Mock Start-Process { throw "cannot start" }
        $service = @{ name = "notification-service"; file = "NotificationService.exe"; arguments = ""; directory = $log_dir; heartbeat_variable = "Relay__HeartbeatPath" }

        { start_service $service } | Should -Throw "cannot start"

        [System.Environment]::GetEnvironmentVariable("Relay__HeartbeatPath") | Should -BeNullOrEmpty
    }

    It "gives a desk no heartbeat file" {
        $script:saved = save_variables
        $script:seen = "not started"
        Mock Start-Process {
            $script:seen = [System.Environment]::GetEnvironmentVariable("SIGNAL_HEARTBEAT")
            [pscustomobject]@{ Id = 7; Handle = 1 }
        }
        $service = @{ name = "trading-desk"; file = "python.exe"; arguments = "-m trading_desk"; directory = $log_dir }

        start_service $service

        $script:seen       | Should -BeNullOrEmpty
        $service.heartbeat | Should -BeNullOrEmpty
    }

    It "names the log files after the service and the start time" {
        $service = @{ name = "signal-service-gold-main"; file = "python.exe"; arguments = "-m signal_service"; directory = $log_dir }

        start_service $service

        Should -Invoke Start-Process -Times 1 -Exactly -ParameterFilter {
            $RedirectStandardError -match "\\signal-service-gold-main-\d{8}-\d{6}\.err\.log$" -and $ArgumentList -eq "-m signal_service"
        }
    }
}




Describe "test_notification_build" {
    BeforeEach {
        Remove-Item "TestDrive:\project" -Recurse -Force -ErrorAction silentlycontinue
        $script:notification_project = (New-Item "TestDrive:\project" -ItemType directory -Force).FullName
        $output = "$notification_project\bin\Release\net10.0"
        $script:notification = (New-Item "$output\NotificationService.exe" -ItemType file -Force).FullName
        $script:assembly = New-Item "$output\NotificationService.dll" -ItemType file -Force
        $script:code = New-Item "$notification_project\Worker.cs" -ItemType file -Force
        New-Item "$notification_project\obj\Generated.cs" -ItemType file -Force | Out-Null
        $assembly.LastWriteTimeUtc = [datetime]::UtcNow.AddMinutes(-1)
        $code.LastWriteTimeUtc = [datetime]::UtcNow.AddMinutes(-2)
    }

    It "does not build when the build is newer than the sources, whatever is under obj" {
        test_notification_build | Should -BeFalse
    }

    It "builds when a source file is newer than the build, as after an update" {
        $code.LastWriteTimeUtc = [datetime]::UtcNow

        test_notification_build | Should -BeTrue
    }

    It "builds when the program or its assembly is missing" {
        Remove-Item $assembly.FullName

        test_notification_build | Should -BeTrue

        $script:notification = Join-Path $notification_project "bin\missing.exe"

        test_notification_build | Should -BeTrue
    }

    It "builds when the project file is newer than the build" {
        (New-Item "$notification_project\NotificationService.csproj" -ItemType file -Force).LastWriteTimeUtc = [datetime]::UtcNow

        test_notification_build | Should -BeTrue
    }

    It "does not count a newer source under the build output" {
        New-Item "$notification_project\bin\Release\Copied.cs" -ItemType file -Force | Out-Null

        test_notification_build | Should -BeFalse
    }

    It "finds newer sources when the repository itself sits under a folder named bin" {
        $script:notification_project = (New-Item "TestDrive:\bin\project" -ItemType directory -Force).FullName
        $output = "$notification_project\bin\Release\net10.0"
        $script:notification = (New-Item "$output\NotificationService.exe" -ItemType file -Force).FullName
        (New-Item "$output\NotificationService.dll" -ItemType file -Force).LastWriteTimeUtc = [datetime]::UtcNow.AddMinutes(-1)
        New-Item "$notification_project\Worker.cs" -ItemType file -Force | Out-Null

        test_notification_build | Should -BeTrue
    }

    It "leaves a Debug build alone, since the supervisor builds Release" {
        $script:notification = (New-Item "$notification_project\bin\Debug\net10.0\NotificationService.exe" -ItemType file -Force).FullName
        New-Item "$notification_project\bin\Debug\net10.0\NotificationService.dll" -ItemType file -Force | Out-Null
        $code.LastWriteTimeUtc = [datetime]::UtcNow.AddMinutes(1)

        test_notification_build | Should -BeFalse
    }

    It "leaves a program outside the build output alone" {
        $script:notification = (New-Item "TestDrive:\elsewhere\NotificationService.exe" -ItemType file -Force).FullName
        $code.LastWriteTimeUtc = [datetime]::UtcNow

        test_notification_build | Should -BeFalse
    }
}




Describe "test_strategy_names" {
    BeforeEach {
        $script:pipeline_dir = (New-Item "TestDrive:\pipeline" -ItemType directory -Force).FullName
        new_default_files
        $script:desk_file = Join-Path $pipeline_dir "trading-desk\strategies.toml"
        $script:source_file = Join-Path $pipeline_dir "signal-service\strategies.toml"
        $script:names = @{ $desk_file = @("MALC", "RSB", "BOH"); $source_file = @("MALC", "RSB") }

        Mock read_strategy_names {
            $table = @{}

            foreach ($path in $paths)
            {
                $table[$path] = if ($script:names[$path] -is [string]) { [pscustomobject]@{ error = $script:names[$path] } } else { [pscustomobject]@{ names = @($script:names[$path]) } }
            }

            $table
        }
    }

    It "accepts a signal service whose strategies are all in the strategy file of its desk" {
        test_strategy_names (Import-PowerShellDataFile -LiteralPath (write_definition (one_desk))) | Should -BeNullOrEmpty

        Should -Invoke read_strategy_names -Times 1 -Exactly -ParameterFilter { "$paths" -eq "$desk_file $source_file" }
    }

    It "reports a strategy of the signal service that the desk does not have" {
        $script:names[$source_file] = @("MALC", "RSB", "NEW")

        test_strategy_names (Import-PowerShellDataFile -LiteralPath (write_definition (one_desk))) |
            Should -Be "Source main of Desk gold runs strategy NEW that the desk's strategy file does not have: $desk_file"
    }

    It "compares the names case by case" {
        $script:names[$source_file] = @("malc")

        test_strategy_names (Import-PowerShellDataFile -LiteralPath (write_definition (one_desk))) | Should -BeLike "*runs strategy malc that*"
    }

    It "compares each source with the file of its own desk, by default and absolute paths" {
        $silver_desk = (New-Item "$pipeline_dir\trading-desk\strategies.silver.toml" -ItemType file -Force).FullName
        $absolute = (New-Item "TestDrive:\elsewhere\silver.toml" -ItemType file -Force).FullName
        $script:names[$silver_desk] = @("RSB")
        $script:names[$absolute] = @("RSB", "MALC")
        $gold = "@{ Name = 'gold'; Url = 'http://127.0.0.1:5000'; Sources = @( @{ Kind = 'signal-service'; Name = 'main' }, @{ Kind = 'signal-service'; Name = 'more' } ) }"
        $silver = "@{ Name = 'silver'; Url = 'http://127.0.0.1:5001'; Strategies = 'strategies.silver.toml'; Sources = @( @{ Kind = 'signal-service'; Name = 'main'; Strategies = '$absolute' } ) }"

        $problems = test_strategy_names (Import-PowerShellDataFile -LiteralPath (write_definition "@{ Desks = @( $gold, $silver ) }"))

        $problems | Should -Be @("Source main of Desk silver runs strategy MALC that the desk's strategy file does not have: $silver_desk")
        Should -Invoke read_strategy_names -Times 1 -Exactly -ParameterFilter { "$paths" -eq "$desk_file $source_file $silver_desk $absolute" }
    }

    It "reports a strategy file that cannot be read once" {
        $script:names[$desk_file] = "Expected '=' after a key (line 2)"
        $gold = "@{ Name = 'gold'; Url = 'http://127.0.0.1:5000'; Sources = @( @{ Kind = 'signal-service'; Name = 'main' }, @{ Kind = 'signal-service'; Name = 'more' } ) }"

        test_strategy_names (Import-PowerShellDataFile -LiteralPath (write_definition "@{ Desks = @( $gold ) }")) |
            Should -Be @("Strategy file $desk_file cannot be read: Expected '=' after a key (line 2)")
    }

    It "reports one problem when the names cannot be read at all" {
        Mock read_strategy_names { throw "the Python of the signal service was not found: python.exe" }

        test_strategy_names (Import-PowerShellDataFile -LiteralPath (write_definition (one_desk))) |
            Should -Be @("The strategy names cannot be compared: the Python of the signal service was not found: python.exe")
    }

    It "reads a file named twice in different case once" {
        $upper = "@{ Name = 'gold'; Url = 'http://127.0.0.1:5000'; Sources = @( @{ Kind = 'signal-service'; Name = 'main'; Strategies = '$($source_file.ToUpper())' }, @{ Kind = 'signal-service'; Name = 'more' } ) }"

        test_strategy_names (Import-PowerShellDataFile -LiteralPath (write_definition "@{ Desks = @( $upper ) }")) | Should -BeNullOrEmpty

        Should -Invoke read_strategy_names -Times 1 -Exactly -ParameterFilter { $paths.Count -eq 2 }
    }

    It "reports a file whose names did not come back" {
        Mock read_strategy_names { @{} }

        test_strategy_names (Import-PowerShellDataFile -LiteralPath (write_definition (one_desk))) |
            Should -Be @("Strategy file $desk_file cannot be read: no names came back", "Strategy file $source_file cannot be read: no names came back")
    }

    It "does not run Python for a desk with a notification service only" {
        $definition = "@{ Desks = @( @{ Name = 'gold'; Url = 'http://127.0.0.1:5000'; Sources = @( @{ Kind = 'notification-service'; Name = 'alerts' } ) } ) }"

        test_strategy_names (Import-PowerShellDataFile -LiteralPath (write_definition $definition)) | Should -BeNullOrEmpty

        Should -Invoke read_strategy_names -Times 0 -Exactly
    }

    It "skips the files that test_pipeline reports" {
        $definition = Import-PowerShellDataFile -LiteralPath (write_definition (one_desk "" "Strategies = 'missing.toml'"))

        test_strategy_names $definition | Should -BeNullOrEmpty
        test_pipeline $definition       | Should -BeLike "*Strategies not found*"

        Should -Invoke read_strategy_names -Times 0 -Exactly
    }
}




Describe "read_strategy_names" {
    BeforeEach {
        $script:names_script = Join-Path $PSScriptRoot "..\strategy_names.py"
        $script:fake = Join-Path (Get-PSDrive TestDrive).Root "python.cmd"
    }

    It "fails when the Python of the signal service is missing" {
        $script:signal_python = Join-Path (Get-PSDrive TestDrive).Root "missing\python.exe"

        { read_strategy_names @("a.toml") } | Should -Throw "the Python of the signal service was not found:*"
    }

    It "fails when the script ends with an error" {
        Set-Content $fake "@echo off`r`necho Traceback 1>&2`r`nexit /b 3"
        $script:signal_python = $fake

        { read_strategy_names @("a.toml") } | Should -Throw "*ended with code 3"
    }

    It "reads the names despite a line on stderr" {
        Set-Content $fake "@echo off`r`necho a warning 1>&2`r`necho {`"a.toml`": {`"names`": [`"MALC`"]}}"
        $script:signal_python = $fake
        $ErrorActionPreference = "Stop"

        (read_strategy_names @("a.toml"))["a.toml"].names | Should -Be @("MALC")
    }

    It "fails when the script prints no JSON" {
        Set-Content $fake "@echo off`r`necho not the names"
        $script:signal_python = $fake

        { read_strategy_names @("a.toml") } | Should -Throw "*did not print the names as JSON"
    }

    It "passes the strategy files of the repository with the Python of the signal service" {
        $script:signal_python = Join-Path $PSScriptRoot "..\..\signal-pipeline\signal-service\.venv\Scripts\python.exe"
        $script:pipeline_dir = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot "..\..\signal-pipeline"))

        if (!(Test-Path $signal_python))
        {
            Set-ItResult -Skipped -Because "the signal service has no .venv here"
            return
        }

        $read = read_strategy_names @("$pipeline_dir\signal-service\strategies.toml", "$pipeline_dir\trading-desk\strategies.toml")

        $read["$pipeline_dir\signal-service\strategies.toml"].names | Should -Be @("MALC", "RSB")
        $read["$pipeline_dir\trading-desk\strategies.toml"].names  | Should -Contain "BOH"
        test_strategy_names @{ Desks = @(@{ Name = "gold"; Url = "http://127.0.0.1:5000"; Sources = @(@{ Kind = "signal-service"; Name = "main" }) }) } | Should -BeNullOrEmpty
    }

    It "reports a file that is not UTF-8 by itself and takes only tables as names" {
        $script:signal_python = Join-Path $PSScriptRoot "..\..\signal-pipeline\signal-service\.venv\Scripts\python.exe"

        if (!(Test-Path $signal_python))
        {
            Set-ItResult -Skipped -Because "the signal service has no .venv here"
            return
        }

        $broken = Join-Path (Get-PSDrive TestDrive).Root "broken.toml"
        $tables = Join-Path (Get-PSDrive TestDrive).Root "tables.toml"
        [System.IO.File]::WriteAllBytes($broken, [byte[]](0x5b, 0xb0, 0xa1, 0x5d, 0x0a))
        Set-Content $tables "title = 'x'`r`n[MALC]`r`nvolume = 1`r`n[MALC.inner]`r`nx = 1`r`n[RSB]"

        $read = read_strategy_names @($broken, $tables)

        $read[$broken].error | Should -Not -BeNullOrEmpty
        $read[$tables].names | Should -Be @("MALC", "RSB")
    }
}




Describe "start_supervisor" {
    BeforeEach {
        $script:pipeline_dir = (New-Item "TestDrive:\pipeline" -ItemType directory -Force).FullName
        new_default_files

        # The strategy names of the definition files here are not compared, so no Python is needed.
        Mock read_strategy_names {
            $table = @{}
            $paths | ForEach-Object { $table[$_] = [pscustomobject]@{ names = @() } }
            $table
        }
        Mock write_log {}
        Mock show_notification {}
        Mock stop_leftovers {}
        Mock stop_service {}
        Mock start_service {}
        Mock remove_old_logs {}
        Mock open_supervisor_id {}
        Mock close_supervisor_id {}

        # A start that should have failed would otherwise run the loop for ever.
        Mock Start-Sleep { throw "The supervisor reached its loop" }
    }

    It "touches no process when the definition has a problem" {
        $script:pipeline = write_definition "@{ Desks = @( @{ Name = 'Gold'; Url = 'http://127.0.0.1:5000'; Sources = @( @{ Kind = 'signal-service'; Name = 'main' } ) } ) }"

        { start_supervisor @{ pipeline = $pipeline } } | Should -Throw "*has problems*lowercase*"

        Should -Invoke write_log -Times 1 -Exactly -ParameterFilter { $message -like "Supervisor could not start*" }
        Should -Invoke stop_leftovers -Times 0 -Exactly
        Should -Invoke stop_service -Times 0 -Exactly
        Should -Invoke start_service -Times 0 -Exactly
    }

    It "holds its file open from before the check until it has given up" {
        $script:order = @()
        Mock open_supervisor_id { $script:order += "open" }
        Mock close_supervisor_id { $script:order += "close" }
        Mock prepare_services { $script:order += "check"; throw "The check failed" }
        Mock write_log { if ($message -like "Supervisor could not start*") { $script:order += "could not start" } }

        { start_supervisor @{} } | Should -Throw "The check failed"

        $order | Should -Be @("open", "check", "could not start", "close")
    }

    It "holds its file open from before the check until it has stopped the services" {
        $script:pipeline = ""
        $script:sources = @("signal-service")
        $script:python = (New-Item "TestDrive:\desk\python.exe" -ItemType file -Force).FullName
        $script:signal_python = $python
        $script:check_seconds = 5
        $script:health_url = "http://127.0.0.1:5000/health"
        $script:pipeline_dir = (Get-PSDrive TestDrive).Root
        $script:order = @()
        Mock open_supervisor_id { $script:order += "open" }
        Mock close_supervisor_id { $script:order += "close" }
        Mock stop_leftovers { $script:order += "stop_leftovers" }
        Mock write_log { if ($message -eq "Supervisor stopped") { $script:order += "stopped" } }

        { start_supervisor @{} } | Should -Throw "The supervisor reached its loop"

        $order | Should -Be @("open", "stop_leftovers", "stopped", "close")
        Should -Invoke open_supervisor_id -Times 1 -Exactly
        Should -Invoke close_supervisor_id -Times 1 -Exactly
    }

    It "shows the first line of the reason when the start fails" {
        $script:pipeline = write_definition "@{ Desks = @( @{ Name = 'Gold'; Url = 'http://127.0.0.1:5000'; Sources = @( @{ Kind = 'signal-service'; Name = 'main' } ) } ) }"

        { start_supervisor @{ pipeline = $pipeline } } | Should -Throw "Pipeline definition * has problems:*lowercase*"

        Should -Invoke show_notification -Times 1 -Exactly -ParameterFilter {
            $title -eq "Pipeline did not start" -and $detail -eq "See supervisor.log. Pipeline definition $pipeline has problems"
        }
    }

    It "shows a one-line reason as it is" {
        $script:pipeline = ""
        $script:sources = @("signal-service")
        $script:python = Join-Path (Get-PSDrive TestDrive).Root "missing\python.exe"
        $script:pipeline_dir = (Get-PSDrive TestDrive).Root

        { start_supervisor @{} } | Should -Throw "trading-desk not found*"

        Should -Invoke show_notification -Times 1 -Exactly -ParameterFilter {
            $title -eq "Pipeline did not start" -and $detail -eq "See supervisor.log. trading-desk not found: $python"
        }
    }

    It "shows no notification when the start succeeds" {
        $script:pipeline = ""
        $script:sources = @("signal-service")
        $script:python = (New-Item "TestDrive:\desk\python.exe" -ItemType file -Force).FullName
        $script:signal_python = $python
        $script:check_seconds = 5
        $script:health_url = "http://127.0.0.1:5000/health"
        $script:pipeline_dir = (Get-PSDrive TestDrive).Root

        { start_supervisor @{} } | Should -Throw "The supervisor reached its loop"

        Should -Invoke show_notification -Times 0 -Exactly
    }

    It "touches no process when a program is missing" {
        $script:pipeline = ""
        $script:sources = @("signal-service")
        $script:python = Join-Path (Get-PSDrive TestDrive).Root "missing\python.exe"
        $script:signal_python = $python
        $script:notification = $python
        $script:pipeline_dir = (Get-PSDrive TestDrive).Root

        { start_supervisor @{} } | Should -Throw "trading-desk not found*"

        Should -Invoke stop_leftovers -Times 0 -Exactly
        Should -Invoke start_service -Times 0 -Exactly
    }

    It "touches no process when only the signal service program is missing" {
        $script:pipeline = ""
        $script:sources = @("signal-service")
        $script:python = (New-Item "TestDrive:\desk\python.exe" -ItemType file -Force).FullName
        $script:signal_python = Join-Path (Get-PSDrive TestDrive).Root "missing\python.exe"
        $script:notification = $signal_python
        $script:pipeline_dir = (Get-PSDrive TestDrive).Root

        { start_supervisor @{} } | Should -Throw "signal-service not found*"

        Should -Invoke stop_leftovers -Times 0 -Exactly
        Should -Invoke start_service -Times 0 -Exactly
    }

    It "touches no process when the notification service cannot be built" {
        $script:pipeline = ""
        $script:sources = @("notification-service")
        $script:notification = Join-Path (Get-PSDrive TestDrive).Root "missing\NotificationService.exe"
        Mock build_notification { throw "Building the notification service failed" }

        { start_supervisor @{} } | Should -Throw "Building*"

        Should -Invoke stop_leftovers -Times 0 -Exactly
        Should -Invoke start_service -Times 0 -Exactly
    }

    It "touches no process when two processes would run the same command line" {
        $script:python = (New-Item "TestDrive:\desk\python.exe" -ItemType file -Force).FullName
        $script:signal_python = (New-Item "TestDrive:\signal\python.exe" -ItemType file -Force).FullName
        $script:notification = Join-Path (Get-PSDrive TestDrive).Root "notification\NotificationService.exe"
        $script:desk_arguments = "-m trading_desk"
        $script:signal_arguments = "-m signal_service"
        $script:notification_arguments = ""
        $script:check_seconds = 5
        $silver = "@{ Name = 'silver'; Url = 'http://127.0.0.1:5001'; Sources = @( @{ Kind = 'signal-service'; Name = 'main' } ) }"
        $script:pipeline = write_definition "@{ Desks = @( @{ Name = 'gold'; Url = 'http://127.0.0.1:5000'; Sources = @( @{ Kind = 'signal-service'; Name = 'main' } ) }, $silver ) }"

        { start_supervisor @{ pipeline = $pipeline } } | Should -Throw "*would run with the same files*"

        Should -Invoke stop_leftovers -Times 0 -Exactly
        Should -Invoke start_service -Times 0 -Exactly
    }

    It "does not compare the settings without a definition file" {
        $script:pipeline = ""
        $script:sources = @("signal-service")
        $script:python = (New-Item "TestDrive:\desk\python.exe" -ItemType file -Force).FullName
        $script:signal_python = $python
        $script:desk_arguments = "-m same"
        $script:signal_arguments = "-m same"
        $script:check_seconds = 5
        $script:health_url = "http://127.0.0.1:5000/health"
        $script:pipeline_dir = (Get-PSDrive TestDrive).Root
        $script:notification = Join-Path (Get-PSDrive TestDrive).Root "notification\NotificationService.exe"

        { start_supervisor @{} } | Should -Throw "The supervisor reached its loop"

        Should -Invoke stop_leftovers -Times 1 -Exactly
    }

    It "touches no process when a symbol is set in the environment" {
        $script:pipeline = write_definition (one_desk)
        $saved = save_variables
        [System.Environment]::SetEnvironmentVariable("MT5_SYMBOL", "XAUUSD")

        try
        {
            { start_supervisor @{ pipeline = $pipeline } } | Should -Throw "*MT5_SYMBOL is set*"
        }
        finally
        {
            restore_variables $saved
        }

        Should -Invoke stop_leftovers -Times 0 -Exactly
        Should -Invoke start_service -Times 0 -Exactly
    }

    It "reports a problem of the file and a symbol in the environment together" {
        $script:pipeline = write_definition "@{ Desks = @( @{ Name = 'Gold'; Url = 'http://127.0.0.1:5000'; Sources = @( @{ Kind = 'signal-service'; Name = 'main' } ) } ) }"
        $saved = save_variables
        [System.Environment]::SetEnvironmentVariable("MT5_SYMBOL", "XAUUSD")

        try
        {
            { start_supervisor @{ pipeline = $pipeline } } | Should -Throw "*lowercase*MT5_SYMBOL is set*"
        }
        finally
        {
            restore_variables $saved
        }
    }

    It "starts with a symbol in the environment when there is no definition file" {
        $script:pipeline = ""
        $script:sources = @("signal-service")
        $script:python = (New-Item "TestDrive:\desk\python.exe" -ItemType file -Force).FullName
        $script:signal_python = (New-Item "TestDrive:\signal\python.exe" -ItemType file -Force).FullName
        $script:desk_arguments = "-m trading_desk"
        $script:signal_arguments = "-m signal_service"
        $script:check_seconds = 5
        $script:health_url = "http://127.0.0.1:5000/health"
        $script:pipeline_dir = (Get-PSDrive TestDrive).Root
        $script:notification = Join-Path (Get-PSDrive TestDrive).Root "notification\NotificationService.exe"
        $saved = save_variables
        [System.Environment]::SetEnvironmentVariable("MT5_SYMBOL", "XAUUSD")

        try
        {
            { start_supervisor @{} } | Should -Throw "The supervisor reached its loop"
        }
        finally
        {
            restore_variables $saved
        }

        Should -Invoke stop_leftovers -Times 1 -Exactly
    }

    It "reports a strategy name that the desk does not have together with the other problems" {
        Mock read_strategy_names {
            $table = @{}
            $paths | ForEach-Object { $table[$_] = [pscustomobject]@{ names = @(if ($_ -like "*signal-service*") { "NEW" }) } }
            $table
        }
        $script:pipeline = write_definition "@{ Desks = @( @{ Name = 'Gold'; Url = 'http://127.0.0.1:5000'; Sources = @( @{ Kind = 'signal-service'; Name = 'main' } ) } ) }"

        { start_supervisor @{ pipeline = $pipeline } } | Should -Throw "*lowercase*runs strategy NEW that the desk's strategy file does not have*"

        Should -Invoke stop_leftovers -Times 0 -Exactly
        Should -Invoke start_service -Times 0 -Exactly
    }

    It "checks the heartbeat of the signal source and not of the desk in its loop" {
        $script:pipeline = ""
        $script:sources = @("signal-service")
        $script:python = (New-Item "TestDrive:\desk\python.exe" -ItemType file -Force).FullName
        $script:signal_python = (New-Item "TestDrive:\signal\python.exe" -ItemType file -Force).FullName
        $script:desk_arguments = "-m trading_desk"
        $script:signal_arguments = "-m signal_service"
        $script:check_seconds = 5
        $script:health_url = "http://127.0.0.1:5000/health"
        $script:pipeline_dir = (Get-PSDrive TestDrive).Root
        $script:notification = Join-Path (Get-PSDrive TestDrive).Root "notification\NotificationService.exe"
        Mock check_service {}
        Mock check_health {}
        Mock check_stall {}

        { start_supervisor @{} } | Should -Throw "The supervisor reached its loop"

        Should -Invoke check_stall -Times 1 -Exactly
        Should -Invoke check_stall -Times 1 -Exactly -ParameterFilter { $service.name -eq "signal-service" }
    }

    It "<case>" -ForEach @(
        @{ case = "stops a notification service left running once every check passed, then builds the newer program"; chosen = "notification-service"; present = $true; expected = @("stop notification-service", "build", "stop trading-desk signal-service notification-service") },
        @{ case = "builds a missing program before anything is stopped"; chosen = "notification-service"; present = $false; expected = @("build", "stop trading-desk signal-service notification-service") },
        @{ case = "does not build an older program when no notification service runs"; chosen = "signal-service"; present = $true; expected = @("stop trading-desk signal-service notification-service") },
        @{ case = "does not build a program that is up to date"; chosen = "notification-service"; present = $true; current = $true; expected = @("stop trading-desk signal-service notification-service") }
    ) {
        $script:pipeline = ""
        $script:sources = @($chosen)
        $script:python = (New-Item "TestDrive:\desk\python.exe" -ItemType file -Force).FullName
        $script:signal_python = (New-Item "TestDrive:\signal\python.exe" -ItemType file -Force).FullName
        $script:desk_arguments = "-m trading_desk"
        $script:signal_arguments = "-m signal_service"
        $script:notification_arguments = ""
        $script:check_seconds = 5
        $script:health_url = "http://127.0.0.1:5000/health"
        $script:pipeline_dir = (Get-PSDrive TestDrive).Root
        $script:notification = Join-Path (Get-PSDrive TestDrive).Root "built\NotificationService.exe"
        Remove-Item $notification -ErrorAction silentlycontinue

        if ($present)
        {
            New-Item $notification -ItemType file -Force | Out-Null
        }

        $script:calls = @()
        $script:current = [bool]$current
        Mock test_notification_build { !$script:current }
        Mock build_notification { New-Item $notification -ItemType file -Force | Out-Null; $script:calls += "build" }
        Mock stop_leftovers { $script:calls += "stop $($known.name -join ' ')" }

        { start_supervisor @{} } | Should -Throw "The supervisor reached its loop"

        $script:calls | Should -Be $expected
    }

    It "stops and builds nothing when a check fails, even with an older program" {
        $script:python = (New-Item "TestDrive:\desk\python.exe" -ItemType file -Force).FullName
        $script:signal_python = (New-Item "TestDrive:\signal\python.exe" -ItemType file -Force).FullName
        $script:notification = (New-Item "TestDrive:\built\NotificationService.exe" -ItemType file -Force).FullName
        $script:desk_arguments = "-m trading_desk"
        $script:signal_arguments = "-m signal_service"
        $script:notification_arguments = ""
        $script:check_seconds = 5
        $silver = "@{ Name = 'silver'; Url = 'http://127.0.0.1:5001'; Sources = @( @{ Kind = 'signal-service'; Name = 'main' } ) }"
        $script:pipeline = write_definition "@{ Desks = @( @{ Name = 'gold'; Url = 'http://127.0.0.1:5000'; Sources = @( @{ Kind = 'signal-service'; Name = 'main' }, @{ Kind = 'notification-service'; Name = 'alerts' } ) }, $silver ) }"
        Mock test_notification_build { $true }
        Mock build_notification {}

        { start_supervisor @{ pipeline = $pipeline } } | Should -Throw "*would run with the same files*"

        Should -Invoke stop_leftovers -Times 0 -Exactly
        Should -Invoke build_notification -Times 0 -Exactly
    }

    It "stops and builds nothing when a program is missing, even with an older notification program" {
        $script:pipeline = ""
        $script:sources = @("signal-service", "notification-service")
        $script:python = (New-Item "TestDrive:\desk\python.exe" -ItemType file -Force).FullName
        $script:signal_python = Join-Path (Get-PSDrive TestDrive).Root "missing\python.exe"
        $script:notification = (New-Item "TestDrive:\built\NotificationService.exe" -ItemType file -Force).FullName
        $script:desk_arguments = "-m trading_desk"
        $script:signal_arguments = "-m signal_service"
        $script:notification_arguments = ""
        $script:check_seconds = 5
        $script:health_url = "http://127.0.0.1:5000/health"
        $script:pipeline_dir = (Get-PSDrive TestDrive).Root
        Mock test_notification_build { $true }
        Mock build_notification {}

        { start_supervisor @{} } | Should -Throw "signal-service not found*"

        Should -Invoke stop_leftovers -Times 0 -Exactly
        Should -Invoke build_notification -Times 0 -Exactly
    }

    It "stops a leftover notification service and then builds with a definition file" {
        $script:python = (New-Item "TestDrive:\desk\python.exe" -ItemType file -Force).FullName
        $script:signal_python = (New-Item "TestDrive:\signal\python.exe" -ItemType file -Force).FullName
        $script:notification = (New-Item "TestDrive:\built\NotificationService.exe" -ItemType file -Force).FullName
        $script:desk_arguments = "-m trading_desk"
        $script:signal_arguments = "-m signal_service"
        $script:notification_arguments = ""
        $script:check_seconds = 5
        $script:pipeline = write_definition "@{ Desks = @( @{ Name = 'gold'; Url = 'http://127.0.0.1:5000'; Sources = @( @{ Kind = 'notification-service'; Name = 'alerts' } ) } ) }"
        $script:calls = @()
        Mock test_notification_build { $true }
        Mock build_notification { $script:calls += "build" }
        Mock stop_leftovers { $script:calls += "stop $($known.name -join ' ')" }

        { start_supervisor @{ pipeline = $pipeline } } | Should -Throw "The supervisor reached its loop"

        $script:calls | Should -Be @("stop notification-service", "build", "stop trading-desk signal-service notification-service")
    }

    It "says that the notification service was stopped when the build fails after that" {
        $script:pipeline = ""
        $script:sources = @("notification-service")
        $script:python = (New-Item "TestDrive:\desk\python.exe" -ItemType file -Force).FullName
        $script:notification = (New-Item "TestDrive:\built\NotificationService.exe" -ItemType file -Force).FullName
        $script:desk_arguments = "-m trading_desk"
        $script:notification_arguments = ""
        $script:check_seconds = 5
        $script:health_url = "http://127.0.0.1:5000/health"
        $script:pipeline_dir = (Get-PSDrive TestDrive).Root
        Mock test_notification_build { $true }
        Mock build_notification { throw "Building the notification service failed" }

        { start_supervisor @{} } | Should -Throw "Building the notification service failed; any notification service that was still running has been stopped for the build"

        Should -Invoke stop_leftovers -Times 1 -Exactly
        Should -Invoke start_service -Times 0 -Exactly
    }

    It "touches no process when -sources is given with -pipeline" {
        $script:pipeline = write_definition (one_desk)

        { start_supervisor @{ pipeline = $pipeline; sources = @("signal-service") } } | Should -Throw "*together with -sources*"

        Should -Invoke stop_leftovers -Times 0 -Exactly
        Should -Invoke start_service -Times 0 -Exactly
    }
}
