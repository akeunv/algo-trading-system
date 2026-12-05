# Pester tests for how Stop_Pipeline.ps1 finds and stops the supervisors and the other processes.
#
# The script stops processes as soon as it runs, so the tests read only its function definitions,
# give the process list to the functions, and replace stopping a process with a mock. The functions
# of Start_Pipeline.ps1 that open and close the supervisor file are read too, to check that both
# scripts agree on the file.

BeforeAll {
    $scripts = Join-Path $PSScriptRoot ".."
    $script:stop_tree = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $scripts "Stop_Pipeline.ps1"), [ref] $null, [ref] $null)
    $script:start_tree = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $scripts "Start_Pipeline.ps1"), [ref] $null, [ref] $null)

    foreach ($function in $stop_tree.FindAll({ $args[0] -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $false))
    {
        . ([scriptblock]::Create($function.Extent.Text))
    }

    foreach ($function in $start_tree.FindAll({ $args[0] -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $args[0].Name -in @("open_supervisor_id", "close_supervisor_id") }, $false))
    {
        . ([scriptblock]::Create($function.Extent.Text))
    }

    $script:yes = { param($target, $action) $true }
    $script:no = { param($target, $action) $false }

    # Local times, as the process list gives them, an hour before now.
    $script:started = [datetime]::SpecifyKind((Get-Date).AddHours(-1), [System.DateTimeKind]::Local)


    function powershell_process($id, $name = "powershell.exe", $created = $started)
    {
        [pscustomobject]@{ ProcessId = $id; Name = $name; CreationDate = $created; CommandLine = "$name -NoProfile" }
    }


    function new_result
    {
        @{ found = 0; stopped = 0; seen = @(); left = @() }
    }


    function new_handle($id, $ends = $true)
    {
        # A process object whose wait ends in time or not.
        $handle = [pscustomobject]@{ Id = $id; Ends = $ends }
        $handle | Add-Member -MemberType ScriptMethod -Name WaitForExit -Value { param($milliseconds) $this.Ends }
        $handle
    }


    function assignment_of($tree, $name)
    {
        $tree.Find({ $args[0] -is [System.Management.Automation.Language.AssignmentStatementAst] -and $args[0].Left.Extent.Text -eq $name }, $false).Right.Extent.Text
    }
}




Describe "the supervisor file that both scripts use" {
    BeforeEach {
        $script:id_dir = Join-Path (Get-PSDrive TestDrive).Root "ids"
        $script:id_file = $null

        Remove-Item $id_dir -Recurse -ErrorAction silentlycontinue
        Mock write_log {}
    }

    AfterEach {
        close_supervisor_id
    }

    It "is in the same folder for both scripts" {
        $start_text = assignment_of $start_tree '$id_dir'
        $stop_text = assignment_of $stop_tree '$id_dir'
        $start_text | Should -Not -BeNullOrEmpty
        $stop_text | Should -Not -BeNullOrEmpty

        $start_dir = & ([scriptblock]::Create("param(`$PSScriptRoot) $start_text")) "C:\repo\scripts"
        $stop_dir = & ([scriptblock]::Create("param(`$root) $stop_text")) "C:\repo"

        [System.IO.Path]::GetFullPath($start_dir) | Should -Be "C:\repo\logs"
        [System.IO.Path]::GetFullPath($stop_dir) | Should -Be "C:\repo\logs"
    }

    It "is found open while the supervisor holds it, and gone after it is closed" {
        open_supervisor_id

        $files = @(read_supervisor_files $id_dir)

        $files.Count | Should -Be 1
        $files[0].id | Should -Be $PID
        $files[0].open | Should -BeTrue
        $files[0].written | Should -Be (Get-Item -LiteralPath $id_file.path).LastWriteTimeUtc

        close_supervisor_id

        @(read_supervisor_files $id_dir).Count | Should -Be 0
    }
}




