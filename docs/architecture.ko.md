# 구조

[English](architecture.md) | 한국어

이 시스템은 같은 MetaTrader 5 터미널(이하 터미널)에서 만나는 두 부분으로 이루어집니다. 첫째는 신호
파이프라인(signal pipeline)으로, 사람이 키보드 앞에 없어도 마감된 캔들(closed candle)을 주문으로
바꿉니다. 이 파이프라인에서는 Python으로 쓴 신호 서비스(signal service)가 캔들을 읽고, 자기 전략들의
신호를 트레이딩 데스크(trading desk)로 보냅니다. 트레이딩 데스크는 터미널에 주문을 내는 작은 로컬 웹
서비스입니다. 둘째 부분은 터미널 안에서 실행되는 MetaTrader 5 도구들입니다. 주문의 그리드(grid)를
깔고 관리하는 그리드 엔진, 그 시뮬레이터, 트레이딩 패널, 그 밖의 전략 EA(Expert Advisor)가 여기에
속합니다. [Pine 스크립트](../pine/README.md)는 TradingView 차트와 strategy tester를 위해 쓴 것이라
어느 부분에도 속하지 않습니다.

이 문서는 구성 요소들이 어떻게 이어지는지를 설명합니다. 곧 각 구성 요소가 다음 구성 요소에 무엇을
넘기는지, 그리고 같은 코드가 어디에서 어떻게 다르게 실행되는지입니다. 각 구성 요소의 안쪽 동작은 그
구성 요소의 README가 설명합니다.

