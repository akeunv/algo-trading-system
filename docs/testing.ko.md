# 테스트와 CI

[English](testing.md) | 한국어

이 문서는 푸시(push)하기 전에 사용자의 PC에서 저장소의 검사를 실행하는 방법과, 실패한 검사를 고치는
방법을 안내합니다. `Test_Pipeline.ps1` 스크립트는 CI가 실행하는 검사를 모두 실행합니다. 그래서
실패는 대개 CI보다 사용자의 PC에서 먼저 드러납니다.

MetaTrader 5 도구의 MQL5 프로그램은 예외입니다. CI와 `Test_Pipeline.ps1`은 MQL5 프로그램의 서식만
검사하고, 테스트는 MetaTrader 5 터미널(이하 터미널)에서 하며, 방법은
[CI 밖에서 실행하는 것](#ci-밖에서-실행하는-것)에 있습니다. 그 밖의 테스트에는 터미널도 시세 출처
연결도 필요 없습니다. 이 테스트들은 브로커 계좌의 주문과 포지션을 읽거나 바꾸지 않으므로, 실계좌에
연결된 터미널이 켜져 있는 PC에서 실행해도 계좌에 영향이 없습니다.

## 빠른 시작

처음 실행한다면 먼저 [준비](#준비)의 세 단계를 마칩니다. 그다음부터는 푸시하기 전마다 저장소 루트의
PowerShell 창에서 다음 명령을 실행합니다:

```powershell
.\scripts\Test_Pipeline.ps1
```

모든 검사가 통과하면 스크립트는 `All checks passed` 줄로 끝납니다. 실패한 검사가 있으면
`1 check(s) failed` 같은 줄로 끝납니다. 원인을 찾는 방법은 [출력 읽기](#출력-읽기)에 있습니다.

## 검사의 종류

아래 표는 검사의 종류와, 종류마다 찾아내는 것, 그 검사를 실행하는 도구를 보여 줍니다. 이 문서는 표
첫 열의 이름을 검사의 이름으로 씁니다.

| 종류 | 찾아내는 것 | 도구 |
|---|---|---|
| 서식 검사 | 들여쓰기, 줄 바꿈, 정렬이 저장소의 서식과 다른 줄. 검사는 파일을 바꾸지 않습니다 | ruff format (Python), dotnet format (알림 서비스), clang-format (MQL5), Invoke-Formatter (PowerShell) |
| 린트 | 쓰지 않는 import처럼 버그로 이어지기 쉬운 코드와, 스타일 규칙을 어긴 코드 | ruff check (Python), PSScriptAnalyzer (PowerShell), Pine 린트 (Pine 스크립트) |
| 타입 검사 | 타입이 맞지 않는 값과 호출 | mypy (Python) |
| 빌드 | 컴파일 오류 | dotnet build (알림 서비스) |
| 테스트 | 테스트가 기대하는 것과 다른 동작 | pytest (Python), dotnet test (알림 서비스), Pester (PowerShell) |
| 커버리지 | 테스트가 실행하는 줄이 애플리케이션 코드 줄의 90% 미만인 경우 | pytest와 dotnet test |
| 문서 검사 | 영어판과 한국어판이 맞지 않는 문서, 가리키는 곳이 없는 링크 | `Test_Docs.ps1` |
| 비밀 스캔 | 커밋에 들어간 키, 비밀번호, 토큰 | gitleaks |

서식 검사는 저장소 전체의 서식을 하나로 지켜, 변경마다 실제로 바뀐 줄만 보이게 합니다.

Pine 린트는 이 저장소의 스크립트 `pine/pine_lint.py`입니다. Pine 스크립트가 줄 길이, 열 맞춤, 주석이
없는지, 파일과 입력의 이름 같은 저장소의 스타일을 지키는지 검사합니다. Pine에는 따로 서식 검사가
없으므로, Pine 린트가 서식도 검사합니다. TradingView는 Pine을 자체 편집기에서만 컴파일하므로, 컴파일
오류는 TradingView의 Pine 편집기에서 확인합니다.

## 준비

사용자의 PC는 아래 세 단계로 한 번만 준비합니다. 구성 요소 하나만 다룬다면, 그 구성 요소의 검사에
쓰이는 도구만 설치하면 됩니다.

### 1. 도구 설치

아래 표는 도구마다 그 도구를 쓰는 검사, CI가 설치하는 버전, 받는 곳을 보여 줍니다:

| 도구 | 쓰는 검사 | CI의 버전 | 받는 곳 |
|---|---|---|---|
| Python 3.11 이상 | 신호 서비스, 트레이딩 데스크(이하 데스크), 분석, Pine 린트 | 3.11과 3.14 | [python.org](https://www.python.org/downloads/) |
| .NET 10 SDK | 알림 서비스 | 10.0.x | [dotnet.microsoft.com](https://dotnet.microsoft.com/download) |
| clang-format 23 | MQL5 소스의 서식 | 23.1.5 | `pip install clang-format==23.1.5` |
| gitleaks | 비밀 스캔 | 8.30.1 | [gitleaks 릴리스](https://github.com/gitleaks/gitleaks/releases) |
| PSScriptAnalyzer와 Pester 6 | PowerShell 스크립트의 서식, 린트, 테스트 | 1.25.0과 6.2.0 | 아래 2단계 |
| git | 서식 검사와 문서 검사의 파일 목록, 비밀 스캔 | 아무 버전 | [git-scm.com](https://git-scm.com/downloads) |

설치할 때 주의할 점은 다음과 같습니다:

- clang-format의 설치 위치: 가상 환경을 켜지 않은 상태에서 `PATH`의 `python`으로 `pip install`을
  실행합니다. 그래야 clang-format이 `PATH`에 있는 폴더에 들어갑니다.
- clang-format의 버전: 주 버전은 CI 워크플로 파일 `ci.yml`에 명시된 23과 같아야 합니다. 주 버전이
  다르면 같은 코드를 다르게 정렬할 수 있고, 그러면 고치지 않은 MQL5 파일에서도 서식 검사가
  실패합니다.
- gitleaks: 릴리스 압축 파일을 풀고, `gitleaks.exe`가 든 폴더를 `PATH`에 넣습니다.
- Python: 다음 단계들이 `PATH`의 `python`으로 가상 환경을 만들므로, 이 `python`은 3.11 이상이어야
  합니다.

`Test_Pipeline.ps1`은 이 도구들을 `PATH`에서 찾아 실행합니다. 그러므로 설치를 마치면 PowerShell 창을
새로 열고, 도구마다 실행되는지 확인합니다:

```powershell
python --version
dotnet --version
clang-format --version
gitleaks version
```

### 2. PowerShell 모듈 설치

다음 두 명령을 PowerShell 7이 아니라 Windows PowerShell 창에서 실행합니다. `Test_Pipeline.ps1`은
PowerShell 검사를 Windows PowerShell 5.1에서 실행하는데, Windows PowerShell 5.1은 PowerShell 7에서
설치한 모듈을 찾지 못하기 때문입니다:

```powershell
Install-Module PSScriptAnalyzer -RequiredVersion 1.25.0 -Scope CurrentUser
Install-Module Pester -RequiredVersion 6.2.0 -Scope CurrentUser -SkipPublisherCheck
```

### 3. Python 가상 환경 만들기

Python 구성 요소는 신호 서비스, 데스크, 분석, Pine 린트의 네 개입니다. 각 구성 요소는 자기 폴더 안의
`.venv` 폴더에 가상 환경을 따로 두고, 그 안에서 검사를 실행합니다. 아래 블록은 저장소 루트의
PowerShell 창에서 하나씩 실행합니다. 블록마다 구성 요소 하나의 환경을 만들고 저장소 루트로
돌아옵니다.

신호 서비스:

```powershell
Push-Location signal-pipeline\signal-service
python -m venv .venv
.venv\Scripts\pip install -e ".[dev,bybit]"
Pop-Location
```

데스크:

```powershell
Push-Location signal-pipeline\trading-desk
python -m venv .venv
.venv\Scripts\pip install -e ".[dev]"
Pop-Location
```

분석:

```powershell
Push-Location signal-pipeline\analytics
python -m venv .venv
.venv\Scripts\pip install -e ".[dev]"
Pop-Location
```

Pine 린트:

```powershell
Push-Location pine
python -m venv .venv
.venv\Scripts\pip install -e ".[dev]"
Pop-Location
```

구성 요소마다 설치하는 `dev` extra는 pytest, ruff, mypy를 담은 선택 패키지 묶음입니다. 신호
서비스에는 `bybit` extra도 필요합니다. mypy가 신호 서비스의 Bybit 코드도 검사하기 때문입니다.

## 출력 읽기

`Test_Pipeline.ps1`은 검사가 실패해도 멈추지 않고 모든 검사를 실행하므로, 한 번 실행하면 실패가 모두
보입니다. 검사마다 먼저 `[analytics] pytest -q --cov`처럼 구성 요소와 검사를 적은 줄을 출력합니다.
검사의 출력은 그 줄 아래에 이어집니다.

끝에는 모든 검사의 결과를 표로 출력합니다. 예를 들어 분석의 테스트가 실패하면, 표에서 분석의 행은
다음과 같습니다:

```text
Component Check                 Result
--------- -----                 ------
analytics ruff check .          pass
analytics ruff format --check . pass
analytics mypy                  pass
analytics pytest -q --cov       FAIL
```

실패한 검사의 원인은 다음 순서로 찾습니다:

1. `FAIL` 행의 `Component`와 `Check`를 확인합니다.
2. 표 위쪽에서 같은 구성 요소와 검사를 적은 줄(이 예에서는 `[analytics] pytest -q --cov`)을 찾아, 그
   아래 출력을 읽습니다.
3. 출력에 [준비가 덜 되었을 때](#준비가-덜-되었을-때)의 메시지가 있으면, 그 목록에 따라 준비를
   마칩니다.
4. 그렇지 않으면 [실패한 검사 고치기](#실패한-검사-고치기)의 표에서 같은 `Component`와 `Check`를
   찾아, 표가 가리키는 소절을 읽습니다.

## 검사 일부만 실행하기

`Test_Pipeline.ps1`은 언제나 모든 검사를 실행합니다. 실패를 고치는 동안에는 고치는 구성 요소의
폴더에서 그 구성 요소의 검사만 실행합니다. 구성 요소마다의 명령은 아래 소절에 있습니다.

### Python 구성 요소

Python 구성 요소의 폴더에서는 다음 네 명령이 검사를 한 종류씩 실행합니다. 폴더는
`signal-pipeline\signal-service`, `signal-pipeline\trading-desk`, `signal-pipeline\analytics`,
`pine`입니다:

```powershell
.venv\Scripts\python -m ruff check .            # 린트
.venv\Scripts\python -m ruff format --check .   # 서식 검사. 서식을 맞추려면 ruff format .
.venv\Scripts\python -m mypy                    # 애플리케이션 코드의 타입 검사
.venv\Scripts\python -m pytest --cov            # 테스트와 커버리지
```

`--cov`는 빼지 않습니다. 빼면 pytest가 커버리지를 재지 않으므로, 사용자의 PC에서는 통과해도 CI에서는
실패할 수 있습니다. `Test_Pipeline.ps1`의 출력에는 이 검사가 `pytest -q --cov`로 나옵니다. 여기의
`-q`는 pytest의 출력을 짧게 줄이는 옵션일 뿐이므로, 있든 없든 같은 검사입니다.

`pine` 폴더에서는 Pine 린트도 실행합니다:

```powershell
.venv\Scripts\python pine_lint.py   # Pine 린트
```

### 알림 서비스

`signal-pipeline\notification-service` 폴더에서 다음 두 명령을 실행합니다:

```powershell
dotnet format NotificationService.slnx --verify-no-changes      # 서식 검사
dotnet test NotificationService.slnx -p:CollectCoverage=true    # 빌드, 테스트, 커버리지
```

서식 검사는 C# 코드가 `.editorconfig`에 정한 Microsoft C# 규칙을 따르는지 보고, 서식을 맞추려면
`dotnet format NotificationService.slnx`를 실행합니다. 둘째 명령은 테스트가 실패하거나, 테스트가
실행하는 줄이 90% 미만이면 실패합니다. 테스트는 서비스가 알림에서 신호를 읽는 방법, 어떤 알림을
통과시키는지, 데스크로 보내는 요청, 설정, 로그 형식을 검사합니다. 테스트 클래스마다의 내용은
[알림 서비스 README의 Tests](../signal-pipeline/notification-service/README.md#tests)에 있습니다.

### MQL5 소스

`mt5-tools` 폴더에서는 다음 명령이 CI와 같은 방식으로 MQL5 소스의 서식을 검사합니다:

```powershell
clang-format --dry-run --Werror (git ls-files "*.mq5" "*.mqh" "*.h" "*.hpp" "*.c" "*.cpp")
```

### PowerShell 스크립트와 문서

저장소 루트에서 Windows PowerShell 창을 열고 다음 두 스크립트를 실행합니다:

```powershell
.\scripts\Test_Scripts.ps1  # PowerShell 파일의 서식 검사, PSScriptAnalyzer 린트, Pester 테스트
.\scripts\Test_Docs.ps1     # 문서 검사
```

### 테스트 하나

고치는 동안 테스트 하나만 실행하려면 그 테스트의 파일이나 이름을 줍니다:

```powershell
.venv\Scripts\python -m pytest tests/test_<file>.py::<test_name>    # Python 구성 요소의 폴더에서
dotnet test NotificationService.slnx --filter <test>                # 알림 서비스의 폴더에서
```

스크립트 하나의 Pester 테스트를 실행하려면 저장소 루트에서 Windows PowerShell 창을 열고 다음 명령을
실행합니다. Windows에는 옛 Pester가 함께 설치되어 있으므로, 첫 명령으로 Pester 6을 불러옵니다:

```powershell
Import-Module Pester -MinimumVersion 6.0
Invoke-Pester scripts\tests\<script>.Tests.ps1
```

## 준비가 덜 되었을 때

이 목록의 실패는 코드가 아니라 준비가 덜 되어 생기며, 대개 처음 실행할 때 나타납니다:

- `running scripts is disabled on this system`: Windows PowerShell이 저장소의 스크립트를 막은
  것입니다. Windows PowerShell 창에서 `Set-ExecutionPolicy RemoteSigned -Scope CurrentUser`를
  실행합니다. 그러면 현재 사용자 계정에서 로컬 스크립트를 실행할 수 있습니다.
- `The term 'gitleaks' is not recognized`, 또는 `clang-format`에 대한 같은 메시지: 그 도구가
  `PATH`에 없습니다. 도구의 폴더를 `PATH`에 넣고 PowerShell 창을 새로 엽니다.
- `PSScriptAnalyzer and Pester 6 are needed`: Windows PowerShell이 두 모듈 가운데 하나 이상을 찾지
  못한 것입니다. [2단계](#2-powershell-모듈-설치)의 명령을 Windows PowerShell 창에서 실행합니다.
- Python 구성 요소 하나의 검사에서만 나오는 `ModuleNotFoundError`(예: 분석의
  `No module named 'pandas'`): 그 구성 요소에 `.venv` 폴더가 없어서 `Test_Pipeline.ps1`이 다른
  Python으로 검사를 실행한 것입니다. [3단계](#3-python-가상-환경-만들기)에서 그 구성 요소의 블록으로
  `.venv`를 만듭니다.
- 고치지 않은 MQL5 파일에서 서식 검사가 실패할 때: 설치된 clang-format의 주 버전이 23이 아닙니다.
  [1단계](#1-도구-설치)에 나온 대로 23 버전을 설치합니다.

## 실패한 검사 고치기

실패한 검사를 고치려면 아래 표에서 그 검사의 종류를 찾고, 그 종류의 소절을 읽습니다. 표의 행마다
`Test_Pipeline.ps1`의 표에 나오는 `Check`, 그 검사를 실행하는 구성 요소, 검사의 종류가 있습니다:

| `Check` | `Component` | 종류 |
|---|---|---|
| `ruff format --check .` | `signal-service`, `trading-desk`, `analytics`, `pine` | [서식 검사](#서식-검사) |
| `format NotificationService.slnx …` | `notification-service` | [서식 검사](#서식-검사) |
| `clang-format --dry-run --Werror` | `mt5-tools` | [서식 검사](#서식-검사) |
| `ruff check .` | `signal-service`, `trading-desk`, `analytics`, `pine` | [린트](#린트) |
| `pine_lint.py` | `pine` | [린트](#린트) |
| `-NoProfile -File Test_Scripts.ps1` | `scripts` | `Not formatted: <file>`이면 [서식 검사](#서식-검사), PSScriptAnalyzer의 지적이면 [린트](#린트), 실패한 Pester 테스트면 [테스트](#테스트) |
| `mypy` | `signal-service`, `trading-desk`, `analytics`, `pine` | [타입 검사](#타입-검사) |
| `build NotificationService.slnx …` | `notification-service` | [빌드](#빌드) |
| `pytest -q --cov`, `test NotificationService.slnx …` | `signal-service`, `trading-desk`, `analytics`, `pine`, `notification-service` | [테스트](#테스트). 테스트가 모두 통과했으면 [커버리지](#커버리지) |
| `-NoProfile -File Test_Docs.ps1` | `docs` | [문서 검사](#문서-검사) |
| `git . --redact --no-banner` | `repository` | [비밀 스캔](#비밀-스캔) |

### 서식 검사

서식 검사는 서식이 맞지 않는 파일을 알리기만 하고, 파일은 바꾸지 않습니다. 파일의 서식을 맞추려면
실패한 검사에 맞는 명령을 실행하고, 검사를 다시 실행합니다:

| 실패한 검사 | 명령 | 폴더 |
|---|---|---|
| `ruff format --check .` | `.venv\Scripts\python -m ruff format .` | 그 Python 구성 요소의 폴더 |
| `format NotificationService.slnx …` | `dotnet format NotificationService.slnx` | `signal-pipeline\notification-service` |
| `clang-format --dry-run --Werror` | `.\format.ps1` | `mt5-tools` |
| `Test_Scripts.ps1`이 `Not formatted: <file>`을 알림 | `.\scripts\Test_Scripts.ps1 -fix` | 저장소 루트 |

MQL5 소스는 clang-format을 직접 실행하지 말고 `format.ps1`로 맞춥니다. clang-format은
`D'2026.11.18 15:30'` 같은 MQL5의 날짜와 색 리터럴을 쪼개는데, `format.ps1`은 이 리터럴을 먼저
보호합니다. 자세한 내용은 MetaTrader 5 도구 README의
[Formatting](../mt5-tools/README.md#formatting)에 있습니다.

`ruff format`은 테스트와 분석 노트북을 고치지도, 검사하지도 않습니다. 이 코드들은 손으로 열을 맞춰
두었기 때문입니다. 새 테스트를 쓸 때도 주변 테스트처럼 열을 맞춥니다.

### 린트

ruff, PSScriptAnalyzer, Pine 린트는 문제마다 파일, 줄, 어긴 규칙을 출력합니다. 그 줄의 코드를
고칩니다. Pine 린트의 규칙은 Pine README의
[Checking the scripts](../pine/README.md#checking-the-scripts)에 있습니다.

### 타입 검사

mypy는 Python 구성 요소마다 애플리케이션 코드를 strict 모드로 검사하며, 설정은 그 구성 요소
`pyproject.toml`의 `[tool.mypy]`에 있습니다. mypy는 더 새 Python에서 실행되더라도 구성 요소가
지원하는 가장 오래된 버전인 Python 3.11 기준으로 코드를 검사합니다. 그러므로 Python 3.11에 없는
문법이나 라이브러리 함수를 mypy가 지적하면, 코드를 Python 3.11이 받아들이는 형태로 씁니다.

### 빌드

알림 서비스의 빌드가 실패하면 컴파일 오류를 파일과 줄과 함께 출력합니다. 오류를 고친 뒤
`dotnet test`를 다시 실행합니다. `dotnet test`는 테스트를 실행하기 전에 서비스를 빌드합니다.

### 테스트

실패한 테스트는 테스트 이름과 어긋난 값을 출력합니다. 고치는 동안 그 테스트를 다시 실행하려면
[테스트 하나](#테스트-하나)의 명령을 씁니다.

계약 파일과 전략 표를 읽는 테스트는 구성 요소의 코드가 서로 맞는지 검사합니다. 이런 테스트가
실패하면 코드가 아니라 그 파일을 고쳐야 할 수도 있습니다. 실패한 테스트의 이름을 아래 두 소절에서
찾아, 어느 쪽을 고칠지 확인합니다.

#### 계약 파일

신호 서비스, 알림 서비스, 데스크의 코드가 계약 파일
[`contract/signals.json`](../signal-pipeline/contract/signals.json)의 신호 예시와 계속 맞는지 테스트
세 개가 검사합니다. 이 테스트 가운데 하나가 실패하면, 그 테스트가 속한 구성 요소의 코드가 예시와
더는 맞지 않는다는 뜻입니다. 의도하지 않은 변경이면 코드를 고칩니다. 신호 형식이나 데스크가 내는
주문을 일부러 바꿨다면 계약 파일의 예시를 고치고, 세 구성 요소의 테스트를 모두 실행합니다(예:
`Test_Pipeline.ps1`).

신호 서비스는 신호마다 데스크로 HTTP 요청을 보냅니다. 알림 서비스는 Windows 알림의 글에서 신호를
읽어 같은 형식의 요청을 데스크로 보내고, 데스크는 받은 요청에 따라 주문을 냅니다. 그래서 파일의
예시마다 다음 네 가지가 있습니다:

- `notification`: 알림의 글.
- `request`: 데스크가 받는 요청.
- `held`: 터미널에 이미 열려 있는 포지션.
- `orders`: 데스크가 내는 주문.

세 테스트는 예시를 다음과 같이 씁니다:

- 신호 서비스의 `tests/test_desk.py`는 가격이 있는 예시만 검사합니다. 예시마다 전략, 방향, 가격으로
  신호를 만들고, 서비스가 그 신호에서 같은 요청을 만드는지 봅니다. 신호 서비스는 언제나 가격을 붙여
  신호를 보내므로, 가격이 없는 예시는 이 테스트에서 다루지 않습니다.
- 알림 서비스의 `ContractTests`는 알림 글마다 파일의 요청이 되는지, 예시에 요청이 없으면 알림
  서비스가 그 알림을 거부하는지 검사합니다.
- 데스크의 `tests/test_contract.py`는 데스크 테스트의 페이크(fake) 터미널인 `FakeMt5`에 `held`의
  포지션을 열어 두고 요청을 보낸 뒤, 데스크가 파일의 주문을 내는지 검사합니다.

데스크의 계약 테스트는 데스크의 실제 `strategies.toml`을 읽습니다. 계약 파일의 예시는 그 파일의 전략
`MALC`를 쓰고, 예시의 주문에 적힌 수량, 익절가, 손절가는 `MALC` 표의 값으로 계산한 것입니다. 그래서
`MALC`의 이름이나 값을 바꾸면 데스크가 다른 주문을 내거나 주문을 내지 않아, 이 테스트가 실패합니다.
이때는 바꾼 이름이나 값에 맞게 계약 파일의 예시를 고칩니다.

#### 전략 표

전략 이름은 세 곳에 적혀 있고, 테스트 두 개가 이 이름들이 서로 맞는지 검사합니다. 세 곳은 신호
서비스의 `strategies.toml`, 데스크의 `strategies.toml`, 분석 노트북의 `STRATEGIES` 목록입니다.
그러므로 신호 서비스에 전략을 더하거나 이름을 바꾸면, 데스크 파일의 표와 `STRATEGIES`의 이름도 함께
더하거나 바꿉니다. 방법은 신호 서비스 README의
[Strategies](../signal-pipeline/signal-service/README.md#strategies)와 분석 README의
[Adding a strategy](../signal-pipeline/analytics/README.md#adding-a-strategy)에 있습니다.

두 테스트가 검사하는 것은 다음과 같습니다:

- 신호 서비스의 `tests/test_strategy_contract.py`는 서비스 파일의 전략마다 데스크 파일에 같은 이름의
  표가 있는지 검사합니다. 또 각 전략을 합성 샘플(테스트가 수식으로 계산한 캔들)로 실행합니다. 전략이
  거기서 내는 방향(예: `BUY`, `CLOSE_BUY`)은 모두 데스크에 있는 그 전략 표의 `sides`나 `closes` 키에
  있어야 합니다.
- 분석의 테스트 하나는 `STRATEGIES`에 데스크 파일의 표 이름이 모두 있는지 검사합니다.

### 커버리지

테스트가 실행하는 줄이 애플리케이션 코드 줄의 90%에 못 미치면, 테스트가 모두 통과해도 커버리지
검사는 실패합니다. 이때 pytest는 `FAIL Required test coverage of 90% not reached.`를 출력합니다.
커버리지를 올리려면 어떤 테스트도 실행하지 않는 줄을 실행하는 테스트를 더합니다. 그런 줄은 다음과
같이 찾습니다:

- pytest는 출력하는 표의 `Missing` 열에 그 줄을 보여 줍니다.
- `dotnet test`는 요약 표를 출력하고, 테스트가 실행한 줄을 알림 서비스 폴더의
  `tests\NotificationService.Tests\TestResults\coverage.cobertura.xml`에 씁니다.
- CI에서는 실행마다 만들어지는 요약 페이지에 작업별 커버리지 표가 나오며, 테스트가 실패해도 표는
  나옵니다.

90% 기준은 Python 구성 요소 네 개와 알림 서비스에 적용되고, 테스트 코드의 줄은 세지 않습니다. 알림
서비스의 커버리지에서는 서비스를 시작하기만 하는 `Program.cs`를 뺍니다. Windows 알림을 읽는 클래스
`ToastReader`는 사용자가 알림 접근을 허락한 PC에서만 동작합니다. 그래서 테스트는 이 클래스 대신
페이크 알림 원본을 쓰고, `ToastReader`는 어떤 테스트에서도 실행되지 않습니다. 그래도 이 클래스는
커버리지 계산에 들어가므로, 테스트가 서비스의 나머지 코드를 충분히 실행해야 전체가 90% 이상이
됩니다.

### 문서 검사

`Test_Docs.ps1`은 영어판 문서 `X.md`와 한국어판 `X.ko.md`의 제목, 코드 블록, 표의 행 수가 같은지
검사합니다. 코드 블록의 주석은 비교에서 빼므로, 두 판은 주석을 저마다의 언어로 씁니다. 또 제목
아래의 언어 줄, 상대 링크마다 가리키는 파일과 제목이 있는지, 각 판이 같은 언어의 문서로 링크하는지도
검사합니다.

스크립트는 두 판이 어긋난 곳을 파일 이름과 함께 알려 줍니다. 한국어판이 있는 영어 문서에서 제목,
코드 블록, 표를 바꾸면 한국어판도 같게 바꿉니다. 그렇지 않으면 검사가 실패합니다. 스크립트는 아직
한국어판이 없는 영어 문서의 목록도 출력하지만, 이 목록 때문에 검사가 실패하지는 않습니다.

### 비밀 스캔

gitleaks는 저장소의 모든 커밋을 읽고, 키, 비밀번호, 토큰처럼 보이는 것을 찾으면 실패합니다.
`Test_Pipeline.ps1`과 CI에서는 `leaks found: 1`처럼 개수만 출력합니다. 찾은 것이 어디 있는지 보려면
저장소 루트에서 `-v`를 붙여 스캔을 다시 실행합니다:

```powershell
gitleaks git . --redact --no-banner --ignore-gitleaks-allow -v
```

그러면 찾은 것마다 파일, 줄, 커밋, 규칙(`RuleID`), 찾은 것을 가리키는 `Fingerprint`가 출력되고, 비밀
값 자체는 가려집니다. 찾은 값을 지우는 커밋을 새로 만들어도 값을 넣은 커밋에는 값이 남으므로, 스캔은
같은 것을 계속 보고합니다. 그러므로 푸시하기 전에 그 커밋을 고칩니다:

- 진짜 비밀: 커밋에서 비밀을 뺍니다. 마지막 커밋이면 파일을 고친 뒤 `git commit --amend`를
  실행합니다. 더 앞의 커밋이면 `git rebase -i origin/main`으로 그 커밋을 고칩니다.
- 비밀이 아닌 값(예: 테스트의 값): `fake-api-key`처럼 비밀로 보이지 않는 값으로 바꾸고, 같은
  방법으로 커밋을 고칩니다.
- 비밀은 아니지만 값을 바꿀 수 없을 때: 그 `Fingerprint`를 저장소 루트의 `.gitleaksignore` 파일에 한
  줄에 하나씩 적으면, 스캔이 더는 보고하지 않습니다.

고친 뒤에는 스캔을 다시 실행해 보고가 사라졌는지 확인합니다. 코드에 `gitleaks:allow` 주석을 달아도
스캔은 계속 보고하므로, 예외는 `.gitleaksignore`에만 적습니다.

로컬 검사를 실행하지 않고 푸시하면, 비밀을 내포한 커밋은 CI의 비밀 스캔에서야 발견됩니다. 이때 그
커밋은 이미 저장소에 올라가 있습니다. 포크처럼 다른 사람이 볼 수 있는 저장소라면, 먼저 발급한
서비스에서 그 비밀을 폐기하고 새로 발급받습니다. 커밋을 고쳐도 이미 올라간 비밀을 누군가 복사해 갔을
수 있기 때문입니다. 그다음 위의 방법으로 커밋을 고칩니다.

비밀 정보를 저장소에 넣지 않는 다른 방법은 보안 설계의
[설정과 비밀 정보](security-design.ko.md#설정과-비밀-정보)에 있습니다.

## CI가 실행하는 것

[`.github/workflows/ci.yml`](../.github/workflows/ci.yml)의 워크플로는 `main`에 푸시할 때마다,
그리고 풀 리퀘스트(pull request)마다 실행됩니다. 작업들은 서로 기다리지 않고 동시에 실행됩니다. 아래
표는 작업마다 GitHub에 보이는 이름과 그 작업이 실행하는 것을 보여 줍니다:

| 작업 | 러너 | 실행하는 것 |
|---|---|---|
| Secret scan (gitleaks) | Ubuntu | 기록의 모든 커밋에 대한 비밀 스캔 |
| Notification service (.NET) | Windows | 서식 검사, 빌드, 그 빌드로 커버리지를 재는 테스트 |
| MetaTrader 5 tools (clang-format) | Ubuntu | MQL5 소스의 서식 검사 |
| Scripts (PowerShell) | Windows | Windows PowerShell에서 `Test_Scripts.ps1`과 `Test_Docs.ps1` |
| `<component> (Python <version>)` | Ubuntu | 린트, 서식 검사, 타입 검사, 커버리지를 재는 테스트, 그리고 `pine`에서는 Pine 린트도. Python 구성 요소 네 개를 Python 3.11과 Python 3.14에서 하나씩 실행하므로 이 작업은 여덟 개입니다 |

작업이 실패하면 GitHub에서 실패한 단계의 로그를 읽습니다. 그다음 같은 검사를 사용자의 PC에서
`Test_Pipeline.ps1`이나 [검사 일부만 실행하기](#검사-일부만-실행하기)의 명령으로 실행하고,
[실패한 검사 고치기](#실패한-검사-고치기)에 따라 고칩니다. CI는 파일을 고치지 않습니다. 워크플로는
저장소를 읽기만 할 수 있기 때문입니다.

Python 작업은 이름에 구성 요소와 Python 버전이 있고, 하나가 실패해도 나머지 일곱 개는 멈추지
않습니다. 그래서 실패한 작업들의 이름을 보면 어느 구성 요소와 어느 Python 버전에 문제가 있는지 알 수
있습니다. 예를 들어 `analytics (Python 3.14)`가 실패하고 `analytics (Python 3.11)`이 통과하면 문제는
Python 3.14에서만 나타납니다.

검사가 사용자의 PC에서는 통과하는데 CI에서는 실패할 수 있으며, 흔한 이유는 둘입니다:

- 사용자의 PC에서는 Python 구성 요소마다 `.venv`에 있는 Python 버전으로만 실행되지만, CI는 Python
  3.11과 Python 3.14에서 모두 실행합니다. 그 Python 버전이 없으면 먼저 설치합니다. 그다음 그
  버전으로 `.venv`를 다시 만들고(예: `py -3.14 -m venv --clear .venv`),
  [3단계](#3-python-가상-환경-만들기)처럼 패키지를 설치합니다.
- CI는 실행될 때마다 ruff, mypy, pytest의 최신 버전을 설치하므로, 예를 들어 ruff의 새 버전이
  사용자의 PC에 있는 옛 ruff가 보고하지 않는 문제를 보고할 수 있습니다. 그 구성 요소의 `.venv`에서
  `.venv\Scripts\pip install -U -e ".[dev]"`로 도구를 올립니다.

## CI 밖에서 실행하는 것

MQL5 테스트는 CI에서 실행되지 않습니다. MQL5 컴파일러는 MetaTrader 5 터미널과 함께 설치되고,
테스트는 실행 중인 터미널 안에서 실행되기 때문입니다. 테스트는 `Build_MQL5.ps1`로 빌드하고 터미널의
차트에서 실행합니다. 브로커가 필요한 테스트는 실제 브로커 대신 스텁(stub)을 쓰므로, 터미널에
로그인한 계좌의 주문과 포지션을 읽지도 바꾸지도 않습니다. 순서는 다음과 같습니다:

1. 저장소 루트에서 [`Build_MQL5.ps1`](../scripts/Build_MQL5.ps1)을 실행하고, 테스트의 진입 파일
   `tests\Scripts\Run_Tests`를 `mt5-tools` 폴더 기준 경로로 줍니다:

   ```powershell
   .\scripts\Build_MQL5.ps1 tests\Scripts\Run_Tests
   ```

   스크립트는 터미널과 함께 설치되는 편집기이자 컴파일러인 MetaEditor로 프로그램을 빌드하고, 빌드한
   프로그램을 터미널의 데이터 폴더에 복사합니다. MetaEditor의 경로는 `-metaeditor` 매개변수나
   `MT5_METAEDITOR_PATH`에서, 데이터 폴더는 `-terminal_data`나 `MT5_TERMINAL_DATA_PATH`에서
   읽습니다.
2. 터미널의 차트에서 `Run_Tests` 스크립트를 실행합니다. 스크립트는 테스트 클래스마다의 결과와 합계를
   터미널의 Experts 로그에 출력합니다.
3. 코드를 고친 뒤에는 테스트를 다시 실행하기 전에 다시 빌드합니다.

문제가 생기면 스크립트의 출력이나 Experts 로그에 다음 가운데 하나가 보입니다:

- 두 매개변수와 두 환경 변수의 이름을 적은 메시지: 스크립트가 MetaEditor나 데이터 폴더를 찾지 못한
  것입니다. 빠진 경로를 매개변수나 환경 변수로 줍니다.
- 컴파일 오류와 `Compiling tests\Scripts\Run_Tests failed` 줄: 빌드가 실패한 것입니다. 오류를 고치고
  다시 빌드합니다.
- 결과의 마지막 줄 `Built <time> | Ran <time>`에서 `Built` 시각이 마지막으로 빌드한 시각보다 앞설
  때: 터미널이 이전에 빌드한 `Run_Tests`를 실행한 것입니다. 마지막 빌드가 실패하지 않았는지
  확인합니다. PC에 터미널이 여럿이면, 빌드가 프로그램을 복사한 데이터 폴더가 `Run_Tests`를 실행한
  터미널의 데이터 폴더인지도 확인합니다.
- 지표 테스트와 이력 읽기 테스트만 실패함: 이 테스트들은 차트 종목의 일봉 가격 이력으로 기대값을
  계산하므로, 일봉 이력이 2025년 12월까지 거슬러 올라가는 종목에서만 통과합니다. 그런 종목의
  차트에서 `Run_Tests`를 다시 실행합니다.

테스트를 빌드하고 실행하는 자세한 방법은
[MetaTrader 5 도구 README의 Tests](../mt5-tools/README.md#tests)와 같은 README의
[Building](../mt5-tools/README.md#building)에 있습니다.

## 테스트 쓰기

각 구성 요소는 자기 폴더에 테스트를 두며, 터미널, 네트워크, 시계를 대신하는 테스트 더블(test
double)도 같은 폴더에 둡니다. 새 테스트도 이 테스트 더블을 다시 써서 터미널이나 시세 출처에 연결하지
않게 합니다. 기존 테스트가 무엇을 검사하는지는 각 항목의 링크가 가리키는 절에 있습니다:

- 신호 서비스 (`tests`,
  [신호 서비스 README의 Tests](../signal-pipeline/signal-service/README.md#tests)): MetaTrader 5
  피드는 `MetaTrader5` 모듈, 시계, 기다리는 함수를 인자로 받고, Bybit 피드는 가져오는 함수와
  연결하는 함수를 받습니다. 테스트는 `tests/fake_mt5.py`와 `tests/fake_bybit.py`의 페이크를
  넘깁니다.
- 데스크 (`tests`, [데스크 README의 Tests](../signal-pipeline/trading-desk/README.md#tests)):
  `build(settings, strategies, api)`는 `MetaTrader5` 모듈을 `api`로 받습니다. 테스트는
  `tests/fake_mt5.py`의 `FakeMt5`를 넘기고(이 페이크는 주문 요청을 모두 기록합니다), Flask의 테스트
  클라이언트로 신호를 보냅니다.
- 분석 (`tests`, [분석 README의 Tests](../signal-pipeline/analytics/README.md#tests)): 함수들은
  `MetaTrader5` 모듈을 인자로 받고, 테스트는 지어낸 거래 몇 개를 담은 `FakeHistory`를 넘깁니다.
- 알림 서비스 (`tests/NotificationService.Tests`,
  [알림 서비스 README의 Tests](../signal-pipeline/notification-service/README.md#tests)): 서비스는
  알림을 `IToastSource`로, 시계를 `TimeProvider`로 받고, `HttpClient`는 호출하는 쪽에서 받습니다.
  `Fakes.cs`에 `FakeToastSource`와 `FakeDesk`가 있습니다. `FakeDesk`는 요청을 모두 기록하는
  handler입니다.
- Pine 린트 (`tests`, [Pine README의 Tests](../pine/README.md#tests)): 테스트마다 작은 Pine
  스크립트를 임시 폴더에 쓰고 그 스크립트에 린트를 실행합니다.
- PowerShell 스크립트 (`scripts/tests`,
  [scripts README의 Testing the scripts](../scripts/README.md#testing-the-scripts)): 테스트가 있는
  스크립트마다 Pester 파일 `<script>.Tests.ps1`이 하나씩 있습니다. 감시 스크립트
  `Start_Pipeline.ps1`과 로그 보기 스크립트 `Watch_Logs.ps1`은 끝없는 루프를 실행합니다. 그래서 이
  둘의 테스트는 두 스크립트에서 함수만 읽습니다. 프로세스, 알림, 상태 확인 요청은 Pester mock이
  대신합니다.
- MQL5 (`mt5-tools/tests/Include/Test`,
  [MetaTrader 5 도구 README의 Tests](../mt5-tools/README.md#tests)): 이 프로젝트의 테스트
  프레임워크입니다. 브로커가 필요한 테스트는 `Null_API`, `Position_Stub` 같은 스텁으로 `api`를
  채웁니다. 새 테스트 클래스는 `tests/Scripts/Run_Tests.mq5`에 include하고 그 파일의 `results`
  배열에 `run(detail)` 호출을 더해야 실행됩니다.

비밀 스캔은 테스트도 읽습니다. 그러므로 테스트에 쓰는 가짜 키, 비밀번호, 토큰은 `fake-api-key`처럼
진짜로 보이지 않게 씁니다.

신호의 형식이나 데스크의 주문을 바꾸면 [계약 파일](#계약-파일)의 예시도 필요하고, 새 전략에는
[전략 표](#전략-표)의 표들이 필요합니다.

## 도구 버전과 업데이트

이 절은 도구의 버전을 바꿀 때 봅니다. `ci.yml`은 gitleaks와 clang-format의 버전을
`GITLEAKS_VERSION`과 `CLANG_FORMAT_VERSION`으로, PSScriptAnalyzer와 Pester의 버전을
`-RequiredVersion`으로 고정합니다. 이 도구를 새 버전으로 옮기려면 `ci.yml`에서 버전을 바꾸고,
사용자의 PC에도 같은 버전을 설치합니다.

나머지 도구는 최신 릴리스를 따르므로 바꿀 것이 없습니다. CI는 ruff, mypy, pytest를 최신 버전으로,
.NET SDK를 10.0의 최신 릴리스로, Python을 3.11과 3.14 각각의 최신 릴리스로 설치합니다.

[Dependabot](../.github/dependabot.yml)은 구성 요소의 패키지와 워크플로의 액션을 올리는 풀
리퀘스트를 엽니다. 한 달에 한 번, 의존성 종류(Python 패키지, NuGet 패키지, GitHub Actions)마다 그
종류의 minor와 patch 업데이트를 묶은 풀 리퀘스트를 하나씩 엽니다. major 업데이트는 업데이트마다 풀
리퀘스트를 따로 엽니다. `Microsoft.Extensions.*`의 major 업데이트는 제안하지 않습니다. 이 패키지의
major 버전은 알림 서비스가 쓰는 .NET 버전을 따르기 때문입니다.

CI는 Dependabot의 풀 리퀘스트도 다른 변경처럼 검사합니다. 이런 풀 리퀘스트의 검사가 실패하면
[실패한 검사 고치기](#실패한-검사-고치기)에 따라 고칩니다.
