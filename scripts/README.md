# Scripts

The PowerShell scripts in this folder check, run and build the system on one Windows machine. They
run the same checks as CI, compile the MQL5 programs of the MetaTrader 5 tools, and keep the signal
pipeline running. The signal pipeline consists of the trading desk and its signal sources: the
signal service and, optionally, the notification service. The scripts start, watch and stop these
programs but make no trading decisions, because the signal sources decide when to send a signal and
the trading desk turns each signal into an order. The [Algo Trading System](../README.md) README
describes each of these components.

## The scripts

The scripts fall into three groups by what they work on: the code, the running pipeline and the
MQL5 programs. For each group, a separate document describes the scripts in detail.

The first group checks the code, as described in [Testing and CI](../docs/testing.md):

- [`Test_Pipeline.ps1`](Test_Pipeline.ps1) runs the same checks as CI on the local machine and
  prints a summary of the results.
- [`Test_Scripts.ps1`](Test_Scripts.ps1) checks the format of every PowerShell file in the
  repository, and then checks and tests the scripts in this folder. [Formatting](#formatting) and
  [Testing the scripts](#testing-the-scripts) below describe these checks.
- [`Test_Docs.ps1`](Test_Docs.ps1) checks the Markdown documents of the repository. The Korean
  version of a document, `X.ko.md`, is kept next to its English version, `X.md`. The script checks
  that the two versions link to each other and to documents in their own language, and that they
  have the same headings, code blocks and table rows. It also checks that every relative link and
  anchor in a document points to a file or heading that exists. A document without a Korean version
  is only listed, unless `-require_pairs` is given.

The second group runs the signal pipeline, as described in [Operations](../docs/operations.md):

- [`Start_Pipeline.ps1`](Start_Pipeline.ps1) is the supervisor. It starts the trading desk and the
  signal sources that its `-sources` parameter names: the signal service by default, or the
  notification service, or both. With `-pipeline`, it starts instead every desk and signal source
  that a definition file lists, such as one desk for each symbol.
  [`pipeline.example.psd1`](pipeline.example.psd1) is an example of such a file. Whenever one of the
  processes exits, the supervisor starts it again, and it also restarts a signal source whose
  heartbeat file has stopped changing. When a trading desk reports through its health endpoint that
  it cannot trade, when a signal source is restarted for its heartbeat, or when a process keeps
  restarting, the supervisor shows a local alert as a Windows notification on the same machine.
- [`Register_Pipeline_Task.ps1`](Register_Pipeline_Task.ps1) registers a scheduled task that runs
  `Start_Pipeline.ps1` each time the user signs in, with the same `-sources` or `-pipeline` that the
  script is given, and with `-stall_seconds` when the script is given that as well. With
  `-unregister`, it removes the task again.
- [`Stop_Pipeline.ps1`](Stop_Pipeline.ps1) stops a pipeline that runs without a console of its own,
  such as one that the scheduled task started. It stops the task, the supervisor, the trading desk
  and the signal sources. It also stops a supervisor that runs in a PowerShell console, which closes
  that console.
- [`Watch_Logs.ps1`](Watch_Logs.ps1) follows the newest log of one part of the pipeline as the log
  is written: the signal service, the trading desk, the notification service or the supervisor.
  With `-name`, it follows the log of one process of a definition file.

The third group builds the MQL5 programs, as [Building](../mt5-tools/README.md#building) in the
MetaTrader 5 tools README describes:

- [`Build_MQL5.ps1`](Build_MQL5.ps1) compiles one MQL5 entry file from `mt5-tools` and copies the
  compiled program into a MetaTrader 5 terminal.
- [`Build_MQL5_Secondary.ps1`](Build_MQL5_Secondary.ps1) does the same for a second terminal.

## Running the scripts

The commands in this README and in the other documents run from the repository root. They also
work from any other folder, because each script finds the rest of the repository from its own
location.

Each script begins with a usage note that gives its purpose, its parameters with their defaults,
and an example. The note of `Build_MQL5_Secondary.ps1` is shorter, because that note describes the
script as `Build_MQL5.ps1` for the second terminal. PowerShell shows a usage note with `Get-Help`:

```powershell
Get-Help .\scripts\Start_Pipeline.ps1 -Full
```

Only the two build scripts need settings from outside the repository, the paths of MetaTrader 5.
No script contains these paths, because they differ from one machine to another. Instead, the
build scripts read them from three environment variables by default:

- `MT5_METAEDITOR_PATH` gives the path of MetaEditor, the compiler that comes with the terminal.
- `MT5_TERMINAL_DATA_PATH` gives the data folder of the terminal that `Build_MQL5.ps1` copies to.
- `MT5_SECONDARY_TERMINAL_DATA_PATH` gives the data folder of the second terminal, for
  `Build_MQL5_Secondary.ps1`.

Each build script also takes these paths as parameters, and a path given that way takes the place
of the matching environment variable. The other scripts need no such settings, because their
default paths, such as the virtual environments of the Python components and the `logs` folder,
are inside the repository. None of the scripts needs an account number or a password either: the
trading desk reads the account number from its own settings, and the MetaTrader 5 terminal keeps
the login.

## Formatting

Every `.ps1`, `.psd1` and `.psm1` file that git tracks in the repository follows the
`CodeFormattingAllman` preset of the `Invoke-Formatter` command, which comes with PSScriptAnalyzer.
Files outside this folder, such as [`format.ps1`](../mt5-tools/format.ps1) of the MetaTrader 5
tools, follow the preset too. In this preset, an opening brace stands on its own line, code is
indented by four spaces, and commands and parameters are written in their full casing, such as
`Get-ChildItem`.

`Test_Scripts.ps1` checks the format by comparing each file with the output of the preset, ignoring
line endings. When any file differs, the script lists the files that differ and exits with code 1.
With `-fix`, it formats those files instead of failing, and writes them as UTF-8 without a byte
order mark and with CRLF line endings:

```powershell
.\scripts\Test_Scripts.ps1 -fix
```

## Testing the scripts

After the format check, `Test_Scripts.ps1` checks the scripts in this folder in two more ways:
PSScriptAnalyzer reads the code and reports what breaks its rules, and Pester tests run the
functions of the supervisor, of the task registration, of the log viewer and of the document
check. `Test_Pipeline.ps1`
and CI both run `Test_Scripts.ps1` along with the tests of the other components, as
[Testing and CI](../docs/testing.md) describes.

PSScriptAnalyzer checks the scripts in this folder, including the tests, and reports every error
and warning. Two of the PSScriptAnalyzer rules do not fit these scripts, however, so
[`PSScriptAnalyzerSettings.psd1`](PSScriptAnalyzerSettings.psd1) turns them off and notes why.
`PSAvoidUsingWriteHost` warns about every call to `Write-Host`, but the scripts call it on purpose,
to print coloured status lines in the console. `PSReviewUnusedParameter` reports a script parameter
as unused when only a function inside the script reads it, so it would warn about parameters that
the scripts do use.

The Pester tests in [`tests`](tests) cover four of the scripts: the supervisor, the registration
of the scheduled task, the log viewer and the document check.

- The tests of `Start_Pipeline.ps1` check how the supervisor reacts when a process fails. The
  supervisor waits before it starts a failed process again, and the wait doubles after each quick
  failure. Once the process has stayed up, the wait returns to its first value. Repeated restarts
  raise one alert, and so does a desk that cannot trade; a second alert comes only after the
  restarts have settled or the desk's problem has changed. The tests also check how the supervisor
  keeps its logs: it removes old logs except those of running processes, and it renames
  `supervisor.log` once the file has grown too large. They check which processes the supervisor
  runs for the sources that `-sources` names, and which processes, names and arguments it builds
  from a definition file. They also check that each kind of problem in a definition file is
  reported before any process is stopped or started, that the supervisor stops only the processes
  whose command line ends with the arguments that it gave them, and that each desk keeps its own
  health state. Further tests check when a signal source counts as stuck by the age of its
  heartbeat file, that a definition file is refused when a signal service runs a strategy that its
  desk's strategy file does not list, and when the notification service is built before the start.
- The tests of `Register_Pipeline_Task.ps1` check the command line that the scheduled task runs. The
  script takes the same `-sources`, `-pipeline` and `-stall_seconds` parameters as the supervisor
  and passes them on, so the tests check the command line with the signal service alone, with both
  signal sources, with a definition file and with `-stall_seconds`. They also check that the script
  refuses any other source name, a definition file that does not exist, `-sources` together with
  `-pipeline`, and a `-stall_seconds` outside 60 to 86400, the same range as in the supervisor.
- The tests of `Watch_Logs.ps1` check which log file the script follows. It picks the file with the
  latest start time in its name, follows only the named process with `-name`, and goes on with a
  newer file of the same process after a restart.
- The tests of `Test_Docs.ps1` write small English and Korean documents to a temporary drive and
  check that the script reports each kind of problem: a missing version, a wrong language line,
  different headings, code blocks or table rows, a link to a missing file or heading, and a link to
  a document in the other language. They also check that the anchors follow the rules of GitHub,
  including the anchors of Korean headings.

None of these tests starts a process or registers a task. `Start_Pipeline.ps1` and `Watch_Logs.ps1`
enter an endless loop as soon as they run, so a test cannot run either script itself and reads only
the function definitions from the file. Mocks then replace the processes, the Windows notifications
and the request to the desk's health endpoint. In the same way, the tests of
`Register_Pipeline_Task.ps1` replace the Task Scheduler commands with mocks.

`Test_Scripts.ps1` needs the PSScriptAnalyzer and Pester 6 modules. The commands that install both
modules for the current user are in its usage note, at the top of the file.
