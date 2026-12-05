# Testing and CI

English | [한국어](testing.ko.md)

This document shows how to run the checks of the repository on your machine before you push, and how
to fix a check that fails. The script `Test_Pipeline.ps1` runs every check that CI runs, so a
failure usually shows up on your machine before it shows up in CI.

The MQL5 programs of the MetaTrader 5 tools are the exception. CI and `Test_Pipeline.ps1` check only
their format, and you test them in the MetaTrader 5 terminal, as
[What runs outside CI](#what-runs-outside-ci) describes. The other tests need neither the terminal
nor a connection to a market data source. They do not read or change the orders and positions of a
broker account, so running them on a PC where a terminal is connected to a live account does not
affect that account.

## Quick start

If this is your first run, first finish the three steps in [Setting up](#setting-up). Then, before
each push, run this command from the repository root, in a PowerShell window:

```powershell
.\scripts\Test_Pipeline.ps1
```

When every check passes, the script ends with the line `All checks passed`. When a check fails, it
ends with a line such as `1 check(s) failed`. [Reading the output](#reading-the-output) shows how to
find the cause.

## What the checks look for

The table below gives the kinds of checks, what each kind finds, and the tools that run it. This
document uses the names in the first column as the names of the checks.

| Kind | What it finds | Tool |
|---|---|---|
| Format check | Lines whose indentation, line breaks or alignment differ from the format of the repository. The check changes no file | ruff format (Python), dotnet format (notification service), clang-format (MQL5), Invoke-Formatter (PowerShell) |
| Lint | Code that often leads to bugs, such as an unused import, and code that breaks the style rules | ruff check (Python), PSScriptAnalyzer (PowerShell), Pine lint (Pine scripts) |
| Type check | Values and calls whose types do not match | mypy (Python) |
| Build | Compiler errors | dotnet build (notification service) |
| Tests | Behaviour that differs from what the tests expect | pytest (Python), dotnet test (notification service), Pester (PowerShell) |
| Coverage | Tests that run fewer than 90% of the lines of the application code | pytest and dotnet test |
| Document check | English and Korean versions of a document that do not match, and links that point to nothing | `Test_Docs.ps1` |
| Secret scan | Keys, passwords and tokens in any commit | gitleaks |

The format check keeps one format in the whole repository, so that each change shows only the lines
that really changed. The Pine lint is a script of this repository, `pine/pine_lint.py`. It checks
that the Pine scripts follow the style of the repository, such as the line length, the alignment of
columns, no comments, and the names of files and inputs. Pine has no format check of its own, so the
Pine lint also checks the format. TradingView compiles Pine only in its own editor, so check for
compile errors in the Pine Editor of TradingView.

## Setting up

Set up your machine once, in the three steps below. If you work on one component only, install only
the tools that its checks use.

### 1. Install the tools

The table below gives each tool, the checks that use it, the version that CI installs, and where to
get it:

| Tool | Checks that use it | Version in CI | Where to get it |
|---|---|---|---|
| Python 3.11 or newer | The signal service, the trading desk, the analytics and the Pine lint | 3.11 and 3.14 | [python.org](https://www.python.org/downloads/) |
| .NET 10 SDK | The notification service | 10.0.x | [dotnet.microsoft.com](https://dotnet.microsoft.com/download) |
| clang-format 23 | The format of the MQL5 sources | 23.1.5 | `pip install clang-format==23.1.5` |
| gitleaks | The secret scan | 8.30.1 | [gitleaks releases](https://github.com/gitleaks/gitleaks/releases) |
| PSScriptAnalyzer and Pester 6 | The format, lint and tests of the PowerShell scripts | 1.25.0 and 6.2.0 | Step 2 below |
| git | The file lists of the format and document checks, and the secret scan | Any | [git-scm.com](https://git-scm.com/downloads) |

Pay attention to these points when you install them:

- clang-format, where: run `pip install` with the `python` on the `PATH`, with no virtual
  environment active. pip then puts clang-format in a folder on the `PATH`.
- clang-format, version: the major version must be 23, the version in the CI workflow file `ci.yml`.
  Another major version can format the same code differently, and the format check then fails on
  MQL5 files that you did not change.
- gitleaks: unpack the release archive, and add the folder that holds `gitleaks.exe` to the `PATH`.
- Python: the `python` on the `PATH` must be 3.11 or newer, because the next steps create the
  virtual environments with it.

`Test_Pipeline.ps1` runs these tools from the `PATH`. So when you have installed them, open a new
PowerShell window and check that each one runs:

```powershell
python --version
dotnet --version
clang-format --version
gitleaks version
```

### 2. Install the PowerShell modules

Run these two commands in a Windows PowerShell window, not in PowerShell 7. `Test_Pipeline.ps1` runs
the PowerShell checks in Windows PowerShell 5.1, which does not find modules that were installed
from PowerShell 7:

```powershell
Install-Module PSScriptAnalyzer -RequiredVersion 1.25.0 -Scope CurrentUser
Install-Module Pester -RequiredVersion 6.2.0 -Scope CurrentUser -SkipPublisherCheck
```

### 3. Create the Python environments

The four Python components are the signal service, the trading desk, the analytics and the Pine
lint. Each one runs its checks in its own virtual environment, in a `.venv` folder inside its
folder. Run each block below from the repository root, in a PowerShell window. Each block creates
the environment of one component and returns to the repository root.

The signal service:

```powershell
Push-Location signal-pipeline\signal-service
python -m venv .venv
.venv\Scripts\pip install -e ".[dev,bybit]"
Pop-Location
```

The trading desk:

```powershell
Push-Location signal-pipeline\trading-desk
python -m venv .venv
.venv\Scripts\pip install -e ".[dev]"
Pop-Location
```

The analytics:

```powershell
Push-Location signal-pipeline\analytics
python -m venv .venv
.venv\Scripts\pip install -e ".[dev]"
Pop-Location
```

The Pine lint:

```powershell
Push-Location pine
python -m venv .venv
.venv\Scripts\pip install -e ".[dev]"
Pop-Location
```

The `dev` extra of each component is an optional group of packages that holds pytest, ruff and mypy.
The signal service also needs the `bybit` extra, because mypy checks its Bybit code.

## Reading the output

`Test_Pipeline.ps1` runs every check, even after one fails, so one run shows every failure. Before
each check, it prints a line with the component and the check, such as
`[analytics] pytest -q --cov`. The output of the check follows that line.

At the end, the script prints a table with the result of each check. For example, when a test of the
analytics fails, the rows of the analytics look like this:

```text
Component Check                 Result
--------- -----                 ------
analytics ruff check .          pass
analytics ruff format --check . pass
analytics mypy                  pass
analytics pytest -q --cov       FAIL
```

To find the cause of a failed check:

1. Note the `Component` and `Check` of the `FAIL` row.
2. Above the table, find the line with the same component and check, here
   `[analytics] pytest -q --cov`, and read the output under it.
3. If the output shows one of the messages in
   [When the setup is not complete](#when-the-setup-is-not-complete), fix the setup as that list
   describes.
4. Otherwise, find the same `Component` and `Check` in the table of
   [Fixing a failed check](#fixing-a-failed-check), and read the subsection that it names.

## Running part of the checks

`Test_Pipeline.ps1` always runs every check. While you fix a failure, run only the checks of the
component that you change, from the folder of that component, as the subsections below show.

### The Python components

In the folder of a Python component, these four commands run its checks, one kind of check each. The
folders are `signal-pipeline\signal-service`, `signal-pipeline\trading-desk`,
`signal-pipeline\analytics` and `pine`:

```powershell
.venv\Scripts\python -m ruff check .            # lint
.venv\Scripts\python -m ruff format --check .   # format check; ruff format . formats the files
.venv\Scripts\python -m mypy                    # type check of the application code
.venv\Scripts\python -m pytest --cov            # tests and coverage
```

Keep `--cov`. Without it, pytest does not measure the coverage, so the tests can pass on your
machine and still fail in CI. The output of `Test_Pipeline.ps1` names this check `pytest -q --cov`.
The `-q` there only makes the output of pytest shorter, so the check is the same with or without it.

In the `pine` folder, also run the Pine lint:

```powershell
.venv\Scripts\python pine_lint.py   # Pine lint
```

### The notification service

In the `signal-pipeline\notification-service` folder, run these two commands:

```powershell
dotnet format NotificationService.slnx --verify-no-changes      # format check
dotnet test NotificationService.slnx -p:CollectCoverage=true    # build, tests and coverage
```

The format check checks that the C# code follows the Microsoft C# conventions in `.editorconfig`,
and `dotnet format NotificationService.slnx` formats the files. The second command fails when a test
fails or when the tests run fewer than 90% of the lines. The tests cover how the service reads a
signal from a notification, which notifications it lets through, the requests that it sends to the
desk, its settings and its log format.
[Tests in the notification service README](../signal-pipeline/notification-service/README.md#tests)
describes each test class.

### The MQL5 sources

In the `mt5-tools` folder, this command runs the format check of the MQL5 sources in the same way as
CI:

```powershell
clang-format --dry-run --Werror (git ls-files "*.mq5" "*.mqh" "*.h" "*.hpp" "*.c" "*.cpp")
```

### The PowerShell scripts and the documents

From the repository root, run these two scripts in a Windows PowerShell window:

```powershell
.\scripts\Test_Scripts.ps1  # format check, PSScriptAnalyzer lint and Pester tests
.\scripts\Test_Docs.ps1     # document check
```

### One test

To run one test while you fix it, give its file or its name:

```powershell
.venv\Scripts\python -m pytest tests/test_<file>.py::<test_name>    # in a Python component
dotnet test NotificationService.slnx --filter <test>                # in the notification service
```

To run the Pester tests of one script, run these commands from the repository root in a Windows
PowerShell window. Windows comes with an older Pester, so the first command loads Pester 6:

```powershell
Import-Module Pester -MinimumVersion 6.0
Invoke-Pester scripts\tests\<script>.Tests.ps1
```

## When the setup is not complete

These failures come from the setup, not from the code. They usually appear on the first run:

- `running scripts is disabled on this system`: Windows PowerShell blocks the scripts of the
  repository. Run `Set-ExecutionPolicy RemoteSigned -Scope CurrentUser` in a Windows PowerShell
  window. Windows PowerShell then runs local scripts for your user.
- `The term 'gitleaks' is not recognized`, or the same message for `clang-format`: the tool is not
  on the `PATH`. Add its folder to the `PATH`, and open a new PowerShell window.
- `PSScriptAnalyzer and Pester 6 are needed`: Windows PowerShell does not find one or both modules.
  Run the commands of [step 2](#2-install-the-powershell-modules) in a Windows PowerShell window.
- `ModuleNotFoundError` in the checks of one Python component only, such as
  `No module named 'pandas'` in the analytics: the component has no `.venv` folder, so
  `Test_Pipeline.ps1` ran its checks with another Python. Create the `.venv` with the block of that
  component in [step 3](#3-create-the-python-environments).
- The MQL5 format check fails on files that you did not change: your clang-format has another major
  version. Install version 23, as [step 1](#1-install-the-tools) describes.

## Fixing a failed check

To fix a failed check, find its kind in the table below, and read the subsection of that kind. Each
row gives a `Check` as the table of `Test_Pipeline.ps1` shows it, the components that run it, and
its kind:

| `Check` | `Component` | Kind |
|---|---|---|
| `ruff format --check .` | `signal-service`, `trading-desk`, `analytics`, `pine` | [Format check](#format-check) |
| `format NotificationService.slnx …` | `notification-service` | [Format check](#format-check) |
| `clang-format --dry-run --Werror` | `mt5-tools` | [Format check](#format-check) |
| `ruff check .` | `signal-service`, `trading-desk`, `analytics`, `pine` | [Lint](#lint) |
| `pine_lint.py` | `pine` | [Lint](#lint) |
| `-NoProfile -File Test_Scripts.ps1` | `scripts` | [Format check](#format-check) for `Not formatted: <file>`, [Lint](#lint) for a finding of PSScriptAnalyzer, [Tests](#tests) for a failed Pester test |
| `mypy` | `signal-service`, `trading-desk`, `analytics`, `pine` | [Type check](#type-check) |
| `build NotificationService.slnx …` | `notification-service` | [Build](#build) |
| `pytest -q --cov`, `test NotificationService.slnx …` | `signal-service`, `trading-desk`, `analytics`, `pine`, `notification-service` | [Tests](#tests), or [Coverage](#coverage) when every test passed |
| `-NoProfile -File Test_Docs.ps1` | `docs` | [Document check](#document-check) |
| `git . --redact --no-banner` | `repository` | [Secret scan](#secret-scan) |

### Format check

A format check reports the files that are not formatted, and changes no file. To format the files,
run the command for the failed check, and then run the check again:

| Failed check | Command | Folder |
|---|---|---|
| `ruff format --check .` | `.venv\Scripts\python -m ruff format .` | The folder of the Python component |
| `format NotificationService.slnx …` | `dotnet format NotificationService.slnx` | `signal-pipeline\notification-service` |
| `clang-format --dry-run --Werror` | `.\format.ps1` | `mt5-tools` |
| `Test_Scripts.ps1` reports `Not formatted: <file>` | `.\scripts\Test_Scripts.ps1 -fix` | The repository root |

For the MQL5 sources, use `format.ps1` rather than clang-format alone. clang-format splits the date
and colour literals of MQL5, such as `D'2026.11.18 15:30'`, and `format.ps1` protects them first, as
[Formatting in the MetaTrader 5 tools README](../mt5-tools/README.md#formatting) describes.

`ruff format` neither changes nor checks the tests and the analytics notebook, because their code is
aligned in columns by hand. When you write a new test, align it in the same way as the tests around
it.

### Lint

ruff, PSScriptAnalyzer and the Pine lint print each problem with its file, its line and the rule
that it breaks. Fix the code at that line. The rules of the Pine lint are described in
[Checking the scripts](../pine/README.md#checking-the-scripts) in the Pine README.

### Type check

mypy checks the application code of each Python component in strict mode, with the settings in
`[tool.mypy]` of the component's `pyproject.toml`. It checks the code for Python 3.11, the oldest
version that the components support, even when it runs on a newer Python. So when mypy reports
syntax or a library function that Python 3.11 does not have, write the code in a form that Python
3.11 accepts.

### Build

A failed build of the notification service prints each compiler error with its file and line. Fix
the errors, and run `dotnet test` again, which builds the service before it runs the tests.

### Tests

A failed test prints its name and the values that differed. To run that test again while you fix it,
use the commands in [One test](#one-test).

The tests that read the contract file and the strategy tables check that the code of the components
agrees. When one of them fails, the change may belong in that file and not in the code. Find the
name of the failed test in the two subsections below to see which one to fix.

#### The contract file

Three tests check that the signal service, the notification service and the trading desk still agree
with the example signals in [`contract/signals.json`](../signal-pipeline/contract/signals.json).
When one of these tests fails, the code of its component no longer matches the examples. If you did
not mean to change this behavior, fix the code. If you changed the format of a signal or the orders
of the desk on purpose, change the examples in the file, and then run the tests of all three
components, for example with `Test_Pipeline.ps1`.

The signal service sends each signal to the desk as an HTTP request. The notification service reads
a signal from the text of a Windows notification and sends the desk a request in the same format,
and the desk places orders for the request. So each example in the file gives these four things:

- `notification`: the text of the notification.
- `request`: the request that the desk receives.
- `held`: the positions that are already open in the terminal.
- `orders`: the orders that the desk places.

The three tests use the examples in these ways:

- `tests/test_desk.py` in the signal service checks only the examples that have a price. For each
  one, it makes a signal from the strategy, the direction and the price, and checks that the service
  builds the same request from it. The test leaves out the other examples because the signal service
  always sends a price with a signal.
- `ContractTests` in the notification service checks that each notification text becomes the request
  in the file, or that the notification service rejects the notification when the example has no
  request.
- `tests/test_contract.py` in the desk opens the positions in `held` in `FakeMt5`, the fake terminal
  of the desk's tests, sends the request, and checks that the desk places the orders in the file.

The contract test of the desk reads the desk's real `strategies.toml`. The examples in the contract
file use the strategy `MALC` from that file, and the volume, take profit and stop loss of their
orders come from the values in the `MALC` table. So when you rename `MALC` or change its values, the
desk places other orders or none, and this test fails. Then change the examples in the contract
file to match the new name or values.

#### The strategy tables

Two tests check that the name of each strategy matches in the three places where it is written: the
signal service's `strategies.toml`, the trading desk's `strategies.toml`, and the `STRATEGIES` list
in the analytics notebook. So when you add or rename a strategy in the signal service, add or rename
its table in the desk's file and its name in `STRATEGIES` too, as
[Strategies in the signal service README](../signal-pipeline/signal-service/README.md#strategies)
and [Adding a strategy](../signal-pipeline/analytics/README.md#adding-a-strategy) in the analytics
README describe.

The two tests check these things:

- `tests/test_strategy_contract.py` in the signal service checks that every strategy in the
  service's file has a table with the same name in the desk's file. It also runs each strategy on
  the synthetic sample (candles that the tests compute from formulas). Every direction that the
  strategy returns there, such as `BUY` or `CLOSE_BUY`, must be listed in the `sides` or `closes`
  key of the desk's table for that strategy.
- A test in the analytics checks that `STRATEGIES` holds the name of every table in the desk's file.

### Coverage

The coverage check fails when the tests run fewer than 90% of the lines of the application code,
even if every test passes. pytest then prints `FAIL Required test coverage of 90% not reached.` To
raise the coverage, add tests that run the lines that no test runs:

- pytest lists those lines in the `Missing` column of the table that it prints.
- `dotnet test` prints a summary table, and writes the lines that the tests ran to
  `tests\NotificationService.Tests\TestResults\coverage.cobertura.xml` in the folder of the
  notification service.
- In CI, the summary page of each run shows the coverage table of each job, even when a test fails.

The 90% minimum applies to the four Python components and to the notification service, and the lines
of the tests themselves are not counted. The coverage of the notification service leaves out
`Program.cs`, which only starts the service. `ToastReader`, the class that reads Windows
notifications, works only on a PC where the user has allowed access to notifications. So the tests
use a fake notification source in its place, and no test runs `ToastReader`. The coverage still
counts this class, so the tests of the rest of the service must run enough lines that the total
stays at 90% or more.

### Document check

`Test_Docs.ps1` checks that each English document, `X.md`, and its Korean version, `X.ko.md`, have
the same headings, code blocks and number of table rows. The comments in the code blocks are left
out of the comparison, so that each version writes them in its own language. The script also checks
the language line below the title, that every relative link points to a file and a heading that
exist, and that each version links to documents in its own language.

For each difference between the two versions, the script names the file. When you change a heading,
a code block or a table in an English document that has a Korean version, change the Korean version
in the same way, or the check fails. The
script also lists the English documents that have no Korean version yet, but this list does not fail
the check.

### Secret scan

gitleaks reads every commit in the repository and fails when it finds something that looks like a
key, a password or a token. Its output in `Test_Pipeline.ps1` and in CI gives only the count, such
as `leaks found: 1`. To see where each finding is, run the scan again from the repository root with
`-v`:

```powershell
gitleaks git . --redact --no-banner --ignore-gitleaks-allow -v
```

For each finding, this prints the file, the line, the commit, the rule (`RuleID`) and a
`Fingerprint` that names the finding, with the secret itself hidden. A new commit that deletes the
value leaves it in the commit that added it, so the scan keeps reporting it. So fix the commit
itself before you push it:

- A real secret: remove it from the commit. If it is in the last commit, change the file and run
  `git commit --amend`. If it is in an earlier commit, fix that commit with
  `git rebase -i origin/main`.
- Not a secret, such as a value in a test: change it to a value that does not look like a secret,
  such as `fake-api-key`, and fix the commit in the same way.
- Not a secret, but the value cannot change: list its `Fingerprint` in a `.gitleaksignore` file at
  the repository root, one fingerprint on each line, and the scan stops reporting it.

After the fix, run the scan again and check that the finding is gone. A `gitleaks:allow` comment in
the code does not stop the scan from reporting a finding, so write every exception in
`.gitleaksignore`.

If you push without running the checks on your machine, the secret scan in CI is the first to find
a commit that contains a secret. By then the commit is already in that repository. If others can see
the repository, as with a fork on GitHub, first revoke the secret and replace it at the service that
issued it. Someone may have copied the secret before you fixed the commit. Then fix the commit as
described above.

[Configuration and secrets](security-design.md#configuration-and-secrets) in the security design
describes what else keeps secrets out of the repository.

## How CI runs

The workflow in [`.github/workflows/ci.yml`](../.github/workflows/ci.yml) runs on every push to
`main` and on every pull request. Its jobs run at the same time and do not wait for each other. The
table below gives the name of each job as GitHub shows it, and what the job runs:

| Job | Runner | What it runs |
|---|---|---|
| Secret scan (gitleaks) | Ubuntu | The secret scan over every commit in the history |
| Notification service (.NET) | Windows | The format check, the build, then the tests with coverage on that build |
| MetaTrader 5 tools (clang-format) | Ubuntu | The format check of the MQL5 sources |
| Scripts (PowerShell) | Windows | `Test_Scripts.ps1` and `Test_Docs.ps1`, in Windows PowerShell |
| `<component> (Python <version>)` | Ubuntu | The lint, the format check, the type check, and the tests with coverage, and for `pine` also the Pine lint. There are eight of these jobs: the four Python components, each on Python 3.11 and on Python 3.14 |

When a job fails, read the log of its failed step on GitHub. Then run the same check on your
machine, with `Test_Pipeline.ps1` or with the commands in
[Running part of the checks](#running-part-of-the-checks), and fix it as
[Fixing a failed check](#fixing-a-failed-check) describes. CI never formats or fixes a file for you,
because the workflow can only read the repository.

The name of each Python job gives its component and its Python version, and a failed Python job does
not stop the other seven. So the failed jobs show which component and which Python version have the
problem. For example, when `analytics (Python 3.14)` fails and `analytics (Python 3.11)` passes, the
problem appears only on Python 3.14.

A check can pass on your machine and still fail in CI. The two common reasons are these:

- Each Python component runs on the Python version of its `.venv` only, while CI runs it on Python
  3.11 and on Python 3.14. Install the Python version of the failed job if you do not have it. Then
  create the `.venv` again with that version, for example with `py -3.14 -m venv --clear .venv`, and
  install its packages as in [step 3](#3-create-the-python-environments).
- CI installs ruff, mypy and pytest at their newest versions on each run, so a new release of ruff,
  for example, can report a problem that your older ruff does not. Update the tools in the `.venv`
  of the component with `.venv\Scripts\pip install -U -e ".[dev]"`.

## What runs outside CI

The MQL5 tests do not run in CI, because the MQL5 compiler comes with the MetaTrader 5 terminal and
the tests run inside a running terminal. You build them with `Build_MQL5.ps1` and run them on a
chart in the terminal. The tests that need the broker run with stubs in place of the broker, so they
neither read nor change the orders and positions of the account that is signed in to the terminal.
The steps are these:

1. From the repository root, run [`Build_MQL5.ps1`](../scripts/Build_MQL5.ps1) with the entry file
   of the tests, `tests\Scripts\Run_Tests`, given relative to the `mt5-tools` folder:

   ```powershell
   .\scripts\Build_MQL5.ps1 tests\Scripts\Run_Tests
   ```

   The script builds the program with MetaEditor, the editor and compiler that comes with the
   terminal, and copies the built program into the data folder of the terminal. It reads the path of
   MetaEditor from the `-metaeditor` parameter or from `MT5_METAEDITOR_PATH`, and the data folder
   from `-terminal_data` or `MT5_TERMINAL_DATA_PATH`.
2. Run the `Run_Tests` script on a chart in the terminal. It prints the result of each test class
   and the total to the Experts log of the terminal.
3. After a fix to the code, build again before you run the tests again.

When something goes wrong, the output of the script or the Experts log shows it in one of these
ways:

- A message that names both parameters and both variables: the script did not find MetaEditor or the
  data folder. Give the missing path with the parameter or the variable.
- The compiler errors and the line `Compiling tests\Scripts\Run_Tests failed`: the build failed. Fix
  the errors and build again.
- A `Built` time in the last line of the results, `Built <time> | Ran <time>`, that is earlier than
  your last build: the terminal ran an older build of `Run_Tests`. Check that your last build did
  not fail. On a machine with more than one terminal, also check that the build copied the program
  into the data folder of the terminal in which you ran `Run_Tests`.
- Only the indicator tests and the tests of the history reads fail: these tests compute their
  expected values from the daily price history of the chart's symbol, and pass only on a symbol
  whose daily history goes back to December 2025. Run `Run_Tests` again on the chart of such a
  symbol.

[Tests in the MetaTrader 5 tools README](../mt5-tools/README.md#tests) and its
[Building](../mt5-tools/README.md#building) section describe building and running the tests in
detail.

## Writing tests

Each component keeps its tests in its own folder, with test doubles that take the place of the
terminal, the network and the clock. A new test reuses these test doubles, so that it does not
connect to a terminal or to a market data source. The section that each item links to describes
what the existing tests check:

- Signal service (`tests`,
  [Tests in the signal service README](../signal-pipeline/signal-service/README.md#tests)): the
  MetaTrader 5 feed receives the `MetaTrader5` module, the clock and the function that waits as
  arguments, and the Bybit feed receives the functions that fetch and connect. The tests pass the
  fakes in `tests/fake_mt5.py` and `tests/fake_bybit.py`.
- Trading desk (`tests`,
  [Tests in the trading desk README](../signal-pipeline/trading-desk/README.md#tests)):
  `build(settings, strategies, api)` receives the `MetaTrader5` module as `api`. The tests pass
  `FakeMt5` from `tests/fake_mt5.py`, which records each order request, and post signals with
  Flask's test client.
- Analytics (`tests`,
  [Tests in the analytics README](../signal-pipeline/analytics/README.md#tests)): the functions
  receive the `MetaTrader5` module as an argument, and the tests pass `FakeHistory`, which holds a
  few made-up deals.
- Notification service (`tests/NotificationService.Tests`,
  [Tests in the notification service README](../signal-pipeline/notification-service/README.md#tests)):
  the service receives its notifications through `IToastSource`, its clock as a `TimeProvider`, and
  its `HttpClient` from the caller. `Fakes.cs` holds `FakeToastSource` and `FakeDesk`. `FakeDesk` is
  a handler that records each request.
- Pine lint (`tests`, [Tests in the Pine README](../pine/README.md#tests)): each test writes a small
  Pine script to a temporary folder and runs the lint on it.
- PowerShell scripts (`scripts/tests`,
  [Testing the scripts in the scripts README](../scripts/README.md#testing-the-scripts)): one Pester
  file, `<script>.Tests.ps1`, for each script that has tests. The supervisor, `Start_Pipeline.ps1`,
  and the log viewer, `Watch_Logs.ps1`, run an endless loop, so their tests read only the functions
  from these two scripts, and Pester mocks take the place of the processes, the notifications and
  the health request.
- MQL5 (`mt5-tools/tests/Include/Test`,
  [Tests in the MetaTrader 5 tools README](../mt5-tools/README.md#tests)): a test framework of the
  project. Tests that need the broker fill `api` with stubs such as `Null_API` and `Position_Stub`.
  A new test class runs only after it is included in `tests/Scripts/Run_Tests.mq5` and its
  `run(detail)` call is added to the `results` array there.

The secret scan reads the tests as well. So write a fake key, password or token in a test so that it
does not look like a real one, such as `fake-api-key`.

A change to the format of a signal or to the orders of the desk also needs an example in
[The contract file](#the-contract-file), and a new strategy needs the tables in
[The strategy tables](#the-strategy-tables).

## Tool versions and updates

This section is for changing the versions of the tools. `ci.yml` fixes the versions of gitleaks and
clang-format with `GITLEAKS_VERSION` and `CLANG_FORMAT_VERSION`, and of PSScriptAnalyzer and Pester
with `-RequiredVersion`. To move one of these tools to a newer version, change its version in
`ci.yml`, and install the same version on your machine.

The other tools follow their newest releases, so they need no change. CI installs ruff, mypy and
pytest at their newest versions, the .NET SDK at the newest 10.0 release, and Python at the newest
release of 3.11 and of 3.14.

[Dependabot](../.github/dependabot.yml) opens pull requests that update the packages of the
components and the actions of the workflow. Once a month, it opens one pull request for each kind of
dependency (Python packages, NuGet packages and GitHub Actions) with the minor and patch updates of
that kind. It opens a separate pull request for each major update. It does not propose
major updates of `Microsoft.Extensions.*`, whose major version follows the .NET version of the
notification service.

CI checks the pull requests of Dependabot like any other change. Fix a failed check of such a pull
request as [Fixing a failed check](#fixing-a-failed-check) describes.
