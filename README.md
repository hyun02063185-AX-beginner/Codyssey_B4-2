# 컴퓨터가 갑자기 느려지거나 멈췄을 때 원인 찾아 고치기 (`Codyssey_B4-2`)

제공 프로그램 `agent-leak-app`을 격리된 Linux에서 실행해 세 가지 장애 시나리오를 일으키고, **관제 데이터와 로그를 근거로 원인을 추론**한 미션 저장소입니다. 장애마다 GitHub Issue 형식의 기술 리포트를 쓰고, 환경변수를 바꿔 Before/After를 비교했습니다.

- **미션**: 코디세이 B4-2 — 컴퓨터가 갑자기 느려지거나 멈췄을 때 원인 찾아 고치기 (AI/SW 기초 · Linux와 OS)
- **공식 목적**: Memory Leak/OOM, CPU Spike, Deadlock 3가지 장애를 관제 데이터와 로그로 재현·분석하고 기술 리포트로 남긴다. 재부팅이나 감이 아니라 증거 기반의 원인 추론과 Before/After 검증을 학습한다.
- **재현 범위**: Memory Leak과 Deadlock은 관제 데이터로 재현을 확인했습니다. CPU 시나리오는 앱이 보고하는 부하 상승과 임계 종료까지 재현했지만, **OS가 잰 CPU 급상승은 관측하지 못했습니다.**
- **분석 대상**: 코디세이가 제공한 실행 파일입니다. 소스 코드가 없고 **디컴파일·리버스 엔지니어링은 금지**입니다. 그래서 모든 결론은 "밖에서 관찰한 사실"과 "그 사실로부터의 추론"으로 나누어 씁니다.
- **실행 환경**: macOS 호스트의 OrbStack 위 B4-2 전용 Ubuntu 24.04 Machine `b4-2-lab`, 일반 실행 계정 `agent-runner`

**핵심 결과는 [통합 보고서 MISSION_REPORT.md](MISSION_REPORT.md)에 있습니다.** 실행 조건·PID·로그·측정값·Before/After를 장애별로 모았습니다.