Describe "test_open and read_supervisor_files" {
    BeforeEach {
        $script:id_dir = (New-Item "TestDrive:\ids" -ItemType directory -Force).FullName

        Get-ChildItem $id_dir | ForEach-Object { $_.Attributes = "Normal"; Remove-Item $_.FullName -Recurse }
    }

    It "sees a file that another stream holds open, and not a closed or missing one" {
        $open = Join-Path $id_dir "supervisor-11.pid"
        $closed = Join-Path $id_dir "supervisor-12.pid"
        New-Item $closed -ItemType file | Out-Null
        $stream = [System.IO.File]::Open($open, [System.IO.FileMode]::Create, [System.IO.FileAccess]::Write, [System.IO.FileShare]::Read)

        try
        {
            test_open $open | Should -BeTrue
            test_open $closed | Should -BeFalse
            test_open (Join-Path $id_dir "supervisor-13.pid") | Should -BeFalse
            test_open (Join-Path $id_dir "missing\supervisor-14.pid") | Should -BeFalse
        }
        finally
        {
            $stream.Dispose()
        }
    }

    It "sees a file that another stream holds open only for reading as open too" {
        $path = Join-Path $id_dir "supervisor-11.pid"
        New-Item $path -ItemType file | Out-Null
        $stream = [System.IO.File]::Open($path, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::Read)

        try
        {
            test_open $path | Should -BeTrue
        }
        finally
        {
            $stream.Dispose()
        }
    }

    It "sees a closed read-only file as closed" {
        $path = Join-Path $id_dir "supervisor-11.pid"
        (New-Item $path -ItemType file).Attributes = "ReadOnly"

        test_open $path | Should -BeFalse
    }

    It "cannot tell when opening fails for another reason" {
        # A folder cannot be opened as a file, and the error is not a sharing violation.
        $folder = (New-Item (Join-Path $id_dir "supervisor-11.pid") -ItemType directory).FullName

        $null -eq (test_open $folder) | Should -BeTrue
    }

    It "reads the process ID and the write time from each file name and leaves other names" {
        "supervisor-11.pid", "supervisor-12.pid", "supervisor.pid", "supervisor-x.pid", "supervisor-13.pid.bak" |
            ForEach-Object { New-Item (Join-Path $id_dir $_) -ItemType file | Out-Null }
        $stream = [System.IO.File]::Open((Join-Path $id_dir "supervisor-11.pid"), [System.IO.FileMode]::Open, [System.IO.FileAccess]::Write, [System.IO.FileShare]::Read)

        try
        {
            $files = @(read_supervisor_files $id_dir | Sort-Object { $_.id })
        }
        finally
        {
            $stream.Dispose()
        }

        $files.Count | Should -Be 2
        $files[0].id | Should -Be 11
        $files[0].open | Should -BeTrue
        $files[1].id | Should -Be 12
        $files[1].open | Should -BeFalse
        $files[1].path | Should -Be (Join-Path $id_dir "supervisor-12.pid")
        $files[1].written | Should -Be (Get-Item (Join-Path $id_dir "supervisor-12.pid")).LastWriteTimeUtc
    }

    It "reads nothing from a folder that does not exist" {
        @(read_supervisor_files (Join-Path $id_dir "missing")).Count | Should -Be 0
    }
}




