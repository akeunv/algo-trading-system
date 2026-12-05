# Pester tests for the task action that Register_Pipeline_Task.ps1 builds.
#
# The Task Scheduler commands are replaced with mocks, so no task is registered. The tests check
# the command line that the task would run.

BeforeAll {
    $script:register = Join-Path $PSScriptRoot "..\Register_Pipeline_Task.ps1"
    $script:supervisor = (Resolve-Path (Join-Path $PSScriptRoot "..\Start_Pipeline.ps1")).Path

    function mock_task
    {
        Mock new-scheduledtaskaction { "action" }
        Mock new-scheduledtasktrigger { "trigger" }
        Mock new-scheduledtaskprincipal { "principal" }
        Mock new-scheduledtasksettingsset { "settings" }
        Mock register-scheduledtask { } -RemoveParameterType Action, Trigger, Principal, Settings
        Mock write-host { }
    }

    function register_task([string[]] $sources)
    {
        mock_task

        if ($sources) { & $register -sources $sources } else { & $register }
    }
}




Describe "Register_Pipeline_Task" {
    It "runs the supervisor with the signal service by default" {
        register_task

        Should -Invoke new-scheduledtaskaction -ParameterFilter {
            $argument -eq "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -Command `"& '$supervisor' -sources 'signal-service'`""
        }
    }

    It "passes every chosen source as one list" {
        register_task "signal-service", "notification-service"

        Should -Invoke new-scheduledtaskaction -ParameterFilter {
            $argument -like "*-sources 'signal-service','notification-service'`""
        }
    }

    It "turns down a source it does not know" {
        { & $register -sources "webhook" } | Should -Throw
    }

    It "passes the full path of a definition file instead of the sources" {
        $definition = New-Item "TestDrive:\it's here\pipeline.psd1" -ItemType file -Force
        mock_task

        Push-Location (Split-Path $definition.FullName)

        try
        {
            & $register -pipeline ".\pipeline.psd1"
        }
        finally
        {
            Pop-Location
        }

        $quoted = $definition.FullName -replace "'", "''"

        Should -Invoke new-scheduledtaskaction -ParameterFilter {
            $argument -eq "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -Command `"& '$supervisor' -pipeline '$quoted'`""
        }
    }

    It "types restart_count as a whole number" {
        $tree = [System.Management.Automation.Language.Parser]::ParseFile($register, [ref] $null, [ref] $null)
        $parameter = $tree.ParamBlock.Parameters | Where-Object { $_.Name.VariablePath.UserPath -eq "restart_count" }

        $parameter.StaticType | Should -Be ([int])
    }

    It "turns down -pipeline together with -sources" {
        $definition = New-Item "TestDrive:\pipeline.psd1" -ItemType file -Force
        mock_task

        { & $register -pipeline $definition.FullName -sources "signal-service" } | Should -Throw "*together with -sources*"

        Should -Invoke register-scheduledtask -Times 0 -Exactly
    }

    It "turns down a definition file that does not exist" {
        mock_task

        { & $register -pipeline "TestDrive:\missing.psd1" } | Should -Throw "Pipeline definition not found*"

        Should -Invoke register-scheduledtask -Times 0 -Exactly
    }

    It "turns down a folder" {
        mock_task

        { & $register -pipeline (Get-PSDrive TestDrive).Root } | Should -Throw "Pipeline definition not found*"

        Should -Invoke register-scheduledtask -Times 0 -Exactly
    }

    It "passes stall_seconds <value> on after the sources" -ForEach @(
        @{ value = 60 }
        @{ value = 600 }
        @{ value = 86400 }
    ) {
        mock_task

        & $register -stall_seconds $value

        Should -Invoke new-scheduledtaskaction -ParameterFilter {
            $argument -eq "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -Command `"& '$supervisor' -sources 'signal-service' -stall_seconds $value`""
        }
    }

    It "passes stall_seconds on after a definition file" {
        $definition = New-Item "TestDrive:\pipeline.psd1" -ItemType file -Force
        mock_task

        & $register -pipeline $definition.FullName -stall_seconds 60

        Should -Invoke new-scheduledtaskaction -ParameterFilter {
            $argument.EndsWith("-pipeline '$($definition.FullName)' -stall_seconds 60`"")
        }
    }

    It "turns down stall_seconds <value>" -ForEach @(
        @{ value = 59 }
        @{ value = 86401 }
    ) {
        mock_task

        { & $register -stall_seconds $value } | Should -Throw "*stall_seconds*$value*"

        Should -Invoke register-scheduledtask -Times 0 -Exactly
    }

    It "takes the same range of stall_seconds as the supervisor" {
        $ranges = foreach ($file in $register, $supervisor)
        {
            $tree = [System.Management.Automation.Language.Parser]::ParseFile($file, [ref] $null, [ref] $null)
            $parameter = $tree.ParamBlock.Parameters | Where-Object { $_.Name.VariablePath.UserPath -eq "stall_seconds" }
            $range = $parameter.Attributes | Where-Object { $_.TypeName.Name -eq "ValidateRange" }
            "$($parameter.StaticType) $($range.PositionalArguments -join ',')"
        }

        $ranges[0] | Should -Be "int 60,86400"
        $ranges[1] | Should -Be $ranges[0]
    }

    It "keeps the positions of the parameters that came before stall_seconds" {
        $tree = [System.Management.Automation.Language.Parser]::ParseFile($register, [ref] $null, [ref] $null)
        $names = @($tree.ParamBlock.Parameters | ForEach-Object { $_.Name.VariablePath.UserPath })

        $names | Should -Be @("sources", "pipeline", "task_name", "restart_count", "stall_seconds", "unregister")
    }

    It "takes a path with brackets as it is" {
        $definition = New-Item -Path (Join-Path (Get-PSDrive TestDrive).Root "pipeline[1].psd1") -ItemType file -Force
        mock_task

        & $register -pipeline $definition.FullName

        Should -Invoke new-scheduledtaskaction -ParameterFilter {
            $argument.EndsWith("-pipeline '$($definition.FullName)'`"")
        }
    }
}