| 장애 | 대표 증거 | Before → After |
| --- | --- | --- |
| [Memory Leak / OOM](MISSION_REPORT.md#2-bug-memory-leak--oom) | worker 42496의 RSS 18,424 → 274,464 KiB, `Self-terminating process 42496` | `MEMORY_LIMIT` 128 → 256: 17.5 → 32.7초 생존 |
| [CPU Threshold](MISSION_REPORT.md#3-bug-cpu-latency--cpu-threshold) (PARTIAL) | 앱 내부 Load 50.61%에서 `CPU Threshold Violated!`. OS CPU 급상승은 미관측 | `CPU_MAX_OCCUPY` 100 → 30: 24.0초에 종료 → 150초 제한까지 생존 |
| [Deadlock](MISSION_REPORT.md#4-bug-deadlock) | 두 스레드 `BLOCKED` 뒤 로그 정지, PID 유지, CPU 0% | `MULTI_THREAD_ENABLE` true → false: 정지 → 진행 |

**목차:** **[0. Quick Start](#0-quick-start--환경-준비-및-시연-시작)** · [소개](#프로젝트-소개) · [수행 결과](#주요-수행-내용-및-결과) · [구조와 설계](#시스템-구조와-설계) · [환경과 실행](#환경-설정과-실행-방법) · **[장애 분석](#장애-재현-및-원인-분석)** · [보너스](#보너스--스케줄링-분석) · [검증과 한계](#검증-결과-및-현재-한계) · [자료](#동료평가-및-관련-자료)

---

## 0. Quick Start — 환경 준비 및 시연 시작

준비물은 코디세이에서 받은 제공 Agent ZIP(`agent-app-leak.zip`)과 이 Git 저장소입니다. ZIP을 `~/Downloads/`에 두고 압축 파일과 키를 저장소에 올리지 않습니다. Mac에 OrbStack이 없다면 [설치 안내](https://orbstack.dev)를 확인합니다.

Mac의 일반 터미널에서 저장소를 복제합니다.

```bash
git clone https://github.com/hyun02063185-AX-beginner/Codyssey_B4-2.git
cd Codyssey_B4-2
```

이후 저장소 루트에서 다음 한 명령으로 준비합니다.

```bash
bash scripts/prepare-demo.sh --bootstrap
```

첫 실행에서 키가 없으면 화면에 공식 원문의 지정 값을 두 번 입력합니다. 입력은 화면에 표시되지 않으며 키 값은 저장소에 적지 않습니다. 기존 호스트 키 파일이나 게스트 키가 있으면 재사용합니다. ZIP이나 키 파일의 위치가 다르면 `--zip 경로`, `--key-file 경로`를 추가합니다.

| 승인 항목 | 사용자에게 묻는 경우 |
| --- | --- |
| LAN 노출 설정 변경 | `machines.expose_ports_to_lan`이 true일 때. OrbStack 전체 Machine에 적용됩니다 |
| OrbStack 재시작 | 이번 실행에서 LAN 설정을 변경했고 다른 작업이 없는 경우 |
| 포트 점검 | 환경 점검이 모두 통과했을 때. 제공 앱 대신 최대 60초 가짜 Python 리스너를 사용하고 정리합니다 |

승인은 일반 터미널에서 기본값 No로 받습니다. 마지막 안내에 PATH export 명령이 나오면 현재 및 새 Mac 터미널마다 먼저 입력합니다. 이미 준비된 환경은 포트 점검 승인 한 번만 필요합니다. `[STOP]`이면 표시된 해결 명령을 확인한 뒤 재실행합니다.

`--bootstrap`은 [setup-lab.sh](scripts/setup-lab.sh)를 호출합니다. 기존 실험 기록은 지우지 않습니다. 환경을 복구할 때도 ZIP 파일이 필요합니다. 해시가 다른 바이너리나 내용이 다른 키가 이미 있으면 덮어쓰지 않고 멈추며, 내용이 다른 환경 파일은 그대로 두고 경고합니다.

| 구분 | 항목 |
| --- | --- |
| **자동 준비** | 설치·PATH·ZIP 확인, 필요한 키 생성, Machine 생성·시작, 실행 계정·디렉터리·바이너리·키·환경 파일 배치, 관제 스크립트 설치 |
| **자동 점검** | OrbStack·`b4-2-lab` 상태, Ubuntu·CPU 구조, 계정과 권한, 관제 도구, ZIP·바이너리 SHA-256, 환경변수·키 존재·포트 15034, LAN 노출 설정과 배포 도구 일치 여부, 승인 뒤 가짜 리스너의 실제 전달 및 정리 |
| **재점검** | `bash scripts/prepare-demo.sh` (읽기 전용, 전달 경로 실측은 SKIP) |
| **수동 대안** | `--setup`(`--create-machine` 선택)으로 구성하고 [재실습 §0-1](docs/hands-on-guide.md#0-1-앱을-띄우기-전에-가짜-리스너로-전달-경로-확인-필수)의 전달 확인을 직접 수행 |

**준비 완료 기준:** bootstrap의 `FAIL 0` 및 포트 전달 확인·정리 뒤 `[DONE] 시연 준비 완료`입니다. 그러면 다음 명령으로 **[동료평가 시연](docs/peer-review.md#step-0)**을 시작합니다. `[DONE]`은 제공 앱 실행 승인이 아닙니다.

```bash
bash scripts/demo.sh
```

Windows에서는 Git Bash와 Python 3.9 이상으로 같은 명령을 실행해 기록 학습 모드를 이용합니다. 실제 앱을 통한 새 자동 시연 프로그램 검증은 아직 미확인입니다.

---

## 프로젝트 소개

### 왜 증거로 분석하는가

서버가 느려지거나 멈췄을 때 재부팅하면 당장은 해결된 것처럼 보입니다. 하지만 원인을 모르면 같은 장애가 다시 납니다. 이 미션은 "무엇이 일어났는가"를 **숫자(메모리·CPU·스레드 상태)와 로그**로 기록하고, 그 기록만으로 원인을 설명하는 연습입니다.

| 장애 | 사용자가 느끼는 증상 | 관측해야 할 것 |
| --- | --- | --- |
| Memory Leak / OOM | 점점 무거워지다가 갑자기 죽는다 | 시간에 따른 메모리(RSS) 증가, 종료 신호, 누가 죽였는지 |
| CPU Spike | 느려지거나 감시 기능에 의해 종료된다 | 프로세스 CPU 사용률, 종료 직전 로그 |
| Deadlock | 죽지는 않았는데 아무 일도 하지 않는다 | PID는 살아 있는데 CPU·메모리·로그가 멈춘 상태, 스레드가 기다리는 곳 |

### B4-1과의 연계

B4-1이 **이상 징후를 발견**하는 미션이라면, B4-2는 **관측 자료로 이상의 원인을 분석**하는 미션입니다. 공식 요구사항이 B4-1 `monitor.sh` 활용을 명시합니다.

- **환경:** B4-1과 같은 방식(OrbStack Ubuntu Machine)으로 **B4-2 전용 Machine `b4-2-lab`을 새로 만들었습니다.** B4-1 Machine은 쓰지도 바꾸지도 않았습니다. B4-1의 사용자·그룹·ACL·SSH·UFW 구성은 복제하지 않고, B4-2 실행 조건에 맞는 전용 계정 `agent-runner`를 만들었습니다.
- **도구:** B4-1 `monitor.sh`를 그대로 가져왔습니다. 한 시점을 판정하는 `health` 모드는 바꾸지 않았고, 시간에 따른 변화를 기록하는 `watch` 모드를 더했습니다.

```mermaid
flowchart LR
    subgraph B41["B4-1 · 이상 징후 발견"]
        A1["Linux 서버 환경 구성"] --> A2["monitor.sh Health Check<br/>한 시점의 PID·CPU·MEM·DISK"]
        A2 --> A3["정상 / 비정상 판정"]
    end
    subgraph B42["B4-2 · 원인 분석"]
        B1["환경변수로 장애 조건 통제"] --> B2["monitor.sh watch<br/>시간에 따른 RSS·CPU·스레드"]
        B2 --> B3["앱 로그와 같은 시간축에서 대조"]
        B3 --> B4["원인 추론 · Before/After 검증<br/>Issue 형식 리포트"]
    end
    A1 -- "같은 방식으로<br/>전용 Machine 새로 구성" --> B1
    A2 -- "코드를 그대로 가져와<br/>watch 모드 추가" --> B2
```

---

## 주요 수행 내용 및 결과

2026-12-04에 `b4-2-lab`에서 제공 앱을 **15회 실행**했고, 그중 **14회의 기록을 보존**했습니다. 첫 실행 기록은 관제 도구가 worker 프로세스를 보지 못한 결함([설계 4](#4-부모뿐-아니라-worker-프로세스를-추적한다)) 때문에 지우고 같은 조건으로 다시 실행했습니다. 저장소에는 검토·정제한 발췌 9개 파일([docs/evidence/m1.2-m1.4/](docs/evidence/m1.2-m1.4/))만 올렸습니다.

| 장애 | 대표 결과 | 변경한 환경변수 |
| --- | --- | --- |
| **Memory Leak / OOM** | worker RSS가 3초마다 약 25 MiB씩 늘다가, 앱 로그의 `MemoryGuard` 자체 종료 메시지와 함께 SIGKILL로 종료. 생존 시간 **17.5 / 23.5 / 32.7초**. 커널 `oom_kill` 카운터는 0 → 0 | `MEMORY_LIMIT=128/200/256` |
| **CPU Threshold** | 앱 로그의 내부 부하가 5% → 약 50%로 오른 뒤 `CPU Threshold Violated!`와 SIGTERM 종료(6/6). **OS가 잰 실제 CPU 급상승은 관측되지 않음**(worker 표본 최대 4–5%) | `CPU_MAX_OCCUPY=80/100` ↔ `30/10` |
| **Deadlock** | 두 스레드가 서로의 락을 기다리는 `BLOCKED` 로그 뒤 로그 정지. PID 유지, CPU 0, RSS 고정, 작업 스레드가 `futex_wait`에서 대기(2/2) | `MULTI_THREAD_ENABLE=true` ↔ `false` |

- 장애별 **Issue 형식 기술 리포트 3건**: [OOM](docs/reports/issue-1-oom-memoryguard.md) · [CPU](docs/reports/issue-2-cpu-threshold.md) · [Deadlock](docs/reports/issue-3-deadlock.md). 실제 GitHub Issue로는 아직 등록하지 않았습니다.
- 보너스: 앱 로그의 실행 순서에서 **Round-Robin** 방식을 추론했습니다([bonus-scheduling.md](docs/reports/bonus-scheduling.md)).
- 공식 요구사항 9개 중 6개 PASS, CPU 항목 1개 PARTIAL, 리포트·증거 첨부 2개는 작성 후 검토 대기입니다([증빙 색인](docs/mission/evidence.md)).

---

## 시스템 구조와 설계

### 전체 구조

```mermaid
flowchart LR
    U["사람<br/>sudo run-agent.sh"]
    subgraph LAB["b4-2-lab (Ubuntu, OrbStack)"]
        R["실행 래퍼<br/>run-agent.sh · supervise.py"]
        APP["제공 앱 agent-leak-app<br/>부모 → worker"]
        M["관제 도구<br/>monitor.sh watch"]
        L[("앱 로그")]
        E[("실험 기록<br/>run.txt · CSV · 로그 사본")]
    end
    D["저장소<br/>증거 발췌 · 리포트"]
    U --> R
    R -- "① 일반 계정으로 실행" --> APP
    R -- "② 동시에 시작" --> M
    M -. "③ 1초마다 /proc 읽기" .-> APP
    APP -- "앱이 직접 기록" --> L
    M -- "CSV" --> E
    R -- "종료 방식·로그 사본" --> E
    E -- "사람이 검토한 발췌만" --> D
```

- **실행 주체:** 사람이 실행 래퍼를 부르면, 래퍼가 앱을 일반 계정 `agent-runner`로 실행하고 관제 도구를 함께 시작합니다.
- **관측 대상:** 관제 도구는 커널이 보여 주는 `/proc/PID/...` 파일만 읽습니다. 앱 내부 코드는 보지 않습니다.
- **기록:** 앱 로그는 앱이, CSV와 `run.txt`는 관제 도구와 래퍼가 씁니다. 두 기록을 시각으로 맞춰 비교합니다.
- **저장소로 가는 데이터:** 원본 기록은 게스트에 두고, 비밀값·개인 정보가 없음을 확인한 발췌만 저장소에 옮깁니다.

파일·경로 단위의 상세 구조도는 [관제 설계 §1-1](docs/monitoring.md#1-1-상세-구조도)에 있습니다.

### 부모 프로세스와 worker 프로세스

제공 앱을 실행하면 **프로세스가 두 개**가 됩니다. 부모(PID)가 자식 하나를 만들고, 자식의 PPID는 부모 PID입니다. 포트 LISTEN, 메모리 증가, 스레드 생성은 모두 이 자식(worker)에서 관측됐습니다. 처음에는 관제 도구가 부모만 기록해서 메모리 누수가 보이지 않았습니다.

```mermaid
flowchart LR
    S["supervise.py"] --> P["부모 PID<br/>RSS 2,200 KiB 그대로"]
    P --> W["worker PID<br/>RSS 18,424 → 274,464 KiB"]
    P -.-> O1["부모만 관측<br/>→ 아무 일도 없어 보임"]
    W -.-> O2["worker도 관측<br/>→ 메모리 누수가 보임"]
```

부모 값은 수정 전 첫 실행, worker 값은 같은 조건(`256/80/false`)으로 다시 실행한 `m12-oom-limit256`의 `monitor.sh watch` 1초 표본입니다. 첫 실행에서도 `run.txt`의 `ru_maxrss_kib`(종료 때 커널이 알려 준 최대 RSS)는 299,884 KiB여서 결함을 알아챌 수 있었습니다. 스레드 단위(TID)는 `ps -L`과 `threads.csv`로 봤습니다.

### 무엇이 제공되고 무엇을 만들었나

| 구분 | 항목 | 저장소에 있나 |
| --- | --- | --- |
| **제공 프로그램** | `agent-leak-app` (`agent-app-leak.zip` 안의 x86-64·arm64 바이너리) | 없음. 공개 저장소라 올리지 않습니다. 확인용 해시만 [START.md](docs/mission/START.md#제공-자료)에 있습니다 |
| **직접 만든 도구** | `monitor.sh watch`, `run-agent.sh`, `supervise.py`, `check-env.sh`, 설치 스크립트, 합성 시험 도구 | 있음 |
| **B4-1에서 가져온 것** | `monitor.sh`의 `health` 모드 (`Codyssey_B4-1@7657111`) | 있음, 동작 변경 없음 |
| **환경 설정** | OrbStack Machine, 실행 계정, `/etc/default/agent-app`, 디렉터리 권한 | 설정 원본·스크립트만 있음. `secret.key`는 없음 |
| **Linux 기존 명령** | `ps`, `top`, `ss`, `dmesg`, `/proc` | — |

### 저장소 구조

```text
Codyssey_B4-2/
├── MISSION_REPORT.md   # 장애 3건의 증거·비교·제안을 모은 통합 보고서
├── bin/
│   ├── monitor.sh      # health(B4-1) + watch(연속 관측)
│   ├── check-env.sh    # 실행 전 조건 검증
│   ├── run-agent.sh    # 실험 실행 래퍼
│   └── supervise.py    # 앱 실행·관측·종료 기록
├── scripts/            # demo.sh·demo_view.py(시연), prepare-demo.sh(준비), setup-lab.sh·guest-setup.sh(환경 구성)
├── config/             # agent-app.env.example (경로 5개, 비밀값 없음)
├── tests/              # 합성 부하, 관제 도구·준비 스크립트 자체 시험
└── docs/
    ├── peer-review.md                # 자동 시연 안내서
    ├── peer-review-detail.md         # 명령어 직접 실습 (STEP 0~7)
    ├── peer-review-command-guide.md  # 명령어 학습 안내서
    ├── peer-review-checklist.md      # 평가 체크리스트
    ├── hands-on-guide.md   # 제공 앱 재실습 가이드
    ├── lab-guide.md        # 합성 프로세스 연습
    ├── monitoring.md       # 관제 설계
    ├── reports/            # 리포트 3건 + 보너스
    ├── evidence/           # 실험 기록 발췌
    └── mission/            # START · RESUME · 증빙 색인 · AI 사전평가 1·2차 기록
```

### 주요 파일

| 파일 | 입력 | 하는 일 | 결과 |
| --- | --- | --- | --- |
| `bin/monitor.sh` | `watch --pid PID --start-ticks N --interval 1` | 표본마다 `/proc/PID/stat`·`status`·`task/*`를 읽음. 시작 tick으로 같은 프로세스인지 확인 | `proc.csv`(CPU·RSS·스레드 수·문맥 교환), `threads.csv`(스레드별 상태·`wchan`), `events.log`(소멸 시각) |
| `bin/check-env.sh` | `/etc/default/agent-app`, `--set` 실험값 3개, `--as agent-runner` | env 파일을 실행하지 않고 해석. 값·경로·권한·실행 계정·포트(`ss`)를 확인. 키 내용은 출력하지 않음 | `[OK]`/`[ERROR]` 목록, 종료 코드 0/1 |
| `bin/run-agent.sh` | 실험 이름, 실험값 3개, `--max-runtime`, 명령 | 허용 명령 검사(`--approved-app-run` 없으면 합성 도구만), 사전 검증, 실험 디렉터리 생성 | 실패 시 아무것도 시작하지 않고 64/65/66 |
| `bin/supervise.py` | `run-agent.sh`가 넘긴 설정 | 앱을 `agent-runner`로 실행, watch 2개 시작, 중지 요청과 시간 제한 처리, `wait4`로 종료 회수 | `run.txt`(종료 방식·신호·래퍼가 보낸 신호·worker PID), 앱 로그 사본 |
| `scripts/setup-lab.sh`, `guest-setup.sh` | 제공 ZIP, 저장소 밖 키 파일 | ZIP·바이너리 SHA-256 확인, 배치, 충돌을 바꾸기 전에 검사 | 이미 맞으면 `changed=0` |
| `scripts/prepare-demo.sh` | `--bootstrap`, 무옵션 재점검, `--zip`·`--key-file` | 11단계 준비·구성·검증, 승인 뒤 포트 전달 확인 및 정리. 수동 준비는 `--setup` 사용 | `[PASS]`/`[FAIL]`/`[SKIP]`, 모두 충족하면 `[DONE]` |
| `config/agent-app.env.example` | — | 공식 경로 5개와 Health Check 식별 패턴 | 실험값 3개는 일부러 넣지 않음 |
| `tests/` | — | 실제 앱 없이 CPU·메모리·스레드·자식 프로세스를 흉내 내는 합성 부하 | 관제 도구 자체 시험 145개 |

### 설계 선택과 이유

아래 이유는 소스 주석, [관제 설계](docs/monitoring.md), [RESUME](docs/mission/RESUME.md)에 기록된 내용입니다.

#### 1. B4-1 `monitor.sh`를 재사용하고 연속 관측을 더했다

B4-1 `monitor.sh`는 한 번 실행에 한 시점의 상태를 판정합니다. 장애 분석에는 "메모리가 언제부터 얼마씩 늘었나", "로그가 멈춘 뒤에도 프로세스가 살아 있나" 같은 **시간축**이 필요합니다. 그래서 B4-1 원본을 그대로 가져온 커밋(`4e2cc57`) 위에 `watch` 모드를 얹었습니다. `health` 모드의 판정·로그 형식·종료 코드는 B4-1과 같습니다.

#### 2. 실행 전 환경 검증을 분리했다

앱이 실패했을 때 "우리 환경이 틀린 것"인지 "앱의 장애"인지 구별하려면, 앱을 띄우기 전에 조건부터 확인해야 합니다. `check-env.sh`는 하나라도 틀리면 종료 코드 1을 돌려주고, `run-agent.sh`는 이를 65로 바꾸어 끝내며 앱을 시작하지 않습니다. env 파일을 `source`하지 않고 허용 키만 해석해, 파일 안의 명령이 실행되지 않게 했습니다.

#### 3. 실험 실행과 종료 관리를 자동화했다

같은 조건을 반복해야 Before/After 비교가 공정합니다. `run-agent.sh`는 실험 1회마다 새 디렉터리를 만들고 조건·기록·종료 방식을 한곳에 남깁니다. Deadlock처럼 스스로 끝나지 않는 장애가 있으므로 `--max-runtime`으로 반드시 끝나게 합니다. `--approved-app-run` 없이는 제공 앱을 실행하지 못하게 해, 단계 승인 없이 장애를 일으키지 않도록 했습니다.

#### 4. 부모뿐 아니라 worker 프로세스를 추적한다

첫 실행에서 부모 RSS가 2,200 KiB로 고정되어 장애가 보이지 않았습니다([위 그림](#부모-프로세스와-worker-프로세스)). `supervise.py`가 시작 후 15초 동안 첫 자식을 찾아 두 번째 `watch`를 붙이도록 고쳤습니다. 후보는 pidfd를 연 상태에서 부모가 대상일 때만 받아, PID가 다른 프로세스에 재사용된 경우를 막습니다.

#### 5. 앱 자체 종료와 래퍼에 의한 종료를 구별해 기록한다

신호로 끝난 프로세스의 종료 코드는 128+신호 번호입니다(SIGKILL 9 → 137, SIGTERM 15 → 143). 그런데 137은 앱의 자체 종료, 커널 OOM killer, 래퍼의 강제 종료가 모두 같은 숫자로 보입니다. 그래서 `run.txt`에 다음을 따로 남깁니다.

- `exit_kind=exit|signal`: 스스로 `exit(137)`했는지, 신호로 죽었는지
- `wrapper_sent=none|TERM|TERM,KILL`: 래퍼가 보낸 신호
- `stop_reason=none|max_runtime|operator_INT…`: 래퍼가 멈춘 이유

커널 OOM killer 여부는 `run.txt`로 단정하지 않고 `/proc/vmstat`의 `oom_kill`과 `dmesg`로 따로 확인했습니다.

#### 6. 시스템 전체 CPU와 프로세스 CPU를 분리해 측정한다

| 값 | 100의 뜻 | 예 (합성 시험: 바쁜 루프 1개, CPU 6개) |
| --- | --- | --- |
| `proc_cpu_pct` | 코어 1개를 꽉 쓴 상태 (`top`의 `%CPU`와 같은 기준) | 약 100 |
| `sys_cpu_pct` | 머신의 모든 CPU가 바쁜 상태 | 약 17 |

같은 부하가 기준에 따라 100도 되고 17도 됩니다. 섞어 쓰면 `CPU_MAX_OCCUPY`와 비교할 때 잘못된 결론을 냅니다. 이 분리 덕분에 CPU 실험에서 "앱 로그는 50%라는데 OS 측정은 프로세스 기준으로도 5% 이하"라는 차이를 정확히 말할 수 있었습니다.

---

## 환경 설정과 실행 방법

### 실행 조건

- **Linux 실습 환경:** 격리된 Linux. 이 저장소는 `b4-2-lab`(Ubuntu 24.04.5, x86_64, CPU 6, 메모리 15 GiB)을 씁니다. 호스트 macOS에서는 실행하지 않습니다.
- **제공 바이너리:** 게스트의 `uname -m`에 맞는 파일을 씁니다. Intel Mac에서는 `agent-leak-app-x86`을 `/opt/agent-app/agent-leak-app`(root:agent-runner 0750)으로 배치했습니다.
- **일반 사용자:** 전용 시스템 계정 `agent-runner`(sudo 없음, 로그인 셸 `nologin`, 보조 그룹 없음)로 실행합니다.
- **필수 파일:** `$AGENT_KEY_PATH/secret.key`(root:agent-runner 0640). 값은 공식 지정 테스트 값이며 저장소에 적지 않습니다.
- **포트와 로그:** TCP 15034가 비어 있어야 하고, `/var/log/agent-app`(agent-runner 소유 0755)에 앱이 로그를 씁니다.

앱은 시작할 때 이 조건을 스스로 점검합니다. 기록이 남은 14회 모두 `[1/6]`–`[6/6]`이 `[OK]`였습니다([first-run.txt](docs/evidence/m1.2-m1.4/first-run.txt)).

### 환경변수 8개

설정 조건은 Owner가 공식 원문에서 옮겨 적은 값입니다(공식 전문과의 글자 단위 대조는 미확인, [START.md](docs/mission/START.md#공식-원문)).

| 변수 | 용도 | 설정 조건 |
| --- | --- | --- |
| `AGENT_HOME` | 앱 설치 위치 | `/opt/agent-app` |
| `AGENT_PORT` | 앱이 여는 TCP 포트 | `15034` |
| `AGENT_UPLOAD_DIR` | 업로드 디렉터리 | `$AGENT_HOME/upload_files` |
| `AGENT_KEY_PATH` | `secret.key`가 들어 있는 **디렉터리** | `$AGENT_HOME/api_keys` |
| `AGENT_LOG_DIR` | 앱 로그 디렉터리 | `/var/log/agent-app` |
| **`MEMORY_LIMIT`** | 앱의 메모리 한도(MB) | 정수 50–512 |
| **`CPU_MAX_OCCUPY`** | 앱의 CPU 부하 상한(%) | 정수 10–100 |
| **`MULTI_THREAD_ENABLE`** | 멀티스레드 작업 사용 | `true` / `false` |

굵게 표시한 세 변수가 **장애 실험의 조절 손잡이**입니다. 실험에서 관찰한 시나리오 선택은 다음과 같습니다.

| 조건 (관측) | 시작된 시나리오 |
| --- | --- |
| `MEMORY_LIMIT` 128·200·256 | Memory Leak (`MemoryWorker`) |
| `MEMORY_LIMIT`/`CPU_MAX_OCCUPY` = 300/80, 512/80, 512/100 (시험한 조합) | CPU 부하 (`CpuWorker`) |
| `MULTI_THREAD_ENABLE=true` (512/30) | Deadlock |
| 512 / 30·10 / `false` | 정상 (`Healthy System Monitoring`) |

앱의 부팅 배너도 `Recommend Over 256MB`, `Recommend Under 50%` 경고로 같은 방향을 알려 줍니다. 256–300, 30–80 사이의 경계와 여러 조건을 함께 준 경우는 시험하지 않았습니다.

### 래퍼의 검증 규칙과 앱 자체 조건의 차이

| 구분 | 내용 |
| --- | --- |
| **이 저장소의 사전 검증 (`check-env.sh`)** | 경로 5개는 공식 값과 정확히 일치해야 합니다. 숫자는 0으로 시작하면 거부합니다. 실험값 3개는 env 파일에 두면 오류입니다. 키 파일은 비어 있지 않고 root:agent-runner 0640이어야 합니다 |
| **이 저장소의 실행 래퍼 (`run-agent.sh`)** | 실험값 3개를 실행마다 `--set`으로 각각 한 번씩만 받습니다. 빠지면 65, 같은 키를 두 번 주면 64로 끝냅니다(`check-env.sh`를 직접 부를 때는 중복 키를 거부하지 않고 마지막 값을 씁니다) |
| **제공 앱 자체** | 위 범위 안의 값으로는 `[2/6] Verifying Environment Variables [OK]`를 확인했습니다. 범위 밖 값을 앱이 어떻게 처리하는지는 **미확인**입니다. 래퍼가 앱을 띄우기 전에 거부하므로 시험하지 않았습니다 |

### 실행과 관제

> **안전 조건:** 제공 앱 실행은 Owner의 단계 승인 아래, 아래 2번의 포트 노출 확인을 통과한 뒤에만 합니다. 모든 실행에 `--max-runtime`을 붙입니다. 실행 없이 결과만 확인하려면 [실험 기록 발췌](docs/evidence/m1.2-m1.4/)와 [리포트](docs/reports/)를 보면 됩니다.

전체 절차·실제 출력·해석은 [재실습 가이드](docs/hands-on-guide.md)에 있습니다. 여기서는 대표 명령만 보여 줍니다.

**1. 저장소 복제와 환경 준비 (Mac 터미널)**

[Quick Start](#0-quick-start--환경-준비-및-시연-시작)를 따릅니다. `--bootstrap`이 부르는 `setup-lab.sh`는 게스트 사전 검증 결과 `[RESULT] OK errors=0`까지 확인합니다.

**2. 포트 노출 확인 (앱 실행보다 먼저)**

bootstrap은 Owner 승인 뒤 전달 경로를 자동 점검합니다. 아래는 설정을 직접 확인하는 대안과 원리입니다. 앱은 게스트에서 `0.0.0.0:15034`로 열립니다. OrbStack 설정에 따라 이 포트가 Mac의 LAN 쪽으로 전달될 수 있습니다.

```bash
orbctl config show | grep -E 'expose_ports_to_lan|forward_ports'   # Mac. 읽기만 한다
```

`machines.expose_ports_to_lan: false`를 확인한 뒤, 앱 대신 가짜 리스너를 띄워 Mac 쪽 LISTEN 주소가 `127.0.0.1`뿐인지 보고, 리스너가 끝난 뒤 게스트 포트가 다시 비었는지 확인합니다. 앱을 처음 실행하는 동안에도 Mac에서 `lsof -nP -iTCP:15034 -sTCP:LISTEN`을 한 번 더 보고, `127.0.0.1`·`[::1]` 외의 주소가 보이면 즉시 `Ctrl-C`로 멈춥니다. 순서와 판정 기준은 [재실습 가이드 §0](docs/hands-on-guide.md#0-시작-전에-꼭--포트-노출-확인)에 있습니다.

**3. 사전 검증과 실험 실행 (게스트, 창 A)**

```bash
orbctl run -m b4-2-lab bash
sudo /opt/agent-app/bin/check-env.sh --as agent-runner \
  --set MEMORY_LIMIT=128 --set CPU_MAX_OCCUPY=80 --set MULTI_THREAD_ENABLE=false
sudo /opt/agent-app/bin/run-agent.sh --approved-app-run --name oom-128 --interval 1 --max-runtime 150 \
  --set MEMORY_LIMIT=128 --set CPU_MAX_OCCUPY=80 --set MULTI_THREAD_ENABLE=false \
  -- /opt/agent-app/agent-leak-app
```

**4. 별도 터미널에서 관측 (게스트, 창 B)**

```bash
wpid() { sed -n 's/^worker_pid=//p' "$(ls -1d /var/lib/agent-lab/experiments/*-"$1" | tail -1)/run.txt"; }
P=$(wpid oom-128)
ps -o pid,stat,ni,pcpu,rss,etimes -p "$P"      # 살아 있나, 메모리
ps -L -o pid,tid,stat,pcpu,wchan:20 -p "$P"    # 스레드별 상태
tail -f /var/log/agent-app/agent_app.log       # 앱이 스스로 남기는 로그
```

**5. 결과 위치와 정리**

`/var/lib/agent-lab/experiments/<시각>-<이름>/`에 `run.txt`(종료 방식), `proc.csv`·`worker/proc.csv`(1초 표본), `threads.csv`, `app.stdout.log`, `app-logs/`(앱 로그 사본)가 남습니다. 원본 기록은 Git에 올리지 않습니다(`.gitignore`). 끝난 뒤에는 남은 프로세스와 포트를 확인합니다.

```bash
pgrep -af '^/opt/agent-app/agent-leak-app' || echo "앱 프로세스 없음"
ss -H -ltn 'sport = :15034' | wc -l     # 0 이어야 한다
grep oom_kill /proc/vmstat
```

---

## 장애 재현 및 원인 분석

세 장애를 같은 네 단계(현상과 관측 → 결과와 원인 → 조치와 Before/After → 결론과 자료)로 설명합니다. 수치는 모두 2026-12-04 실측입니다. 로그는 저장소 증거 파일에서 옮긴 **발췌**이며, 줄 앞의 날짜(`2026-12-04`)만 생략했습니다. 관제 기록은 1초 간격 표본이므로 표본 사이의 짧은 변화와 정확한 종료 순간은 표본에 없을 수 있습니다. 생존 시간은 래퍼가 단조 시계로 잰 `run.txt`의 `duration_ms`를 씁니다.

### Case 1 — Memory Leak / OOM

**① 발생 현상과 관측**

`MEMORY_LIMIT`을 128·200·256으로 주면(시험한 값) worker의 메모리가 쉬지 않고 늘다가, 한도를 넘는 순간 프로세스가 끝납니다. 한도가 작을수록 빨리 끝났습니다.

- `monitor.sh watch`: 1초마다 worker의 RSS(`/proc/PID/status`의 `VmRSS`, 커널이 잰 실제 메모리 사용량)
- 앱 로그: `Current Heap`(앱이 스스로 보고하는 값)과 종료 메시지
- 커널 OOM killer 확인: 실행 전후 `/proc/vmstat`의 `oom_kill`, `dmesg`의 OOM 줄

**② 실험 결과와 원인 분석**

```text
12:06:21,718 [INFO] [MemoryWorker] Current Heap: 275MB
12:06:21,718 [CRITICAL] [MemoryGuard] Memory limit exceeded (275MB >= 256MB) / (Recommend Over 256MB)
12:06:21,718 [CRITICAL] [MemoryGuard] Self-terminating process 42496 to prevent system instability.
```

`42496`은 `run.txt`의 `worker_pid`와 같습니다. 아래 그래프는 같은 실행(`MEMORY_LIMIT=256`)의 worker RSS 1초 표본 중 3초 간격 값을 KiB → MiB로 바꿔 그린 것입니다(보간 없음).

```mermaid
xychart-beta
    title "worker RSS, MEMORY_LIMIT=256 (MiB, 실측 표본)"
    x-axis "경과 시간 (초)" ["0", "3", "6", "9", "12", "15", "18", "21", "24", "27", "30"]
    y-axis "RSS (MiB)" 0 --> 300
    line [18.0, 43.0, 68.0, 93.0, 118.0, 143.0, 168.0, 193.0, 218.0, 243.0, 268.0]
```

```mermaid
xychart-beta
    title "MEMORY_LIMIT별 생존 시간 (초, run.txt duration_ms)"
    x-axis "MEMORY_LIMIT (MB)" ["128", "200", "256"]
    y-axis "생존 시간 (초)" 0 --> 40
    bar [17.5, 23.5, 32.7]
```

| `MEMORY_LIMIT` | 생존 | 마지막 Heap 로그 | worker RSS 표본 최대값 (1초 간격) | `ru_maxrss_kib` (`run.txt`) | 종료 (`run.txt`) | `oom_kill` |
| --- | --- | --- | --- | --- | --- | --- |
| 128 | 17.5 s | 150 MB | 146,368 KiB | 171,776 KiB | `signal=KILL`, `wrapper_sent=none` | 0 → 0 |
| 200 | 23.5 s | 200 MB | 197,684 KiB | 223,196 KiB | 같음 | 0 → 0 |
| 256 | 32.7 s | 275 MB | 274,464 KiB | 299,860 KiB | 같음 | 0 → 0 |

- **두 최대값의 차이:** RSS 표본 최대값은 1초마다 찍은 값 중 가장 큰 값입니다. `ru_maxrss_kib`는 종료 때 커널이 알려 준 최대 RSS로, 표본 사이의 최고점도 포함하므로 더 큽니다. 둘을 섞어 쓰지 않습니다.
- **종료 값의 의미:** `signal=KILL`은 `supervise.py`가 `wait4`로 받은 **부모** 프로세스의 종료 상태입니다. worker가 MemoryGuard 때문에 끝났다는 것은 앱 로그(`Self-terminating process <worker PID>`)에 근거한 판단입니다.
- **관측:** RSS가 앱의 Heap 로그와 같은 계단(약 3초마다 25 MB, 약 8.2 MB/s)으로 줄지 않고 늘었습니다. 한도를 넘은 Heap 값이 로그에 찍힌 같은 밀리초에 `MemoryGuard` 로그가 찍혔습니다.
- **추론:** 앱 내부의 `MemoryWorker`가 할당한 메모리를 해제하지 않는 것(메모리 누수)으로 보입니다. 앱 자신의 감시 기능 `MemoryGuard`가 한도 초과를 알리고 프로세스를 끝낸 것으로 해석합니다. 누수가 어떤 자료구조에서 생기는지, MemoryGuard가 무엇을 재는지는 바이너리를 보지 않는 한 알 수 없습니다.

**MemoryGuard와 커널 OOM Killer는 다릅니다.**

| | 앱의 MemoryGuard (이번 결과) | 커널 OOM Killer |
| --- | --- | --- |
| 누가 판단하나 | 앱이 자기 한도(`MEMORY_LIMIT`)와 비교 | 커널이 시스템 메모리 부족을 감지 |
| 남는 흔적 | 앱 로그 `Self-terminating process <PID>` | `oom_kill` 카운터 증가, `dmesg`의 `Killed process` |
| 이번 실험 | 3회 모두 있음 | `oom_kill` 0 → 0, `dmesg` OOM 줄 없음 |

15 GiB 머신에서 약 300 MB 이하만 썼으므로 시스템 메모리 부족 상황도 아니었습니다. 앱의 Heap(MB, 앱이 계산한 값)과 RSS(KiB, 커널이 잰 상주 메모리)는 이번에 거의 같은 속도로 늘었지만, 서로 다른 지표이므로 항상 같다고 가정하지 않습니다.

**③ 조치 및 Before & After**

- **Before:** `MEMORY_LIMIT=128/200/256` → 누수 시나리오, 17.5–32.7초 뒤 MemoryGuard 종료(3/3).
- **After:** `MEMORY_LIMIT=300/512`에서는 누수 시나리오가 시작되지 않았습니다(5회, 대신 CPU 시나리오). 세 값을 모두 권장 범위로 둔 `512/30/false`에서는 Heap이 525 MB에서 `Memory Cache Flushed. Process Stabilized.`로 되돌아가는 정상 동작을 보였고, 150초 시간 제한까지 MemoryGuard 종료가 없었습니다.

**④ 결론 및 상세 자료**

메모리 누수는 시간에 따른 RSS 증가로, 종료 주체는 앱 로그·래퍼 기록·커널 카운터를 함께 봐서 판별했습니다. 한도를 올리는 것은 **누수를 고친 것이 아니라** 죽는 시점을 늦추거나 시나리오를 바꾼 임시 조치이며, 근본 수정은 누수 코드를 고치는 것입니다. "한도를 올리면 오래 산다"는 128–256 구간에서만 측정했습니다.

[OOM 리포트](docs/reports/issue-1-oom-memoryguard.md) · [증거 oom-memoryguard.txt](docs/evidence/m1.2-m1.4/oom-memoryguard.txt) · [커널 확인 wrapper-and-kernel-checks.txt](docs/evidence/m1.2-m1.4/wrapper-and-kernel-checks.txt)

### Case 2 — CPU Spike / CPU Threshold

**① 발생 현상과 관측**

`CPU_MAX_OCCUPY`를 80·100으로 주면 앱의 `CpuWorker`가 보고하는 부하가 계속 오르다가, 약 50%를 기록하고 약 0.1초 뒤 `CPU Threshold Violated!`를 남깁니다. 그 직후(래퍼가 종료를 확인한 시각 기준 2–4 ms 안) 프로세스가 SIGTERM으로 끝납니다.

- 앱 로그: `Current Load`(앱 내부 값)와 종료 메시지
- `monitor.sh watch`: worker `proc_cpu_pct`(코어 1개 = 100)와 머신 전체 `sys_cpu_pct`
- 실행 중 별도 셸의 `ps -L`·`top -b -H` 표본(스레드별 `%CPU`), 종료 후 커널이 집계한 CPU 시간 `ru_utime_s`

**② 실험 결과와 원인 분석**

```text
12:10:30,951 [INFO] [CpuWorker] Started. Maximum CPU Limit: 100%
12:10:30,951 [INFO] [CpuWorker] Current Load: 5.00%
12:10:52,774 [INFO] [CpuWorker] Current Load: 50.61%
12:10:52,876 [CRITICAL] [CpuWorker] CPU Threshold Violated! (50.61000000000001%).
```

`run.txt`는 `exit_kind=signal`, `signal=TERM`, `wrapper_sent=none`이었습니다. 래퍼는 신호를 보내지 않았습니다. 로그와 표준 출력 어디에도 `Watchdog`이라는 단어는 없습니다.

**앱 내부 Load와 OS 측정값은 서로 다른 지표입니다.** 아래 값은 위반으로 끝난 6회 실행 전체의 범위입니다. 단, `ps -L` 행은 `m13-cpu-occ100` 한 실행 중에 얻은 표본 2개입니다.

| 지표 | 누가 쟀나 | 기준 | 관측값 |
| --- | --- | --- | --- |
| `Current Load` | 앱 자신 (로그) | 앱 내부 계산, 정의 미공개 | 5% → **50.61–54.52%**에서 위반 |
| `proc_cpu_pct` (worker) | `monitor.sh watch` 1초 표본 | 코어 1개 = 100 | 표본 최대 **4–5** |
| `sys_cpu_pct` | `monitor.sh watch` 1초 표본 | 머신 전체 = 100 | 표본 최대 **1.17** |
| `ps -L` `%CPU` (worker) | 실행 중 표본 (`m13-cpu-occ100`, 2개) | 코어 1개 = 100 | **0.7 이하** |
| `ru_utime_s` | 커널 (`wait4`) | 실행 동안 쓴 사용자 CPU 초 | 24–36.5초 동안 **0.31–0.47초** |

- **관측:** 시험한 조합 300/80·512/80·512/100에서 내부 부하가 약 50%에서 위반되고 SIGTERM으로 끝났습니다(6/6). 80과 100 모두 약 50%에서 위반했으므로 위반 기준은 `CPU_MAX_OCCUPY` 자체가 아니라 50% 근처로 보입니다. `proc_cpu_pct`는 표본 사이에 쌓인 CPU 시간의 차이로 계산하므로 표본 사이의 사용량도 1초 평균으로 반영됩니다(1초보다 짧은 순간 최고치는 평균에 묻힐 수 있습니다). 실행 전체의 누적값 `ru_utime_s`도 작았습니다.
- **추론:** `CpuWorker`에는 자기 부하 지표가 임계를 넘으면 자기 프로세스를 끝내는 감시 로직(Watchdog 역할)이 있는 것으로 보입니다. OS 측정 CPU가 오르지 않았으므로, 이 환경에서 `Current Load`는 실제로 CPU를 쓰는 연산이 아니라 앱 내부에서 만든 값으로 **보입니다**. 내부 구현을 보지 않고는 확정할 수 없습니다.

**③ 조치 및 Before & After** (모두 `MEMORY_LIMIT=512`, `MULTI_THREAD_ENABLE=false`; 80 → 100만 바꾼 비교도 포함)

| `CPU_MAX_OCCUPY` | 시나리오 | 앱 Load | 결과 | worker `proc_cpu_pct` 표본 최대 |
| --- | --- | --- | --- | --- |
| 80 (4회) | CpuWorker | 50–55%에서 위반 | 24.1–36.5 s 뒤 SIGTERM | 4–5 |
| 100 | CpuWorker | 50.61%에서 위반 | 24.0 s 뒤 SIGTERM | 4 |
| 30 | Healthy | 30%에서 `Peak reached` → cooldown 반복 | **150초 시간 제한까지 생존** | 10 |
| 10 | Healthy | 10%에서 cooldown 반복 | **150초 시간 제한까지 생존** | 6 |

`MEMORY_LIMIT=300`·`CPU_MAX_OCCUPY=80` 1회도 24.1초 뒤 같은 방식으로 끝났습니다(위반 6회에 포함). 30·10 실행은 래퍼의 시간 제한(`stop_reason=max_runtime`)으로 끝났으며, 150초 이후의 생존은 확인하지 않았습니다.

**④ 결론 및 상세 자료**

- 공식 요구의 "특정 프로세스 CPU 급상승을 관제 도구로 확인"은 **확인하지 못했습니다**. 이 항목은 PARTIAL입니다.
- 그래서 "CPU가 실제로 내려갔다"는 Before/After는 말할 수 없습니다. 비교는 앱 로그의 부하 곡선, 종료 여부, 생존 시간으로 했습니다.
- 요구사항의 "Watchdog 종료 로그"에 `CPU Threshold Violated!`가 해당한다는 것은 판단이며, 명칭이 달라 Owner 확인이 필요합니다.
- 40·50·60 같은 경계 값, 다른 하드웨어(Apple Silicon)에서의 실제 CPU 양상은 시험하지 않았습니다.

[CPU 리포트](docs/reports/issue-2-cpu-threshold.md) · [증거 cpu-threshold.txt](docs/evidence/m1.2-m1.4/cpu-threshold.txt) · [실행 중 표본 live-samples.txt](docs/evidence/m1.2-m1.4/live-samples.txt)

### Case 3 — Deadlock

**① 발생 현상과 관측**

`MULTI_THREAD_ENABLE=true`로 실행하면 부팅 약 9초 뒤 두 작업 스레드가 `BLOCKED`를 남기고, 그 뒤로 로그가 한 줄도 늘지 않습니다. 프로세스는 죽지 않아 래퍼의 시간 제한으로만 끝났습니다(2/2).

- 앱 로그: 마지막 줄과 그 뒤로 새 줄이 없는지
- `monitor.sh watch`: `proc.csv`(CPU·RSS·스레드 수)와 `threads.csv`(스레드별 `wchan`, 커널 안에서 기다리는 함수)
- 실행 중 `ps -L`(스레드 TID·상태)·`top -H`(스레드별 CPU) 표본

**② 실험 결과와 원인 분석**

```text
12:16:43,865 [INFO] [AgentWorker][Worker-Thread-1] LOCK ACQUIRED: [Shared_Memory_A]. (Holding...)
12:16:43,866 [INFO] [AgentWorker][Worker-Thread-2] LOCK ACQUIRED: [Socket_Pool_B]. (Holding...)
12:16:45,876 [INFO] [AgentWorker][Worker-Thread-1] WAITING for [Socket_Pool_B]... (Status: BLOCKED)
12:16:45,877 [INFO] [AgentWorker][Worker-Thread-2] WAITING for [Shared_Memory_A]... (Status: BLOCKED)
```

(발췌: 두 `WAITING` 줄 앞의 `Need resource ...` 줄은 생략했습니다. 원문은 [deadlock.txt](docs/evidence/m1.2-m1.4/deadlock.txt)에 있습니다.)

| 증거 | 첫 실행 (90초 제한) | 반복 실행 (60초 제한) |
| --- | --- | --- |
| PID 존재 | 시간 제한까지 유지 | 같음 |
| `proc_cpu_pct` | 스레드 생성 뒤 표본 모두 0.00 | 같음 |
| RSS | 18,560 → 18,528 KiB (증가 없음) | 18,476 KiB 고정 |
| 작업 스레드 `wchan` (`threads.csv`) | 두 스레드 모두 83표본 중 81이 `futex_wait` (나머지는 대기 전 `do_select`) | 53표본 중 51이 `futex_wait` |
| `ps -L` / `top -H` (실행 중 표본) | 세 TID 모두 `SNl` / `top -H` 0.0% | 표본 없음 |
| 종료 | `stop_reason=max_runtime`, 래퍼 SIGTERM | 같음 |

실행 중 `ps -L`의 `WCHAN` 열은 `-`로 보였고, `futex_wait`는 root로 `/proc/PID/task/*/wchan`을 읽은 `threads.csv`에서 확인했습니다. `proc.csv`의 `vol_ctxt`(14·16 고정)는 주 스레드만의 값이고 정상 실행에서도 고정되어 있었으므로 근거로 쓰지 않습니다.

아래 그림은 로그에 근거해 그린 **추론 개념도**입니다. 제공 바이너리의 실제 코드를 확인한 것이 아닙니다.

```mermaid
flowchart LR
    T1(["Worker-Thread-1"])
    T2(["Worker-Thread-2"])
    A[("Shared_Memory_A")]
    B[("Socket_Pool_B")]
    A -- "점유 중" --> T1
    T1 -. "요청·대기 BLOCKED" .-> B
    B -- "점유 중" --> T2
    T2 -. "요청·대기 BLOCKED" .-> A
```

- **관측:** 로그상 Thread-1은 A를 쥔 채 B를 기다리고, Thread-2는 B를 쥔 채 A를 기다립니다. 두 작업 스레드 모두 커널의 `futex_wait`에 있습니다. 정상 조건의 작업 스레드는 `do_select`(시간 대기)였습니다.
- **추론:** 두 스레드가 자원 두 개를 서로 반대 순서로 잡아 **순환 대기**가 생긴 것으로 봅니다. 상호 배제·점유 대기·비선점·순환 대기의 네 조건과 맞습니다. Linux에서 사용자 공간 락을 기다리는 스레드는 보통 `futex`로 잠들므로 `futex_wait`와도 맞습니다. 실제 락 구현이 무엇인지는 확정할 수 없습니다.
- **CPU·메모리가 멈춘 이유:** 잠든 스레드는 스케줄되지 않으므로 CPU를 쓰지 않고 새 메모리도 할당하지 않습니다. 계속 돌며 확인하는(spin) 방식이었다면 CPU가 높았을 것입니다. 그래서 이런 장애는 CPU·메모리 경보에 걸리지 않고, 로그 정지와 스레드의 대기 지점(`wchan`)으로 잡아야 합니다.

**③ 조치 및 Before & After** (모두 `MEMORY_LIMIT=512`, `CPU_MAX_OCCUPY=30`)

| | `MULTI_THREAD_ENABLE=true` (2회) | `false` (`m13-cpu-occ30`) |
| --- | --- | --- |
| 로그 | `BLOCKED` 2줄 뒤 정지 | Scheduler 작업 1.1초 만에 완료, 150초 동안 계속 진행 |
| CPU / RSS | 0 / 고정 | 오르내림 |
| 작업 스레드 `wchan` | `futex_wait` | `do_select` |
| 끝 | 래퍼 시간 제한 | 래퍼 시간 제한 |

`false`는 동시 실행을 끄는 임시 조치입니다. 근본 수정은 모든 스레드가 같은 순서로 락을 잡거나(lock ordering), 두 자원을 한 번에 얻거나, 타임아웃을 두고 실패하면 놓는 것(`try_lock`)입니다.

**④ 결론 및 상세 자료**

PID는 살아 있는데 로그·CPU·메모리가 멈췄고, 작업 스레드가 락 대기 지점에 있었습니다. 순환 대기 구조는 로그와 커널 대기 지점에서 추론한 것입니다. `true`에 누수·CPU 조건을 함께 준 경우는 시험하지 않았습니다.

[Deadlock 리포트](docs/reports/issue-3-deadlock.md) · [증거 deadlock.txt](docs/evidence/m1.2-m1.4/deadlock.txt) · [실행 중 표본 live-samples.txt](docs/evidence/m1.2-m1.4/live-samples.txt)

### 세 장애 종합 비교

| | Memory Leak / OOM | CPU Threshold | Deadlock |
| --- | --- | --- | --- |
| 핵심 관측 지표 | worker RSS 증가 | 앱 로그 `Current Load` (OS CPU는 오르지 않음) | 로그 정지, CPU 0, 작업 스레드 `futex_wait` |
| 프로세스 상태 | 살아 있는 동안 메모리만 증가 | CPU 거의 사용 안 함 | 살아 있으나 진행 없음 |
| 종료 | 앱 로그의 자체 종료 후 SIGKILL (17.5–32.7 s) | 위반 로그 직후 SIGTERM (24.0–36.5 s) | 스스로 끝나지 않음 (래퍼가 종료) |
| 종료 판별 근거 | `MemoryGuard` 로그, `wrapper_sent=none`, `oom_kill` 0 → 0 | `Threshold Violated` 로그, `wrapper_sent=none` | `stop_reason=max_runtime` |
| 주로 쓴 명령·도구 | `monitor.sh watch`, `ps`, `/proc/vmstat`, `dmesg` | `monitor.sh watch`, `top -H`, `ps -L` | `ps -L`, `top -H`, `threads.csv`의 `wchan` |
| 변경한 환경변수 | `MEMORY_LIMIT` 128/200/256 ↔ 300/512 | `CPU_MAX_OCCUPY` 80/100 ↔ 30/10 | `MULTI_THREAD_ENABLE` true ↔ false |

명령별 옵션과 CSV 열의 뜻은 [관제 설계](docs/monitoring.md)와 [재실습 가이드 §3](docs/hands-on-guide.md#3-관찰-도구-기본기-모든-실험에-공통)에 있습니다.

---

## 보너스 — 스케줄링 분석

정상 시나리오 3회의 앱 로그에서 `[Scheduler]`와 `[Thread-A/B/C]` 줄을 뽑았습니다. 추가 실험은 하지 않았습니다.

```text
A 20→40% → Preempted │ B 20→40% → Preempted │ C 20→40% → Preempted
A 60→80% → Preempted │ B 60→80% → Preempted │ C 60→80% → Preempted
A 100%               │ B 100%               │ C 100%  → All tasks completed (약 1.1초)
```

- **관찰:** 세 작업이 A→B→C 순서로 돌아가며, 한 번에 약 100 ms(두 단계)만 실행하고 `Preempted. Progress saved`로 양보한 뒤 다음 차례에 `Resumed`로 이어 갑니다. 3회 모두 같은 순서였습니다.
- **추론:** 고정된 시간 몫과 순환 순서가 보이므로 **Round-Robin**과 가장 잘 맞습니다. A가 끝나기 전에 B가 시작되므로 FCFS가 아닙니다. 세 작업이 같은 몫을 받아 Priority의 근거는 없습니다(같은 우선순위끼리 RR을 하는 혼합 방식은 배제하지 못합니다).

| 방식 | 장점 | 단점 | 어울리는 서비스 |
| --- | --- | --- | --- |
| Round-Robin | 응답 시간이 고르고 기아가 없음 | 문맥 교환 비용, 긴 작업 완료가 늦음 | 대화형·시분할 시스템, 웹 요청 처리 |
| FCFS | 단순하고 문맥 교환이 적음 | 긴 작업이 뒤의 짧은 작업을 붙잡음(호위 효과) | 배치 처리, 인쇄 큐 |
| Priority | 중요한 작업을 먼저 처리 | 낮은 우선순위의 기아, 우선순위 역전 | 실시간·제어 시스템, 장애 알림 |

**한계:** 이것은 앱 안의 작업 스케줄러가 남긴 로그에 대한 추론입니다. Linux 커널 스케줄러(CFS/EEVDF)는 로그만으로 판정할 수 없습니다. 상세는 [bonus-scheduling.md](docs/reports/bonus-scheduling.md)에 있습니다.

---

## 검증 결과 및 현재 한계

### 검증 종류

| 종류 | 범위 | 결과 |
| --- | --- | --- |
| **제공 앱 실험** | 2026-12-04, 15회 실행 / 14회 기록 보존 | 장애 시나리오 재현과 전후 비교. 14회 모두 끝난 뒤 앱 프로세스 0, LISTEN 0, `oom_kill` 0 → 0 |
| **관제 도구 자체 시험** | 합성 프로세스(`tests/fake-agent.py`)로 `tests/monitor-selftest.sh` 실행 | **145/145 통과** ([출력](docs/evidence/m1.2-monitor-selftest.txt)). 실제 앱이 아닌 합성 시험입니다. 앱 로그 디렉터리가 비어 있을 때만 도는 5개는 조건에 따라 건너뛰었고 145에 포함하지 않았습니다 |
| **시연 준비 스크립트 시험** | `/bin/bash tests/prepare-demo-test.sh` (Bash 3.2, stub 및 PTY) | stub·PTY 시험 113/113 통과. 실제 Mac(기존 `b4-2-lab`)에서는 `--bootstrap` 11단계 전체 통과(PASS 27, `changed=0`): 가짜 리스너가 Mac의 루프백으로만 전달되고 종료 뒤 포트가 비는 것까지 확인. 새 Mac의 Machine 생성·키 입력, LAN 설정 변경·OrbStack 재시작은 **실제 확인 전** |
| **소스·문서 검토** | Codex 읽기 전용 검토 (M1.2 산출물 4회, 이번 README 정비 4회) | M1.2 4차 PASS, README 정비 수정 권고 반영 ([RESUME 검토 기록](docs/mission/RESUME.md)) |

### 공식 요구사항 판정 (증빙 색인 기준)

| 상태 | 항목 |
| --- | --- |
| PASS (6) | 1 실행 조건 · 2 OOM 관측·MemoryGuard 로그 · 3 `MEMORY_LIMIT` 비교 · 5 `CPU_MAX_OCCUPY` 비교 · 6 Deadlock 증명·추론 · 7 `MULTI_THREAD_ENABLE` 비교 |
| PARTIAL (1) | 4 CPU 급상승 관측 — 관제 도구로 확인하지 못함, `Watchdog` 명칭 미확인 |
| 작성·검토 대기 (2) | 8 리포트 4개 절 포함 · 9 필수 증거 첨부 |

### 미검증·미완료

- 최종 `supervise.py`(PID 재사용 방지 보강 후)로는 제공 앱을 다시 실행하지 않았습니다. 앱 실행 14회는 그 이전 버전으로 했습니다.
- 포트 노출: Owner가 OrbStack 설정을 `machines.expose_ports_to_lan: false`로 바꾸고 가짜 리스너로 Mac 쪽 LISTEN이 `127.0.0.1:15034`뿐임을 확인했습니다(Owner 확인). 다른 컴퓨터에서의 접근 시험, 가짜 리스너 종료 후 정리 확인, 실제 앱을 다시 실행한 상태의 포트 확인은 **미검증**입니다.
- 시나리오 경계(`MEMORY_LIMIT` 256–300, `CPU_MAX_OCCUPY` 30–80), 조건 조합, 다른 하드웨어는 시험하지 않았습니다.
- GitHub Issue 등록, 제출, 동료평가는 아직 하지 않았습니다. 공식 요구사항은 정리본으로 확인했으며 전문·원본 PDF와 글자 단위로 대조하지는 못했습니다([START_GATE](docs/mission/START.md#start_gate)).

---

## 동료평가 및 관련 자료

### 학습 목표와 수행 근거

| 학습 목표 | 근거 |
| --- | --- |
| 프로세스의 메모리 상태를 관찰해 원인 추론 | worker RSS 시계열, MemoryGuard와 커널 OOM Killer 구분 ([Case 1](#case-1--memory-leak--oom)) |
| 프로세스의 CPU 상태 관찰 | 프로세스·시스템 CPU 분리 측정, 앱 Load와의 차이 기록 ([Case 2](#case-2--cpu-spike--cpu-threshold)) |
| 스레드 상태 관찰과 락 대기 추론 | `ps -L`·`top -H`·`wchan`, 순환 대기 추론 ([Case 3](#case-3--deadlock)) |
| 환경변수로 원인 검증 | 세 변수의 Before/After |
| 기술 리포트 작성 | Issue 형식 리포트 3건 |

공식 동료평가 문항은 아직 확보하지 않았습니다. 아래 시연 자료는 공식 미션 요구사항을 기준으로 정리한 것이며, 평가 통과를 판정하지 않습니다.

### 자료

| 자료 | 언제 보나 |
| --- | --- |
| [통합 보고서](MISSION_REPORT.md) | 세 장애의 증거, 전후 비교, 대응 우선순위, 개선 제안을 한 번에 볼 때 |
| [동료평가 시연 안내서](docs/peer-review.md) | 터미널 하나에서 세 장애의 실제 시연 또는 기록 학습, 종합 비교 (실측 시간 미확인)
| [상세 실습 문서](docs/peer-review-detail.md) | 명령어를 직접 입력하며 STEP별 원리를 학습할 때 |
| [명령어 학습 안내서](docs/peer-review-command-guide.md) | 명령의 의미·옵션·출력 읽는 법을 익힐 때 |
| [평가 체크리스트](docs/peer-review-checklist.md) | 공식 요구사항과 AI 사전평가별 메뉴·스토리·보고서·증거·판정을 찾을 때 |
| AI 사전평가 기록 | [1차 3/20](docs/mission/ai-assessment-r1.md) · [2차 18/20](docs/mission/ai-assessment-r2.md) (미통과 #5·#15, 남은 기회 1회. 공식 요구사항과 별개) |
| [재실습 가이드](docs/hands-on-guide.md) | 혼자 처음부터 전체 실험을 반복할 때 |
| 장애 분석 리포트 | 결론과 근거를 확인할 때: [OOM](docs/reports/issue-1-oom-memoryguard.md) · [CPU](docs/reports/issue-2-cpu-threshold.md) · [Deadlock](docs/reports/issue-3-deadlock.md) · [보너스](docs/reports/bonus-scheduling.md) |
| [미션 스토리][story] | 프로세스·메모리·락·스케줄링 개념을 그림으로 이해할 때 |

그 밖의 자료:

- [관제 설계](docs/monitoring.md) · [관제 도구 연습 (합성 프로세스)](docs/lab-guide.md)
- 증거: [실험 기록 발췌](docs/evidence/m1.2-m1.4/) · [증빙 색인](docs/mission/evidence.md)
- 선행 미션: [Codyssey_B4-1](https://github.com/hyun02063185-AX-beginner/Codyssey_B4-1)

[story]: https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story

### 프로젝트 운영 자료

[Notion 미션 카드](https://app.notion.com/p/3d462d4e038081e4afddc74379e1602b) · [운영 표준](https://app.notion.com/p/42962d4e03808166a75fd2f5383b0d9e) · [START](docs/mission/START.md) · [RESUME](docs/mission/RESUME.md) · [AGENTS.md](AGENTS.md)

README의 설명 구성은 [Codyssey_B3-2](https://github.com/hyun02063185-AX-beginner/Codyssey_B3-2) README와, 그 작성 때 참고한 동료의 [wasw2123/cds-b3-2](https://github.com/wasw2123/cds-b3-2) README의 목차 방식을 참고했습니다. 내용은 이 저장소의 실험 기록에 근거해 독립적으로 작성했습니다.