Describe "stop_supervisors" {
    BeforeEach {
        $script:id_dir = (New-Item "TestDrive:\ids" -ItemType directory -Force).FullName
        $script:running = @()
        $script:ends = $true
        $script:wait_seconds = 10

        Get-ChildItem $id_dir | Remove-Item
        Mock Stop-Process {}
        Mock Get-Process { new_handle $Id $script:ends }
        Mock Write-Host {}
        Mock Write-Warning {}
        Mock Write-Verbose {}
        Mock test_running { $script:running -contains $id }


        function script:new_file($id, $open = $true, $written = (Get-Date).ToUniversalTime())
        {
            $path = Join-Path $id_dir "supervisor-$id.pid"
            New-Item $path -ItemType file | Out-Null
            @{ id = $id; path = $path; written = $written; open = $open }
        }
    }

    It "stops the supervisor of an open file and removes the file" {
        $file = new_file 4242
        $result = new_result

        stop_supervisors @($file) @((powershell_process 4241), (powershell_process 4242)) $yes $result

        Should -Invoke Stop-Process -Times 1 -Exactly
        Should -Invoke Stop-Process -Times 1 -Exactly -ParameterFilter { $Id -eq 4242 }
        Should -Invoke Write-Host -Times 1 -Exactly -ParameterFilter { $Object -eq "Stopped supervisor (pid 4242)" }
        $result.found | Should -Be 1
        $result.stopped | Should -Be 1
        $result.seen | Should -Be @(4242)
        $result.left.Count | Should -Be 0
        Test-Path -LiteralPath $file.path | Should -BeFalse
    }

    It "stops every supervisor whose file is open, in PowerShell of any case or in pwsh" {
        $files = @((new_file 4242), (new_file 4243))
        $result = new_result

        stop_supervisors $files @((powershell_process 4242 "PowerShell.exe"), (powershell_process 4243 "pwsh.exe")) $yes $result

        Should -Invoke Stop-Process -Times 2 -Exactly
        $result.stopped | Should -Be 2
    }

    It "removes a closed file without stopping anything" {
        $file = new_file 4242 $false
        $result = new_result

        stop_supervisors @($file) @(powershell_process 4242) $yes $result

        Should -Invoke Stop-Process -Times 0 -Exactly
        $result.found | Should -Be 0
        Test-Path -LiteralPath $file.path | Should -BeFalse
    }

    It "keeps a closed file in a preview" {
        $file = new_file 4242 $false

        stop_supervisors @($file) @(powershell_process 4242) $yes (new_result) -preview

        Test-Path -LiteralPath $file.path | Should -BeTrue
    }

    It "leaves a supervisor running and counts it as left when it cannot tell whether the file is open" {
        $file = new_file 4242 $null
        $result = new_result

        stop_supervisors @($file) @(powershell_process 4242) $yes $result

        Should -Invoke Stop-Process -Times 0 -Exactly
        Should -Invoke Write-Warning -Times 1 -Exactly -ParameterFilter { $Message -like "Could not tell whether the supervisor (pid 4242)*left running*" }
        $result.found | Should -Be 1
        $result.seen | Should -Be @(4242)
        $result.left | Should -Be @(4242)
        Test-Path -LiteralPath $file.path | Should -BeTrue
    }

    It "leaves a supervisor of a file it cannot tell about to the search by command line when that finds it" {
        $file = new_file 4242 $null
        $result = new_result
        $process = powershell_process 4242
        $process.CommandLine = "powershell.exe -File C:\repo\scripts\Start_Pipeline.ps1"

        stop_supervisors @($file) @($process) $yes $result

        Should -Invoke Stop-Process -Times 0 -Exactly
        Should -Invoke Write-Warning -Times 0 -Exactly
        $result.found | Should -Be 0
        $result.seen.Count | Should -Be 0
        $result.left.Count | Should -Be 0
    }

    It "leaves a file it cannot tell about when no supervisor has its ID" {
        $file = new_file 4242 $null
        $result = new_result

        stop_supervisors @($file) @() $yes $result

        Should -Invoke Write-Warning -Times 0 -Exactly
        $result.found | Should -Be 0
        Test-Path -LiteralPath $file.path | Should -BeTrue
    }

    It "<expected> a process <case>" -ForEach @(
        @{ case = "created when the file was written"; offset = 0; dated = $true; expected = "stops" },
        @{ case = "created after the file was written, which only took the ID"; offset = 1; dated = $true; expected = "leaves" },
        @{ case = "without a creation date"; offset = 0; dated = $false; expected = "leaves" }
    ) {
        $file = new_file 4242 $true $started.ToUniversalTime()
        $created = if ($dated) { $started.AddSeconds($offset) } else { $null }
        $result = new_result

        stop_supervisors @($file) @(powershell_process 4242 "powershell.exe" $created) $yes $result

        Should -Invoke Stop-Process -Times ([int]($expected -eq "stops")) -Exactly
        $result.found | Should -Be ([int]($expected -eq "stops"))
    }

    It "notes an open file without a supervisor only in the verbose output" {
        $file = new_file 4242
        $result = new_result

        stop_supervisors @($file) @() $yes $result

        Should -Invoke Write-Verbose -Times 1 -Exactly -ParameterFilter { $Message -like "*held open, but no supervisor with process ID 4242*" }
        Should -Invoke Write-Warning -Times 0 -Exactly
        Test-Path -LiteralPath $file.path | Should -BeTrue
    }

    It "leaves a supervisor in another host running with a warning" {
        $file = new_file 4242
        $result = new_result

        stop_supervisors @($file) @(powershell_process 4242 "powershell_ise.exe") $yes $result

        Should -Invoke Stop-Process -Times 0 -Exactly
        Should -Invoke Write-Warning -Times 1 -Exactly -ParameterFilter { $Message -like "*pid 4242*powershell_ise.exe*Ctrl+C*" }
        $result.found | Should -Be 1
        $result.stopped | Should -Be 0
        $result.seen | Should -Be @(4242)
        $result.left | Should -Be @(4242)
        Test-Path -LiteralPath $file.path | Should -BeTrue
    }

    It "reports a supervisor that could not be stopped and keeps its file" {
        $file = new_file 4242
        $result = new_result
        $script:running = @(4242)
        Mock Stop-Process { throw "Access is denied" }

        stop_supervisors @($file) @(powershell_process 4242) $yes $result

        Should -Invoke Write-Warning -Times 1 -Exactly -ParameterFilter { $Message -like "Could not stop the supervisor (pid 4242)*Access is denied*" }
        Should -Invoke Write-Host -Times 0 -Exactly
        $result.stopped | Should -Be 0
        $result.seen | Should -Be @(4242)
        $result.left | Should -Be @(4242)
        Test-Path -LiteralPath $file.path | Should -BeTrue
    }

    It "counts a supervisor that ended before it could be stopped and removes its file" {
        $file = new_file 4242
        $result = new_result
        Mock Stop-Process { throw "Cannot find a process with the process identifier 4242" }

        stop_supervisors @($file) @(powershell_process 4242) $yes $result

        Should -Invoke Write-Warning -Times 0 -Exactly
        Should -Invoke Write-Host -Times 1 -Exactly -ParameterFilter { $Object -eq "Stopped supervisor (pid 4242)" }
        $result.stopped | Should -Be 1
        $result.seen | Should -Be @(4242)
        $result.left.Count | Should -Be 0
        Test-Path -LiteralPath $file.path | Should -BeFalse
    }

    It "counts a supervisor whose process is gone before the stop" {
        $file = new_file 4242
        $result = new_result
        Mock Get-Process {}

        stop_supervisors @($file) @(powershell_process 4242) $yes $result

        Should -Invoke Stop-Process -Times 0 -Exactly
        $result.stopped | Should -Be 1
        Test-Path -LiteralPath $file.path | Should -BeFalse
    }

    It "reports a supervisor that has not ended within the wait and keeps its file" {
        $file = new_file 4242
        $result = new_result
        $script:ends = $false

        stop_supervisors @($file) @(powershell_process 4242) $yes $result

        Should -Invoke Write-Warning -Times 1 -Exactly -ParameterFilter { $Message -like "*pid 4242*not ended within 10 seconds*" }
        Should -Invoke Write-Host -Times 0 -Exactly
        $result.stopped | Should -Be 0
        $result.left | Should -Be @(4242)
        Test-Path -LiteralPath $file.path | Should -BeTrue
    }

    It "counts a supervisor whose stop is declined as left, but not in a preview" {
        $file = new_file 4242
        $declined = new_result
        $previewed = new_result

        stop_supervisors @($file) @(powershell_process 4242) $no $declined
        stop_supervisors @($file) @(powershell_process 4242) $no $previewed -preview

        Should -Invoke Stop-Process -Times 0 -Exactly
        $declined.found | Should -Be 1
        $declined.seen | Should -Be @(4242)
        $declined.left | Should -Be @(4242)
        $previewed.seen | Should -Be @(4242)
        $previewed.left.Count | Should -Be 0
        Test-Path -LiteralPath $file.path | Should -BeTrue
    }

    It "skips an open file of this script itself" {
        $file = new_file $PID
        $result = new_result

        stop_supervisors @($file) @(powershell_process $PID) $yes $result

        Should -Invoke Stop-Process -Times 0 -Exactly
        $result.found | Should -Be 0
        Test-Path -LiteralPath $file.path | Should -BeTrue
    }

    It "goes on with the next file after a problem with one" {
        $files = @((new_file 4242), (new_file 4243))
        $result = new_result
        Mock Write-Host { if ($Object -like "*4242*") { throw "The console is gone" } }

        stop_supervisors $files @((powershell_process 4242), (powershell_process 4243)) $yes $result

        Should -Invoke Write-Warning -Times 1 -Exactly -ParameterFilter { $Message -like "Could not handle*supervisor-4242.pid*The console is gone*" }
        Should -Invoke Stop-Process -Times 1 -Exactly -ParameterFilter { $Id -eq 4243 }
        $result.found | Should -Be 2
        $result.stopped | Should -Be 1
        $result.seen | Should -Be @(4242, 4243)
    }

    It "counts a supervisor that is still running after a problem as left" {
        $file = new_file 4242
        $result = new_result
        $script:running = @(4242)
        $stopped_pipeline = { param($target, $action) throw "The pipeline has been stopped" }

        stop_supervisors @($file) @(powershell_process 4242) $stopped_pipeline $result

        Should -Invoke Write-Warning -Times 1 -Exactly -ParameterFilter { $Message -like "Could not handle*The pipeline has been stopped*" }
        Should -Invoke Stop-Process -Times 0 -Exactly
        $result.seen | Should -Be @(4242)
        $result.left | Should -Be @(4242)
    }
}




