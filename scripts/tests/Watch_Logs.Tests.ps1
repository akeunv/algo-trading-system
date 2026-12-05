# Pester tests for how Watch_Logs.ps1 chooses the log file to follow.
#
# The script follows a log until Ctrl+C, so the tests read only its function definitions and the
# table of log kinds, and set the log folder to a test folder.

BeforeAll {
    $source = Join-Path $PSScriptRoot "..\Watch_Logs.ps1"
    $tree = [System.Management.Automation.Language.Parser]::ParseFile($source, [ref] $null, [ref] $null)

    foreach ($function in $tree.FindAll({ $args[0] -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $false))
    {
        . ([scriptblock]::Create($function.Extent.Text))
    }

    $table = $tree.Find({ $args[0] -is [System.Management.Automation.Language.AssignmentStatementAst] -and $args[0].Left.Extent.Text -eq '$logs' }, $false)
    $script:logs = $table.Right.Expression.SafeGetValue()


    function new_logs([string[]] $names)
    {
        foreach ($name in $names)
        {
            New-Item (Join-Path $log_dir $name) -ItemType file -Force | Out-Null
        }
    }
}




Describe "find_newest" {
    BeforeEach {
        $script:log_dir = (New-Item "TestDrive:\logs" -ItemType directory -Force).FullName

        Get-ChildItem $log_dir | Remove-Item
    }

    It "picks the latest start time, not the last name" {
        new_logs "trading-desk-20261201-090000.err.log", "trading-desk-gold-20261201-080000.err.log", "trading-desk-silver-20261130-230000.err.log"

        (find_newest $logs.desk "").Name | Should -Be "trading-desk-20261201-090000.err.log"
    }

    It "follows only the named process with -name" {
        new_logs "signal-service-gold-main-20261201-080000.err.log", "signal-service-gold-main2-20261201-090000.err.log", "signal-service-silver-main-20261201-100000.err.log"

        (find_newest $logs.signal "gold-main").Name | Should -Be "signal-service-gold-main-20261201-080000.err.log"
    }

    It "does not take a desk name for a signal source of that desk" {
        new_logs "signal-service-gold-main-20261201-080000.err.log"

        find_newest $logs.signal "gold" | Should -BeNullOrEmpty
    }

    It "reads the stream that each kind writes to" {
        new_logs "notification-service-20261201-080000.err.log", "notification-service-20261201-070000.out.log"

        (find_newest $logs.notification "").Name | Should -Be "notification-service-20261201-070000.out.log"
    }

    It "ignores files without a start time" {
        new_logs "trading-desk-old.err.log"

        find_newest $logs.desk "" | Should -BeNullOrEmpty
    }

    It "breaks a tie of start times by name" {
        new_logs "trading-desk-silver-20261201-080000.err.log", "trading-desk-gold-20261201-080000.err.log"

        (find_newest $logs.desk "").Name | Should -Be "trading-desk-silver-20261201-080000.err.log"
    }

    It "finds supervisor.log" {
        new_logs "supervisor.log", "supervisor-20261130-120000.log"

        (find_newest $logs.supervisor "").Name | Should -Be "supervisor.log"
    }
}




Describe "find_next" {
    BeforeEach {
        $script:log_dir = (New-Item "TestDrive:\logs" -ItemType directory -Force).FullName

        Get-ChildItem $log_dir | Remove-Item
        new_logs "signal-service-gold-main-20261201-080000.err.log"

        $script:current = Get-Item (Join-Path $log_dir "signal-service-gold-main-20261201-080000.err.log")
    }

    It "stays with the current file while it is the newest" {
        find_next $logs.signal "gold-main" $current | Should -BeNullOrEmpty
    }

    It "goes on with a newer file of the same process" {
        new_logs "signal-service-gold-main-20261201-090000.err.log"

        (find_next $logs.signal "gold-main" $current).Name | Should -Be "signal-service-gold-main-20261201-090000.err.log"
    }

    It "does not go on with a newer file of another process" {
        new_logs "signal-service-silver-main-20261201-090000.err.log"

        find_next $logs.signal "gold-main" $current | Should -BeNullOrEmpty
    }
}




Describe "follow_log" {
    BeforeEach {
        $script:log_dir = (New-Item "TestDrive:\logs" -ItemType directory -Force).FullName
        $script:log = "signal"

        Get-ChildItem $log_dir | Remove-Item
    }

    It "turns down -name for the supervisor log" {
        { follow_log $logs.supervisor "gold" } | Should -Throw "*does not apply*"
    }

    It "names the process when no log of it is found" {
        { follow_log $logs.signal "gold-main" } | Should -Throw "No signal log named gold-main found*"
    }
}