기본 설정에서는 모든 것이 Windows 기계 한 대에서, 로그인한 사용자의 세션 안에서 실행되고, 어느 구성
요소도 기계 밖에서 오는 연결을 기다리지 않습니다. 기본 설정에서 기계 밖으로 나가는 연결은 MetaTrader
5 터미널이 자기 브로커(broker)에 잇는 연결 하나뿐입니다. 신호 서비스의 설정에서 Bybit 같은 공개 시세
출처를 고르면, 신호 서비스도 그 출처에 연결합니다. 데스크의 주소를 기본값 `127.0.0.1`이 아닌 다른
값으로 바꾸면 무엇이 달라지는지는 보안 설계의
[밖으로 열린 네트워크 포트 없음](security-design.ko.md#밖으로-열린-네트워크-포트-없음)이 설명합니다.

아래 구성도는 시스템 전체를 보여 줍니다. 신호 서비스 설정의 피드 선택(feed selection)이 캔들 출처
하나를 고르고(기본은 터미널), 마감된 캔들만 서비스의 전략에 닿습니다. 안쪽 상자에는 감시
스크립트(supervisor) `Start_Pipeline.ps1`이 시작하고 다시 시작하는 것들이 있습니다. 피드 선택을 가진
신호 서비스, 알림 서비스, 데스크입니다. 실선은 기본 경로입니다. 점선은 선택 경로로, 설정이나 감시
스크립트의 `-sources` 매개변수에서 골랐을 때만 쓰입니다. `-sources`는 아래 "계속 실행하기"에서
설명합니다.

```mermaid
%%{init: {"flowchart": {"curve": "linear"}}}%%
flowchart LR
    PMD["Public market data<br/>e.g. Bybit"]

    subgraph PC["Windows machine"]
        subgraph SUP["Run by Start_Pipeline.ps1"]
            FS{{"Feed selection<br/>set in config"}}
            SS["Signal service<br/>Python"]
            NS["Notification service<br/>.NET worker"]
            TD["Trading desk<br/>Flask, 127.0.0.1 by default"]
        end
        APP["Source app"]
        AN["Analytics<br/>notebook"]
        MT5["MetaTrader 5 terminal<br/>Grid_Auto, strategy EAs,<br/>trading panel, simulator"]
        DB[("SQLite<br/>candles and results")]
    end

    BRK["Broker"]

    PMD -. "candles" .-> FS
    FS -- "closed candles" --> SS
    SS -- "POST /order" --> TD
    APP -. "Windows<br/>notification" .-> NS
    NS -. "POST /order" .-> TD
    TD -- "MetaTrader5 package" --> MT5
    MT5 -- "candles" --> FS
    MT5 -- "trade history" --> AN
    MT5 <-- "simulator" --> DB
    MT5 <--> BRK
```

## 신호 파이프라인

신호는 네 단계를 거치고, 단계마다 하는 일은 하나입니다. 앞의 두 단계는 신호 서비스 안에서
일어납니다. 피드(feed)가 시세 출처에서 마감된 캔들을 읽고, 전략이 그 캔들로 언제 거래할지 정합니다.
그다음 트레이딩 데스크가 그 신호를 주문으로 만들지, 만든다면 어떤 수량과 청산 조건으로 할지
정합니다. 마지막으로 MetaTrader 5가 주문을 실행합니다.

신호 서비스는 설정에서 고른 시세 출처 하나에서 읽습니다. 기본 출처는 주문을 실행하는 바로 그
터미널이고, 대신 Bybit 같은 공개 출처를 고를 수 있습니다. 아래 구성도는 마감된 캔들
하나가 주문이 되기까지를 따라갑니다.

```mermaid
sequenceDiagram
    participant F as Market data source<br/>(e.g. MetaTrader 5)
    participant S as Signal service
    participant D as Trading desk
    participant M as MetaTrader 5

    F->>S: a closed candle
    S->>S: give each strategy the candles it needs
    S->>S: drop the signal if its candle closed too long ago
    S->>D: POST /order with strategy, direction and price
    D->>D: look up the strategy in strategies.toml
    D->>M: read positions and the current price
    alt entry
        Note over D,M: skip if already in position or the price moved too far
        D->>M: close the opposite side if the strategy trades both, then open
    else close signal
        D->>M: close the positions the signal names
    end
```

**메시지.** 신호 소스(signal source)는 데스크로 신호를 보내는 프로세스입니다. 신호 서비스, 또는
아래에서 설명하는 선택 사항인 알림 서비스입니다. 모든 신호 소스는 데스크에 같은 작은 JSON 메시지를
보내고, 이 메시지가 신호 소스와 데스크 사이의 유일한 계약입니다. 메시지에는 전략 이름, `BUY`나
`CLOSE_BUY` 같은 방향(direction), 그리고 가격이 들어 있습니다. 데스크는 포지션을 열기 전에 이 가격을
브로커의 현재 가격과 비교합니다. 신호 서비스는 신호를 낸 캔들의 종가를 보내고, 알림 서비스는 알림에
가격이 적혀 있으면 그 가격을 보냅니다. 신호 서비스 안에서는 데스크로 보내는 모듈만 메시지를 만들고,
데스크는 메시지가 올 때마다 검사합니다.

이 계약은 [`contract/signals.json`](../signal-pipeline/contract/signals.json)에 예시로도 적혀
있습니다. 예시마다 신호 하나, 그 신호에 대해 데스크에 닿아야 할 요청, 데스크가 내야 할 주문이
있습니다. 신호 서비스, 알림 서비스, 데스크의 테스트가 모두 이 파일을 읽습니다. 그래서 이 세 구성
요소 중 하나가 나머지 둘이 예상하지 못한 방식으로 메시지를 바꾸면 테스트가 실패합니다.

**규칙이 있는 곳.** 전략의 규칙은 신호 서비스용과 데스크용, 두 전략 표에 나뉘어 있습니다. 신호
서비스의 `strategies.toml`에는 전략이 판단하는 데 필요한 것이 있습니다. 판단하는 코드를 고르는
`kind`, 캔들 길이, 입력값입니다. 데스크의 `strategies.toml`에는 데스크가 거래하는 데 필요한 것이
있습니다. 수량, 전략이 매수만 하는지 매도만 하는지 둘 다 하는지, 익절가(take profit)와 손절가(stop
loss), 데스크가 받아들이는 청산 신호입니다. 두 표에 공통된 키는 전략 이름뿐이라, 두 표가 어긋나도
어느 파일에서도 드러나지 않습니다. 그래서 신호 서비스의 테스트 하나가 서비스가 실행하는 전략마다
데스크의 표에 있는지, 그리고 데스크의 표가 그 전략이 보내는 모든 방향을 받아들이는지 확인합니다.

**전략.** 각 전략은 코드에서 `Strategy` 포트(port)라 부르는 인터페이스 하나 뒤에 있는 플러그인이라,
신호 서비스는 모든 전략을 같은 방식으로 부릅니다. 서비스에는 Moving Average Line Cross(MALC)와 RSI
Buy(RSB) 두 전략이 들어 있습니다. MALC는 매수와 매도 진입을 모두 보내고 청산은 데스크에 맡깁니다.
반면 RSB는 매수만 하고 청산 신호를 직접 보냅니다. 신호 서비스 README의
[Strategies](../signal-pipeline/signal-service/README.md#strategies)가 각 전략과, 다른 종류의 전략을
더하는 방법을 설명합니다.

**시세 출처.** 각 피드는 `CandleFeed` 포트라는 인터페이스 하나 뒤에 있는 플러그인이라, 신호 서비스의
나머지 부분은 어느 출처의 캔들이든 같은 방식으로 다룹니다. 서비스에는 피드 세 개가 들어 있습니다.
MetaTrader 5, Bybit의 공개 현물 캔들, 그리고 테스트와 로컬 확인에 쓰는 CSV 재생입니다. 신호 서비스
README의 [Market data sources](../signal-pipeline/signal-service/README.md#market-data-sources)가 각
피드와, 다른 출처를 더하는 방법을 설명합니다.

**선택 사항인 알림 서비스.** 어떤 데스크톱 앱은 사건을 Windows 알림(notification)으로만 알릴 수
있습니다. 알림 서비스는 기계에서 이런 알림을 읽고, 그중 신호를 담은 것을 신호 서비스와 같은 JSON
메시지로 데스크에 보냅니다. 알림 서비스는 전략 규칙을 갖지 않고 네트워크 포트도 열지 않으며, 감시
스크립트는 `-sources` 매개변수에 이 서비스가 있을 때만 시작합니다. 이 경로를 고른 이유는 보안 설계의
[들어오는 엔드포인트 없음](security-design.ko.md#들어오는-엔드포인트-없음)이 설명합니다.

**계속 실행하기.** 감시 스크립트 `Start_Pipeline.ps1`은 데스크와 신호 소스들이 계속 실행되게 합니다.
먼저 데스크를, 그다음 `-sources` 매개변수에 적힌 신호 소스들(기본은 신호 서비스)을 시작하고, 멈춘
프로세스는 다시 시작합니다. 프로세스가 시작한 지 얼마 안 돼 또 멈출 때마다, 감시 스크립트는 다음
시작까지 더 오래 기다립니다. 감시 스크립트는 또 정해진 간격으로 데스크의 `/health` 엔드포인트에
터미널이 연결되어 있는지, 로그인되어 있는지, 자동 매매가 허용되어 있는지 묻고, 데스크가 응답하지
않으면 데스크를 다시 시작합니다. 또 신호 소스가 실행되는 동안 수정 시각을 갱신하는 맥박
파일(heartbeat file)이 더 갱신되지 않으면, 그 신호 소스를 다시 시작합니다. 데스크가 거래할 수
없거나, 신호 소스가 멈추었거나, 어떤 프로세스가 계속 다시 시작되면, 감시 스크립트는 경고(alert)를
냅니다. 이 경고는 기계 밖으로 나가지 않고, 그 기계의 Windows 알림으로 뜹니다. 간격, 재시작 지연, 그
값을 바꾸는 매개변수는 운영 문서의 [시작과 중지](operations.ko.md#시작과-중지)에 있습니다. 감시
스크립트에는 데스크 여럿과 데스크마다의 신호 소스를 적은 파일을 줄 수도 있습니다. 예를 들어 종목마다
데스크를 하나씩 둘 수 있습니다. 이런 파일을 주면 감시 스크립트는 파일에 있는 데스크와 신호 소스를
모두 띄우고 다시 시작하며, 데스크마다 상태를 확인합니다.

`Register_Pipeline_Task.ps1`은 감시 스크립트를 사용자가 로그인할 때 시작하는 예약 작업으로
등록합니다. Windows 서비스가 아니라 예약 작업을 쓰는 것은, 알림 서비스가 알림을 받는 사용자의 세션
안에서만 그 알림을 읽을 수 있기 때문입니다. 작업이 어떻게 실행되는지는 보안 설계의
[실행과 감시](security-design.ko.md#실행과-감시)가 설명합니다.

**되돌아보기.** 거래가 닫힌 뒤, 분석 노트북이 MetaTrader 5 기록에서 그 거래들을 읽습니다. 데스크가
주문마다 comment에 전략 이름을 적으므로, 노트북은 거래를 전략별로 묶어 전략끼리 비교할 수 있습니다.

## MetaTrader 5 도구

이쪽 도구들은 MQL5로 쓰였고 터미널 안에서 실행되며, 대부분 엔진 하나를 함께 씁니다. 엔진은 실행될
때마다 라운드(round)라고 부르는 같은 단계들을 정해진 순서로 밟습니다.

```mermaid
flowchart LR
    I["indicate"] --> C["calculate"] --> P["produce"] --> V["validate"]
    V --> MP["map"] --> S["send"] --> U["update"] --> PR["print"]
```

라운드의 모든 상태는 `Model` 하나에 있습니다. `Model`은 시세, 계좌, 그리드의 입력 설정 말고도 함수
표 두 개를 갖습니다. 첫째 표에는 라운드의 단계들이 있고, 전략마다 자기 함수로 이 표를 채웁니다. 둘째
표는 `api`라고 부르며, 브로커와 가격 이력에 닿는 함수들을 담습니다. 브로커 함수는 시장 가격, 주문,
포지션을 읽고, 거래 요청을 보내고, 포지션을 고칩니다. 이력 함수는 지난 캔들, ATR(average true
range), EMA(exponential moving average)를 기준 시각의 값으로 읽습니다. 기준 시각은 기본으로
지금입니다. 라운드의 각 단계가 하는 일은 MetaTrader 5 도구 README의
[The grid engine](../mt5-tools/README.md#the-grid-engine)이 설명합니다.

엔진은 브로커와 가격 이력에 `api` 표를 통해서만 닿습니다. 그래서 같은 전략 코드가 세 곳에서, 곳마다
자기 함수를 `api` 표에 넣고 실행될 수 있습니다.

```mermaid
flowchart TB
    ENG["Engine and grid strategy"] --> API{{"Model.api"}}
    API --> LIVE["Live terminal<br/>API_Service_Receiver, Sender, Updater"]
    API --> SIMB["Simulator<br/>Simulated_Broker, orders in memory"]
    API --> STUB["Tests<br/>stubs with fixed data"]
```

**실거래.** `Grid_Auto`는 터미널을 부르는 함수로 `api` 표를 채우고, 타이머 이벤트마다 라운드를 한 번
실행합니다. 이 함수들은 `API_Service_Receiver`, `API_Service_Sender`, `API_Service_Updater`에
있습니다. `Grid_Auto`처럼, 두 시범 실행(dry run) 서비스 `Simulation_Accumulation`과
`Simulation_Ride`도 터미널의 현재 가격을 읽습니다. 하지만 각 시범 실행 서비스는 이름에 있는 전략이
깔 그리드를 출력하기만 하고, 주문은 보내지 않습니다.

**시뮬레이션.** 시뮬레이터는 먼저 터미널의 가격 이력에서 캔들을 로컬 SQLite 캔들 데이터베이스에
저장합니다. 그다음 저장한 캔들을 하나씩 `Simulated_Broker`와 함께 같은 엔진에 재생합니다.
`Simulated_Broker`는 주문과 포지션을 메모리에 둡니다. 저장한 캔들은 라운드를 진행시키는 데만
쓰입니다. `Grid_Angle`처럼 이력 함수를 쓰는 전략은 지난 캔들과 지표를 터미널 자체의 가격 이력에서,
재생하는 캔들의 시각 기준으로 읽습니다. 시뮬레이터는 주어진 입력 범위의 모든 조합을 시도하고,
조합마다 결과를 두 번째 SQLite 결과 데이터베이스에 적습니다. 두 데이터베이스에는 캔들과 시뮬레이션
결과만 있고 계좌 정보는 없으며, 기계 밖으로 나가지 않습니다.

**테스트.** MQL5 테스트는 정한 값을 돌려주는 스텁(stub)으로 `api` 표를 채웁니다. 그래서 엔진과
전략을 계좌나 실시간 가격 없이 검사합니다.

트레이딩 패널과 그 밖의 전략 EA는 엔진의 라운드를 실행하지 않습니다. 대신 주문, 지표, 서식을 위한
공용 도우미를 쓰고, 그중 몇은 엔진의 지표 클래스도 씁니다.

## 설정과 데이터

설정은 코드와 떨어져 있고, 한 기계나 한 계좌에 속한 것은 저장소에 들어가지 않습니다. 아래 표는
설정과 데이터의 종류마다 어디에 두는지, 저장소에 들어가는지를 보여 줍니다.

| 항목 | 두는 곳 | 저장소에 있음 |
|---|---|---|
| 전략 표 | `signal-service/strategies.toml`과 `trading-desk/strategies.toml` | 예 |
| 신호 서비스 설정 | `config.toml` 또는 환경 변수 | `config.example.toml`만 |
| 데스크 설정과 계좌 | `config.toml` 또는 환경 변수 | `config.example.toml`만 |
| 알림 서비스 설정 | `appsettings.json`, 환경 변수 또는 인자 | 예, 소스 앱은 비워 둠 |
| PowerShell 스크립트가 쓰는 MetaTrader 경로 | 환경 변수 | 아니요 |
| 캔들과 시뮬레이션 데이터베이스 | 터미널의 `MQL5\Files` 폴더 | 아니요 |
| 로그 | 기본으로 `logs/` | 아니요 |

## 테스트

CI는 `main`에 푸시(push)할 때마다, 그리고 풀 리퀘스트(pull request)마다 모든 구성 요소를
테스트합니다. 예외는 MQL5 프로그램으로, CI는 그 서식만 검사합니다. `Test_Pipeline.ps1`은 CI와 같은
검사를 사용자의 PC에서 실행하므로, MQL5 프로그램도 서식만 검사합니다. MQL5 프로그램은
`Build_MQL5.ps1`로 빌드하고 터미널에서 `Run_Tests` 스크립트를 실행해 테스트합니다. 컴파일러가
터미널과 함께 오고 테스트가 터미널 안에서 실행되기 때문입니다. 검사를 실행하는 방법, 실패한 검사를
고치는 방법, CI가 실행하는 것은 [테스트와 CI](testing.ko.md)가 설명합니다.

MetaTrader와 MQL5는 MetaQuotes Ltd.의 등록 상표입니다. Bybit는 그 소유자의 상표입니다. 이 프로젝트는
두 회사와 제휴하거나 보증을 받지 않았습니다.