Describe "test_running and wait_ended" {
    BeforeEach {
        $script:wait_seconds = 10
        $script:sleeps = 0

        # A deadline that never ends the loop would otherwise spin for ever.
        Mock Start-Sleep { $script:sleeps++; if ($script:sleeps -gt 100) { throw "The wait did not end" } }
    }

    It "test_running is <expected> for <case>" -ForEach @(
        @{ case = "no process"; process = $null; expected = $false },
        @{ case = "a process that is still listed but has ended"; process = [pscustomobject]@{ HasExited = $true }; expected = $false },
        @{ case = "a running process"; process = [pscustomobject]@{ HasExited = $false }; expected = $true }
    ) {
        Mock Get-Process { $process }

        test_running 4242 | Should -Be $expected
    }

    It "test_running counts a process that does not tell whether it has ended as running" {
        $process = [pscustomobject]@{}
        $process | Add-Member -MemberType ScriptProperty -Name HasExited -Value { throw "Access is denied" }
        Mock Get-Process { $process }

        test_running 4242 | Should -BeTrue
    }

    It "wait_ended answers with the wait of the process object: <ends>" -ForEach @(
        @{ ends = $true },
        @{ ends = $false }
    ) {
        Mock test_running { throw "The ID must not be asked" }

        wait_ended (new_handle 4242 $ends) | Should -Be $ends
    }

    It "wait_ended checks the ID until the process has ended when the object does not allow waiting" {
        $handle = [pscustomobject]@{ Id = 4242 }
        $handle | Add-Member -MemberType ScriptMethod -Name WaitForExit -Value { param($milliseconds) throw "Access is denied" }
        $script:checks = 0
        Mock test_running { $script:checks++; $script:checks -lt 3 }

        wait_ended $handle | Should -BeTrue

        Should -Invoke Start-Sleep -Times 2 -Exactly
    }

    It "wait_ended waits on a real process object" {
        $script:wait_seconds = 0
        Mock test_running { throw "The ID must not be asked" }

        wait_ended (Get-Process -Id $PID) | Should -BeFalse
    }

    It "wait_ended gives up on the ID after the wait" {
        $script:wait_seconds = 0
        $handle = [pscustomobject]@{ Id = 4242 }
        $handle | Add-Member -MemberType ScriptMethod -Name WaitForExit -Value { param($milliseconds) throw "Access is denied" }
        Mock test_running { $true }

        wait_ended $handle | Should -BeFalse
    }
}




