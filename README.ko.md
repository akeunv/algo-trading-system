# Algo Trading System

[English](README.md) | 한국어

[![CI](https://github.com/akeunv/algo-trading-system/actions/workflows/ci.yml/badge.svg)](https://github.com/akeunv/algo-trading-system/actions/workflows/ci.yml)

Windows PC 한 대에서 실행되는 개인 알고리즘 트레이딩 시스템입니다. 구성은 두 부분입니다. 하나는
시세를 보고 주문을 내는 신호 파이프라인이고, 다른 하나는 MetaTrader 5 안에서 실행되는 그리드 매매
도구입니다. MetaTrader 5는 브로커와 연결되는 매매 플랫폼이고, 그리드 매매는 일정한 가격 간격으로
주문을 깔아 두는 방식입니다.

이 시스템은 사람이 지켜보지 않아도 전략을 정해진 규칙대로 실행합니다. 전략은 나머지 코드와 똑같이
테스트하고, 그리드의 입력값은 과거 시세로 시뮬레이션해서 고릅니다.

> **고지:** 이 저장소는 교육과 포트폴리오 목적으로만 공개합니다. 투자 조언이 아닙니다. 여기에 있는 어떤 내용도
> 금융 상품의 매수나 매도를 권하지 않습니다. 매매에는 손실의 위험이 따릅니다. 소프트웨어는 어떠한 보증도 없이
> 있는 그대로 제공되며, 실행하는 사람은 스스로 책임을 집니다.

이 저장소가 보여 주는 것은 매매 성과가 아니라 시스템의 설계, 테스트, 운영입니다. 코드는 Python, .NET
10의 C#, MQL5, PowerShell로 되어 있고, TradingView용 스크립트는 Pine Script입니다.

이 저장소는 2024년 3월부터 만들며 써 온 비공개 프로젝트를 공개용으로 정리한 사본입니다. 자세한
내용은 [이 저장소에 대하여](#이-저장소에-대하여)에 있습니다.

## 주요 특징

- **밖으로 열린 네트워크 포트 없음.** 요청을 받는 구성 요소는 주문을 내는 트레이딩 데스크(이하
  데스크) 하나뿐이며, 데스크는 기본 설정에서 같은 PC 안의 요청만 받습니다.
- **사람 없이 운영.** 데스크나 신호 서비스가 멈추거나 응답하지 않으면 감시 스크립트가 다시 시작하고,
  같은 PC에 Windows 알림으로 경고를 띄웁니다.
- **브로커 없이 테스트.** 테스트 더블(test double)이 MetaTrader 5와 시세 출처를 대신합니다.
- **실거래, 시뮬레이션, 테스트에 같은 엔진.** 그리드 전략은 세 곳에서 코드를 고치지 않고 그대로
  실행됩니다.
- **변경마다 검사.** CI가 서식 검사, 테스트, 비밀 스캔을 실행하며, Python과 .NET 코드에는 줄
  커버리지 기준 90%가 있습니다.

## 동작 방식

아래 녹화는 데모 계좌에서 실행한 신호 파이프라인을 보여 주며, 움직임이 없는 시간은 잘라 냈습니다. 두
이동평균선이 교차한 뒤 캔들(candle, 차트의 가격 막대 하나)이 마감되면 이동평균선 교차(Moving Average
Line Cross, MALC) 전략이 새 방향을 내고, 데스크가 포지션을 반대 방향으로 바꿉니다. 왼쪽 창은
MetaTrader 5 터미널(이하 터미널)로, 차트와 열린 포지션을 보여 줍니다. 오른쪽 창은 콘솔 창입니다. 위
칸에서는 감시 스크립트가 실행 중이며, 데스크와 신호 서비스는 이 감시 스크립트가 띄운 창 없는
백그라운드 프로세스로 실행됩니다. 아래 두 칸은 이 두 서비스의 로그를 실시간으로 보여 줍니다.

![금 차트에서 신호 서비스가 MALC 신호를 보내고 데스크가 포지션을 반대 방향으로 바꾸는 모습](docs/images/signal-pipeline-demo.gif)

신호 파이프라인과 그리드 도구는 모두 같은 터미널을 거쳐 동작합니다. 아래 구성도에서 실선은 기본
구성이고, 점선은 골랐을 때만 쓰는 선택 부분입니다:

```mermaid
%%{init: {"flowchart": {"curve": "linear"}}}%%
flowchart LR
    PMD["Public market data<br/>e.g. Bybit"]
    MT5["MetaTrader 5 terminal"] -- "candles" --> FS{{"Feed selection<br/>set in config"}}
    PMD -. "candles" .-> FS
    FS -- "closed candles" --> SS["Signal service<br/>Python"]
    SS -- "POST /order<br/>127.0.0.1 by default" --> TD["Trading desk<br/>Python, Flask"]
    APP["Source app"] -. "Windows notification" .-> NS["Notification service<br/>.NET"]
    NS -. "POST /order" .-> TD
    TD -- "MetaTrader5 package" --> MT5
    MT5 -- "trade history" --> AN["Analytics notebook<br/>Python, Jupyter"]
    MT5 --- TOOLS["Grid engine, simulator,<br/>panel and EAs<br/>MQL5"]
```

### 신호 파이프라인

신호는 다섯 단계를 거쳐 캔들에서 주문이 됩니다:

1. 신호 서비스가 시세 출처에서 마감된 캔들을 읽습니다. 기본 시세 출처는 터미널입니다.
2. 신호 서비스의 각 전략은 최근 캔들을 보고 `BUY`나 `SELL` 같은 방향을 내거나, 아무 방향도 내지
   않습니다.
3. 신호 서비스는 나온 방향을 작은 JSON 메시지에 담아 데스크로 보냅니다.
4. 데스크는 신호를 브로커의 현재가와 전략 표에 대조해 검사합니다. 전략 표는 매매해도 되는 전략과 그
   수량, 청산 설정을 적은 설정 파일입니다. 그다음 이 표대로 주문을 내거나 포지션을 닫습니다.
5. 분석 노트북은 실행되면 터미널에서 닫힌 거래를 읽어 전략들을 비교합니다.

선택해서 쓰는 알림 서비스는 이벤트를 Windows 알림으로만 보여 주는 데스크톱 앱도 데스크에 신호를 보낼
수 있게 합니다. 알림 서비스는 같은 PC에서 그 앱의 알림을 읽고, 신호가 담긴 알림을 신호 서비스와 같은
JSON 메시지로 바꿔 데스크에 보냅니다. 그래서 그 앱은 데스크에 직접 연결하지 않습니다. 그 앱의 신호를
인터넷에서 닿는 엔드포인트가 아니라 알림으로 받는 이유는 [설계 결정](#설계-결정)의 "들어오는
엔드포인트 없음"에서 설명합니다.

### 그리드 도구

그리드 도구는 신호 파이프라인의 주문 경로에 있지 않고, 터미널 안에서 실행되며 직접 주문을 냅니다.
아래 녹화도 데모 계좌의 터미널에서 실행한 `Grid_Auto`를 보여 줍니다. `Grid_Auto`는 그리드 전략을
실행하는 EA(Expert Advisor, MetaTrader 5 안에서 매매하는 프로그램)입니다. 녹화의 입력값은 주문
수(`Count`) 5, 간격(`Gap A`) 2달러입니다. 이 입력값으로 `Grid_Auto`는 현재가 아래에 2달러 간격으로
매수 주문 다섯 개를 내고, 체결된 주문의 자리는 새 주문이 채웁니다. 포지션이 열리거나 닫힐 때마다
열린 포지션 모두의 익절가(take profit)를 다시 정합니다. 익절가는 시세가 그 가격에 닿으면 포지션이
이익을 확정하고 닫히는 가격입니다.

![금 차트에서 Grid_Auto가 매수 지정가 주문으로 그리드를 깔고 체결되는 대로 포지션을 관리하는 모습](docs/images/grid-auto-demo.gif)

간격 같은 입력값은 시뮬레이터로 고릅니다. 시뮬레이터는 데이터베이스에 저장한 캔들을 대상으로, 실행할
때 입력값으로 정해 둔 후보 값의 모든 조합을 시뮬레이션하고 그 결과를 다른 데이터베이스에 남깁니다.
아래 구성도는 터미널의 시세 기록이 캔들 데이터베이스와 시뮬레이터를 거쳐 `Grid_Auto`의 입력값이
되기까지를 보여 줍니다. 점선으로 이은 그리드 엔진과 그리드 전략은 시뮬레이터와 `Grid_Auto`가 함께
쓰는 코드입니다:

```mermaid
flowchart LR
    H["Price history<br/>in MetaTrader 5"] --> W["Candle_Write"] --> C[("Candles<br/>SQLite")]
    C --> S["Simulation_Grid<br/>every input combination"]
    S --> R[("Results<br/>SQLite")]
    R -- "chosen inputs" --> G["Grid_Auto<br/>on a live chart"]
    E["Grid engine and<br/>grid strategy"] -.-> S
    E -.-> G
```

신호 파이프라인과 그리드 도구의 자세한 설명은 [구조](docs/architecture.ko.md) 문서에 있습니다.

## 구성 요소

아래 표는 구성 요소마다 하는 일과 쓴 기술을 보여 줍니다. 구성 요소의 이름은 설치 방법과 세부 내용을
담은 그 구성 요소의 README로 이어집니다:

| 구성 요소 | 하는 일 | 쓴 기술 |
|---|---|---|
| [신호 서비스](signal-pipeline/signal-service/README.md) | 마감된 캔들을 읽고, 자신이 실행하는 전략의 신호를 데스크로 보냅니다 | Python |
| [트레이딩 데스크](signal-pipeline/trading-desk/README.md) | 신호마다 검사하고 MetaTrader 5에 주문을 냅니다 | Python, Flask, MetaTrader5 package |
| [알림 서비스](signal-pipeline/notification-service/README.md) | 선택해서 쓰며, 데스크톱 앱의 Windows 알림에서 신호를 읽어 데스크로 보냅니다 | .NET 10, C# |
| [분석](signal-pipeline/analytics/README.md) | 거래 기록을 읽어 전략들을 나란히 비교합니다 | Python, pandas, Jupyter |
| [Pine 스크립트](pine/README.md) | TradingView의 strategy tester에서 과거 데이터로 전략을 시험하고, 차트에 지표를 그리며, 스크립트의 서식을 린트합니다 | Pine Script v6, Python |
| [MetaTrader 5 도구](mt5-tools/README.md) | 그리드 엔진, 시뮬레이터, 트레이딩 패널, 그 밖의 EA와 그 테스트를 담습니다 | MQL5 |
| [스크립트](scripts/README.md) | Windows에서 시스템을 빌드하고, 테스트하고, 실행하고, 감시합니다 | PowerShell |

그리드 매매를 빼면, 전략은 추세, 모멘텀, 돌파, 거래량, 거래 시간대에 바탕을 둡니다. 신호 서비스는
파이프라인에서 전략 2개를 실행합니다. MetaTrader 5 도구에서는 그리드 도구 녹화에 나온 `Grid_Auto`가
그리드 전략 8개 가운데 `Grid_Substitution`을 실행합니다. 그리드 전략은 따로 실행되는 프로그램이
아니라 그리드 엔진의 주문 규칙을 정하는 코드입니다. MetaTrader 5 도구에는 이 밖에도 EA 18개가
있습니다. Pine 스크립트의 전략 12개는 TradingView의 strategy tester에서 과거 데이터로 시험하는
것으로, 실제 주문을 내지 않습니다. 각 전략의 설명은 해당 구성 요소의 README에 있습니다.

<details>
<summary>전략 이름</summary>

- **신호 서비스:** Moving Average Line Cross (MALC), RSI Buy (RSB).
- **Pine (과거 데이터 시험용):** Alpha Volume (AVS), Bullish Overnight Hold (BOH), EMA Plus RSI
  (EPR), Hull Trend (HTS), Intraday Momentum Cross (IMC), Moving Average Line Cross (MALC), Open
  Range Breakout (ORB), RSI Buy (RSB), RSI Divergence (RSD), Session Technical Rating (STR),
  Stochastic RSI (SRS), Super Trend (STS).
- **그리드 전략:** `Grid`, `Grid_Angle`, `Grid_Light`, `Grid_Linear`, `Grid_Percent`,
  `Grid_Substitution`, `Grid_Trend`, `Camarilla`.
- **그 밖의 EA:** `ATR_Breakout`, `Burst`, `Grid_Dynamic`, `Grid_Manual`, `Grid_RSI`,
  `Inside_Bar_Bull`, `MA_Line_Cross`, `Supertrend_*`, `Trend_Follower`, `VWAP_*`, `Wave`.

</details>

<br>

`Trading_Panel`은 수동 매매에 쓰는 패널을 차트에 띄웁니다. 패널에는 돌파, 그리드, 지정가, 시장가
주문을 내는 탭과, 대기 주문과 열린 포지션을 관리하는 탭 두 개가 있습니다:

<p>
  <img src="docs/images/trading-panel/grid.png" alt="트레이딩 패널의 그리드 탭" width="300" height="218">
  <img src="docs/images/trading-panel/market-order.png" alt="트레이딩 패널의 시장가 탭" width="300" height="218">
</p>

## 설계 결정

**직접 만든 신호 서비스.** 전략의 판단은 곧 실제 주문으로 이어지므로, 전략도 나머지 코드와 똑같이
테스트하고 리뷰할 수 있어야 합니다. 그래서 신호 서비스와 그 전략을 이 저장소에 Python 코드로 두고,
테스트용으로 만든 캔들을 넣어 전략이 내는 방향을 테스트합니다. 또 신호 서비스는 언제 매매할지만
정하고, 수량과 청산 설정, 가격 검사는 데스크에 맡기므로, 신호 서비스와 데스크 가운데 한쪽을 고쳐도
다른 쪽의 코드는 바꾸지 않아도 됩니다.

**인터페이스 하나로 분리한 시세 출처.** 시세는 기본으로 터미널에서 읽지만 Bybit의 공개 시세로 바꿀
수 있고, 앞으로 다른 출처가 늘어날 수도 있습니다. 그래서 신호 서비스의 core는 `CandleFeed`
인터페이스로만 캔들을 요청하고, 시세 출처의 코드를 import하지 않습니다. 새 출처를 더하려면 어댑터
하나를 만들고, 이 어댑터는 기존 출처와 같은 피드 테스트를 통과해야 합니다. 모든 모듈의 import를
검사하는 테스트는 core가 어댑터를 import하지 않는지 확인합니다.

**플러그인 전략.** 각 전략은 상태를 두지 않는 작은 클래스로, 최근 캔들을 받아 방향을 냅니다. 전략이
상태를 두지 않으므로 입력값과 캔들이 같으면 결과도 늘 같습니다. 그래서 테스트는 피드나 데스크 없이
테스트용으로 만든 캔들을 넣어 전략을 검사할 수 있습니다. 신호 서비스는 `strategies.toml`에 적은
전략을 실행하며, 이 파일에는 전략마다 종류(kind)와 입력값을 적습니다. 종류는 `MALC`처럼 전략
클래스를 가리키는 짧은 이름이고, 서비스는 코드 안에 정해 둔 클래스 목록에서 이 이름을 찾습니다.
그래서 `strategies.toml`로는 이 목록에 있는 클래스만 고를 수 있고, 다른 코드는 불러올 수 없습니다.
새 전략을 더하려면 그 목록에 클래스 하나를 넣습니다. 자세한 방법은 신호 서비스 README의
[Strategies](signal-pipeline/signal-service/README.md#strategies)에 있습니다.

**들어오는 엔드포인트 없음.** PC 밖에서 신호를 받으려면 인터넷에서 닿는 엔드포인트가 있어야 하고, 그
엔드포인트에는 인증, TLS, 위조 요청 방어, 업데이트, 모니터링이 따라야 합니다. 이 시스템은 실제
주문을 다루므로, 인터넷에서 닿는 엔드포인트를 열지 않고 모든 신호를 PC 안에서 받습니다. 다른 앱의
신호는 대신 Windows 알림으로 들어오며, 자세한 내용은 보안 설계의
[들어오는 엔드포인트 없음](docs/security-design.ko.md#들어오는-엔드포인트-없음)에 있습니다.

**그리드 전용 시뮬레이터.** 간격 같은 그리드 입력값은 저장해 둔 같은 캔들로 몇 가지 후보 값의 모든
조합을 시험해 비교한 뒤 고릅니다. 시뮬레이터는 이 조합을 모두 시뮬레이션하고, 조합마다 결과를 한
표에 한 행씩 남깁니다. 이때 시뮬레이터는 실거래와 같은 그리드 엔진과 전략 코드를 실행합니다. 현재
가격은 저장한 캔들에서 읽고, 실제 브로커 대신 주문과 포지션을 메모리에 두는 가상 브로커를 씁니다.
그래서 시뮬레이터에서 고른 입력값은 실거래에서도 시뮬레이터가 실행한 바로 그 코드에 쓰입니다.

**로컬에만 두는 데이터.** 브로커의 캔들은 약관상 공유할 수 없는 경우가 많으므로, 시뮬레이터는 캔들
기록과 시뮬레이션 결과를 저장소 밖의 SQLite 데이터베이스에 둡니다. 계좌 정보는 git이 무시하는 설정
파일이나 환경 변수에서 읽고, 비밀번호는 터미널에만 둡니다.

## 빌드와 실행

실행 환경은 Windows 10이나 11, 그리고 계좌에 로그인한 터미널입니다. 파이프라인은 Python 3.11
이상에서 실행되며, 알림 서비스를 쓰거나 로컬 검사를 모두 실행하려면 .NET 10 SDK도 있어야 합니다.
설정은 각 구성 요소 폴더의 예시 파일(`config.example.toml` 등)을 복사해 만들며, 복사한 파일은 git이
무시합니다.

일상적인 작업은 저장소 루트에서 PowerShell [스크립트](scripts/README.md)로 합니다:

```powershell
.\scripts\Test_Pipeline.ps1                             # CI와 같은 검사
.\scripts\Start_Pipeline.ps1                            # 데스크와 신호 서비스를 실행하고, 멈추면 다시 시작
.\scripts\Register_Pipeline_Task.ps1                    # 사용자가 로그인하면 파이프라인을 시작
.\scripts\Stop_Pipeline.ps1                             # 백그라운드에서 실행 중인 파이프라인을 멈춤
.\scripts\Build_MQL5.ps1 grid-auto\Experts\Grid_Auto    # MQL5 프로그램 하나를 컴파일해 터미널에 넣음
```

설치, 로그, 문제가 생겼을 때 할 일은 [운영](docs/operations.ko.md) 문서에 있습니다.
[그리드 도구 사용법](docs/using-grid-tools.ko.md)은 가격 범위를 고르는 일부터 열린 포지션을 관리하는
일까지 그리드 도구를 쓰는 순서를 안내합니다.

## 테스트와 CI

각 구성 요소의 테스트는 브로커와 바깥 서비스를 페이크(fake)나 스텁(stub)으로 대신합니다. 그래서 어떤
테스트도 거래 계좌의 주문과 포지션을 읽지도 바꾸지도 않습니다. 아래 표는 테스트의 종류마다 확인하는
것과 테스트가 실행되는 곳을 보여 줍니다:

| 테스트 | 확인하는 것 | 실행되는 곳 |
|---|---|---|
| Python 구성 요소 | 신호 서비스, 데스크, 분석, Pine 린트의 동작. MetaTrader 5와 시세 출처는 페이크가 대신합니다 | CI와 로컬 |
| 알림 서비스 | Windows 알림에서 신호를 읽어 데스크로 보내는 동작. 알림은 페이크가 대신합니다 | CI와 로컬 |
| 구성 요소 사이의 계약 | 신호 서비스, 알림 서비스, 데스크가 같은 예시 신호 파일을 다룰 수 있는지, 신호 서비스가 실행하는 전략이 모두 데스크의 전략 표에 있는지 | CI와 로컬 |
| PowerShell | 모든 스크립트의 린트, 감시 스크립트와 예약 작업의 동작 | CI와 로컬 |
| MQL5 | 그리드 엔진, 지표, 그리드 전략, 시뮬레이터의 동작 (테스트 묶음 32개). 브로커는 스텁이 대신합니다 | 터미널에서만 |

CI가 실행하지 않는 테스트는 MQL5 테스트뿐입니다. MQL5 컴파일러와 테스트는 터미널 안에서 실행되기
때문입니다. CI는 MQL5 코드의 서식만 검사하며, 터미널에서 MQL5 테스트를 실행하는 방법은 테스트와 CI
문서의 [CI 밖에서 실행하는 것](docs/testing.ko.md#ci-밖에서-실행하는-것)에 있습니다.

[GitHub Actions](.github/workflows/ci.yml)는 `main`에 푸시(push)할 때와 풀 리퀘스트(pull request)가
열리거나 갱신될 때마다 CI를 실행합니다. Dependabot이 한 달에 한 번 풀 리퀘스트로 제안하는 의존성
업데이트에도 CI가 실행됩니다. CI는 표에서 CI로 표시한 테스트 말고도 Python, C#, MQL5, PowerShell
코드의 서식과 Python 코드의 타입을 검사하고, git 기록에서 비밀을 찾습니다. CI는 Python 테스트를
3.11과 3.14 두 버전에서 모두 실행합니다. 또 애플리케이션 코드의 줄 커버리지가 90%보다 낮으면
실패합니다. 커버리지는 Python 구성 요소와 알림 서비스마다 따로 계산합니다. .NET과 PowerShell 작업은
Windows에서 실행되고, 나머지 작업은 Ubuntu에서 실행됩니다. Python 테스트는 Windows에만 설치되는
`MetaTrader5` 패키지 대신 페이크를 쓰므로 Ubuntu에서도 실행됩니다. 같은 검사를 로컬에서 실행하는
방법과 실패를 고치는 방법은 [테스트와 CI](docs/testing.ko.md) 문서에 있습니다.

릴리스하는 구성 요소는 신호 서비스와 데스크 둘뿐이고, 태그도 구성 요소마다 따로 붙입니다. 릴리스는
CI가 아니라 따로 있는 [릴리스 워크플로](.github/workflows/release.yml)가 맡습니다.
`signal-service-v1.0.0` 같은 태그를 푸시하면 이 워크플로가 태그를 그 구성 요소의 `pyproject.toml`에
적힌 버전과 대조하고, 테스트를 다시 실행한 뒤, wheel(설치할 수 있는 Python 패키지)을 GitHub 릴리스에
붙입니다. 저장소에 쓰기 권한이 있는 워크플로는 이 릴리스 워크플로뿐입니다.

## 제약

- Windows 전용입니다. `MetaTrader5` 패키지는 Windows의 터미널이 있어야 동작하고, 알림 서비스는
  Windows 알림을 읽습니다.
- 파이프라인은 사용자 세션에서 계좌에 로그인한 터미널이 켜져 있어야 동작합니다.
- 터미널이 아닌 시세 출처는 모든 나라에서 쓸 수 있는 것은 아니며, 그 데이터를 자동 매매에 써도
  되는지는 그 출처의 약관이 정합니다.
- 보안 설계는 기본 구성, 곧 시스템 전체가 개인 PC 한 대에서 실행되고 데스크가 그 PC 안의 요청만 받는
  구성만 다룹니다. 이 구성에서 시스템은 로그인한 사용자의 프로그램을 신뢰합니다. 자세한 내용은 보안
  설계의 [가정](docs/security-design.ko.md#가정)에 있습니다.

## 감사의 글

시스템 전체의 토대는 MetaQuotes의 MetaTrader 5와 MQL5 언어입니다. Pine 스크립트는 TradingView용이고,
신호 서비스는 Bybit의 공개 시세를 읽을 수 있습니다. 코드는 Flask, Waitress, pandas, Jupyter, .NET,
Microsoft.Extensions를 쓰고, 검사에는 pytest, coverage.py, ruff, mypy, xUnit, coverlet,
clang-format, PSScriptAnalyzer, Pester, gitleaks, GitHub Actions를 씁니다. 이 도구와 서비스를 만들고
관리하는 분들께 감사드립니다.

## 이 저장소에 대하여

공개하기 전에 비공개 프로젝트에서 비밀 정보, 계좌 정보, 브로커 데이터를 지웠습니다. MQL5 표준
라이브러리 파일과 커뮤니티 스크립트 같은 외부 코드는 넣지 않았습니다. git 기록은 그 정리 시점부터
시작하므로 그 전의 개발 과정은 보이지 않습니다.

MetaTrader와 MQL5는 MetaQuotes Ltd.의 등록 상표입니다. TradingView와 Bybit는 각 소유자의 상표입니다.
이 프로젝트는 MetaQuotes, TradingView, Bybit, 그 밖의 어떤 브로커와도 제휴 관계가 없으며, 이들의
보증이나 후원을 받지 않습니다.

## 라이선스

[MIT](LICENSE). 라이선스 원문은 영어로 된 `LICENSE` 파일입니다.