Describe "stop_targets" {
    BeforeEach {
        Mock Stop-Process {}
        Mock Write-Host {}

        $script:targets = @(
            @{ label = "supervisor"; name = "p*sh*.exe"; pattern = "*Start_Pipeline.ps1*" },
            @{ label = "trading desk"; name = "python.exe"; pattern = "*C:\repo\trading-desk\*-m trading_desk*" }
        )
        $script:processes = @(
            [pscustomobject]@{ ProcessId = 4242; Name = "powershell.exe"; CommandLine = "powershell.exe -File C:\repo\scripts\Start_Pipeline.ps1" },
            [pscustomobject]@{ ProcessId = 4250; Name = "python.exe"; CommandLine = "`"C:\repo\trading-desk\.venv\Scripts\python.exe`" -m trading_desk" },
            [pscustomobject]@{ ProcessId = 4251; Name = "python.exe"; CommandLine = "`"C:\other\python.exe`" -m trading_desk" },
            [pscustomobject]@{ ProcessId = $PID; Name = "powershell.exe"; CommandLine = "powershell.exe -File Start_Pipeline.ps1 -WhatIf" }
        )
    }

    It "stops each matching process but not this script" {
        $result = new_result

        stop_targets $targets $processes @() $yes $result

        Should -Invoke Stop-Process -Times 2 -Exactly
        Should -Invoke Stop-Process -Times 1 -Exactly -ParameterFilter { $Id -eq 4242 }
        Should -Invoke Stop-Process -Times 1 -Exactly -ParameterFilter { $Id -eq 4250 }
        $result.found | Should -Be 2
        $result.stopped | Should -Be 2
    }

    It "skips a supervisor that its file already handled" {
        $result = new_result

        stop_targets $targets $processes @(4242) $yes $result

        Should -Invoke Stop-Process -Times 1 -Exactly
        Should -Invoke Stop-Process -Times 0 -Exactly -ParameterFilter { $Id -eq 4242 }
        $result.found | Should -Be 1
    }

    It "counts but stops nothing when the stop is not confirmed" {
        $result = new_result

        stop_targets $targets $processes @() $no $result

        Should -Invoke Stop-Process -Times 0 -Exactly
        $result.found | Should -Be 2
        $result.stopped | Should -Be 0
    }
}




Describe "stop_processes" {
    BeforeEach {
        $script:id_dir = (New-Item "TestDrive:\ids" -ItemType directory -Force).FullName

        Get-ChildItem $id_dir | Remove-Item
        Mock Write-Host {}
        Mock Write-Warning {}
    }

    It "stops a supervisor in a console by its file before the desk, and the supervisor only once" {
        # The supervisor's command line has no Start_Pipeline.ps1, and a second supervisor of the
        # scheduled task has both its file and its command line.
        # A third file was left by a supervisor that has ended.
        $console = Join-Path $id_dir "supervisor-4242.pid"
        $task = Join-Path $id_dir "supervisor-4243.pid"
        $stale = (New-Item (Join-Path $id_dir "supervisor-4999.pid") -ItemType file).FullName
        $streams = @($console, $task | ForEach-Object { [System.IO.File]::Open($_, [System.IO.FileMode]::Create, [System.IO.FileAccess]::Write, [System.IO.FileShare]::Read) })
        $targets = @(
            @{ label = "supervisor"; name = "p*sh*.exe"; pattern = "*Start_Pipeline.ps1*" },
            @{ label = "trading desk"; name = "python.exe"; pattern = "*C:\repo\trading-desk\*-m trading_desk*" }
        )
        $script:order = @()
        Mock Get-CimInstance {
            [pscustomobject]@{ ProcessId = 4242; Name = "powershell.exe"; CreationDate = $started; CommandLine = "powershell.exe -NoProfile" },
            [pscustomobject]@{ ProcessId = 4243; Name = "powershell.exe"; CreationDate = $started; CommandLine = "powershell.exe -File C:\repo\scripts\Start_Pipeline.ps1" },
            [pscustomobject]@{ ProcessId = 4250; Name = "python.exe"; CreationDate = $started; CommandLine = "`"C:\repo\trading-desk\.venv\Scripts\python.exe`" -m trading_desk" }
        }
        Mock Get-Process { new_handle $Id }
        Mock Stop-Process { $script:order += $Id }

        try
        {
            $result = stop_processes $id_dir $targets $yes
        }
        finally
        {
            $streams | ForEach-Object { $_.Dispose() }
        }

        $result | Should -BeOfType [hashtable]
        $order | Should -Be @(4242, 4243, 4250)
        $result.found | Should -Be 3
        $result.stopped | Should -Be 3
        $result.left.Count | Should -Be 0
        Test-Path -LiteralPath $stale | Should -BeFalse
    }

    It "stops a supervisor found by its command line when its file cannot be told about" {
        # A folder with the file's name cannot be opened as a file, so test_open cannot tell.
        New-Item (Join-Path $id_dir "supervisor-4242.pid") -ItemType directory | Out-Null
        $targets = @(@{ label = "supervisor"; name = "p*sh*.exe"; pattern = "*Start_Pipeline.ps1*" })
        Mock Get-CimInstance {
            [pscustomobject]@{ ProcessId = 4242; Name = "powershell.exe"; CreationDate = $started; CommandLine = "powershell.exe -File C:\repo\scripts\Start_Pipeline.ps1" }
        }
        Mock Stop-Process {}

        $result = stop_processes $id_dir $targets $yes

        Should -Invoke Stop-Process -Times 1 -Exactly -ParameterFilter { $Id -eq 4242 }
        $result.found | Should -Be 1
        $result.left.Count | Should -Be 0
    }

    It "stops and removes nothing in a preview, and shows the supervisor once" {
        $console = Join-Path $id_dir "supervisor-4242.pid"
        $stale = (New-Item (Join-Path $id_dir "supervisor-4999.pid") -ItemType file).FullName
        $stream = [System.IO.File]::Open($console, [System.IO.FileMode]::Create, [System.IO.FileAccess]::Write, [System.IO.FileShare]::Read)
        $targets = @(@{ label = "supervisor"; name = "p*sh*.exe"; pattern = "*Start_Pipeline.ps1*" })
        $script:asked = @()
        $preview_should = { param($target, $action) $script:asked += $target; $false }
        Mock Get-CimInstance {
            [pscustomobject]@{ ProcessId = 4242; Name = "powershell.exe"; CreationDate = $started; CommandLine = "powershell.exe -File C:\repo\scripts\Start_Pipeline.ps1" }
        }
        Mock Stop-Process {}

        try
        {
            $result = stop_processes $id_dir $targets $preview_should -preview
        }
        finally
        {
            $stream.Dispose()
        }

        Should -Invoke Stop-Process -Times 0 -Exactly
        $asked | Should -Be @("supervisor (pid 4242)")
        $result.found | Should -Be 1
        $result.left.Count | Should -Be 0
        Test-Path -LiteralPath $stale | Should -BeTrue
    }

    It "still stops the other processes when the supervisor files cannot be read" {
        Mock Get-CimInstance { [pscustomobject]@{ ProcessId = 4250; Name = "python.exe"; CommandLine = "C:\repo\trading-desk\python.exe -m trading_desk" } }
        Mock Stop-Process {}
        Mock read_supervisor_files { throw "The device is not ready" }

        $result = stop_processes $id_dir @(@{ label = "trading desk"; name = "python.exe"; pattern = "*trading-desk*" }) $yes

        Should -Invoke Write-Warning -Times 1 -Exactly -ParameterFilter { $Message -like "Could not check the supervisor files in*The device is not ready*" }
        Should -Invoke Stop-Process -Times 1 -Exactly -ParameterFilter { $Id -eq 4250 }
        $result.stopped | Should -Be 1
    }
}




Describe "report_result" {
    BeforeEach {
        Mock Write-Host {}
        Mock Write-Warning {}
        Mock write_log {}
    }

    It "says when there is nothing to stop" {
        report_result 0 0 @()

        Should -Invoke Write-Host -Times 1 -Exactly -ParameterFilter { $Object -eq "Nothing to stop" }
        Should -Invoke write_log -Times 0 -Exactly
    }

    It "logs a stop" {
        report_result 3 3 @()

        Should -Invoke write_log -Times 1 -Exactly -ParameterFilter { $message -eq "Pipeline stopped by Stop_Pipeline.ps1" }
        Should -Invoke Write-Warning -Times 0 -Exactly
    }

    It "warns about a supervisor that is still running and says so in the log" {
        report_result 3 2 @(4242, 4243)

        Should -Invoke Write-Warning -Times 1 -Exactly -ParameterFilter { $Message -like "A supervisor is still running (pid 4242, pid 4243) and will start the stopped processes again*" }
        Should -Invoke write_log -Times 1 -Exactly -ParameterFilter { $message -eq "Pipeline stopped by Stop_Pipeline.ps1, but the supervisor (pid 4242, pid 4243) is still running" }
    }

    It "warns but does not log when nothing was stopped" {
        report_result 1 0 @(4242)

        Should -Invoke Write-Warning -Times 1 -Exactly
        Should -Invoke write_log -Times 0 -Exactly
    }

    It "does not log when something was found but nothing was stopped" {
        report_result 2 0 @()

        Should -Invoke write_log -Times 0 -Exactly
        Should -Invoke Write-Host -Times 0 -Exactly
    }

    It "does not warn in a preview, in which no supervisor will start anything again" {
        report_result -found 2 -stopped 0 -left @(4242) -preview

        Should -Invoke Write-Warning -Times 0 -Exactly
        Should -Invoke write_log -Times 0 -Exactly
    }

    It "is given the counts by name at the end of the script" {
        $call = $stop_tree.EndBlock.Statements | Where-Object { $_.Extent.Text -like "report_result*" }

        $call.Extent.Text | Should -Be 'report_result -found ($found + $result.found) -stopped ($stopped + $result.stopped) -left $result.left -preview:$WhatIfPreference'
    }
}
