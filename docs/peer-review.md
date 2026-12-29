# B4-2 동료평가 시연 안내서

Mac에서 터미널 하나로 세 가지 장애를 관찰하고, 원인을 설명하는 안내서입니다.
직접 명령어를 입력하며 배우려면 [상세 실습 문서](peer-review-detail.md)를 참고하세요.

## A. 미션 소개

컴퓨터가 갑자기 느려지거나 멈췄을 때 무엇이 문제인지 알아야 같은 장애를 예방할 수 있습니다.
이번 미션에서는 세 가지 장애를 일으키는 제공 Agent를 Linux에서 실행했습니다.
Agent는 서버에서 동작하는 프로그램입니다.

- **메모리 누수(Memory Leak)** — 사용한 메모리가 반환되지 않아 계속 늘어납니다.
- **CPU 과점유(CPU Spike)** — 프로그램의 계산 작업이 많아 처리 능력이 부족해질 수 있습니다.
- **교착상태(Deadlock)** — 서로 필요한 자원을 잡고 상대를 기다려 작업이 멈춥니다.

Linux에서 프로그램의 자원 사용량과 상태를 시간에 따라 기록하면 장애가 발생한 순간을 앱 로그와 대조할 수 있습니다.
이를 바탕으로 장애별 원인을 추론하고, 환경변수를 변경하여 전후 결과를 비교했습니다.
최종 분석은 [통합 기술 보고서](../MISSION_REPORT.md)와 [장애별 보고서 3건](#step-6)에 있습니다.

<a id="step-1"></a>
<a id="step-1-애플리케이션과-프로세스-구조-1분"></a>

## B. 실습 환경과 프로그램의 역할

```mermaid
flowchart TD
    subgraph Mac["Mac"]
        Orb["OrbStack<br/>Linux 실행 환경"]
        Auto["자동 시연 프로그램<br/>환경변수 설정 · 실행 관리"]
    end
    Orb --> Ubuntu
    Auto --> Wrapper
    subgraph Ubuntu["Ubuntu · b4-2-lab"]
        Wrapper["Wrapper<br/>Agent와 Watch 실행"]
        Wrapper --> Agent["제공 Agent<br/>장애 발생"]
        Wrapper --> Watch["Watch<br/>Linux 자원 관측"]
        Watch -->|관찰| Agent
        Agent --> AppLog["앱 로그"]
        Watch --> LinuxData["관제 데이터"]
        Wrapper --> Run["실행·종료 기록"]
    end
    AppLog --> Compare["로그와 관제 결과 비교"]
    LinuxData --> Compare
    Run --> Compare
    Compare --> Result["장애 발견 → 원인 분석 → 조치 검증"]
```

| 프로그램 | 역할 |
| --- | --- |
| OrbStack | Mac에서 격리된 Ubuntu 실행 환경 제공 |
| 자동 시연 프로그램 | Mac 메뉴에서 실험 조건 지정, 실행 시작·관리, 기록 표시 |
| Wrapper (`run-agent.sh`, `supervise.py`) | 일반 사용자로 Agent와 Watch를 시작하고 시간 제한과 종료 기록 관리 |
| 제공 Agent (`agent-leak-app`) | 장애 시나리오 수행, 앱 로그 기록 |
| Watch (`monitor.sh watch`) | Linux의 프로세스 자원을 1초 간격으로 관측, CSV 기록 |

자동 시연 프로그램은 Mac에서 Wrapper를 호출하고, 실제 Agent와 Watch는 Ubuntu 안에서 실행됩니다.
Wrapper의 권한·프로세스 식별·종료 처리 방식은 [상세 문서 STEP 1](peer-review-detail.md#step-1)에 있습니다.

<a id="step-0"></a>
<a id="step-0-linux-실습-환경-준비-1분"></a>

## C. 시연 진행 안내

실습 환경 준비가 끝난 Mac 터미널에서 저장소 루트로 이동합니다. 시연에 필요한 명령은 하나입니다.

```bash
bash scripts/demo.sh
```

프로그램이 준비 상태를 읽기 전용으로 점검한 뒤 모드를 선택합니다.
**실제 시연**은 제공 Agent를 실행하며, **기록 학습**은 2026-12-04의 기존 실측 자료를 보여 줍니다.
Windows 등 실습 환경이 없는 경우 Git Bash와 Python 3.9 이상으로 기록 학습을 할 수 있습니다.

<details>
<summary>실습 환경 준비가 아직 필요할 때</summary>

Mac에서 `bash scripts/prepare-demo.sh --bootstrap`을 실행하여 포트 전달 확인과 정리까지 마치세요.
[준비 방법](../README.md#0-quick-start--환경-준비-및-시연-시작)을 참고하세요.

</details>

### 메뉴별 진행

| 메뉴 | 화면에서 볼 것 | 말할 것 | 미션 스토리 |
| --- | --- | --- | --- |
| 1. 메모리 누수 | Heap 로그, RSS 증가, MemoryGuard 종료 로그, oom_kill 전후 | 기존 기록에서 Heap과 RSS가 함께 늘었습니다. MemoryGuard 로그와 커널의 oom_kill 횟수가 그대로인 점을 근거로 앱 보호 기능이 종료를 일으킨 것으로 판단합니다(추론). | [5][s5] · [6][s6] |
| 2. CPU 과점유 | 앱 Current Load 최대, Linux CPU 최대, 임계 위반 로그 | 앱이 보고한 부하가 높아져 임계 위반 로그가 남았습니다. Linux가 따로 측정한 CPU 최대 표본에서는 기존 실측의 급상승이 관측되지 않았습니다. | [7][s7] · [8][s8] |
| 3. 교착상태(데드락) | 락 획득·대기 로그, 살아 있는 PID, 로그 정지 시간, TID별 대기 지점 | 서로 필요한 자원을 기다린다는 로그가 나오고 PID는 살아 있는데 새 로그가 멈춥니다. 이 기록과 작업 스레드의 대기 지점을 근거로 순환 대기를 추론하고 설정 변경 후 작업 진행을 확인합니다. | [9][s9] · [10][s10] · [11][s11] · [12][s12] |
| 4. 실험 결과 비교 | 세 장애의 조건, 생존 시간, 최대 자원 표본, 출처 | Before와 After의 생존 시간·최대 자원 사용량을 비교하고 종료 주체를 설명합니다. 함께 표시된 제한 시간과 출처도 확인합니다. | [13][s13] |
| 5. 종료 / m. 모드 변경 | 메뉴 종료 또는 학습 모드 변경 | 시연을 마치거나 필요에 따라 기존 실측 기록으로 학습을 계속합니다. | — |

시연은 한 화면씩 진행합니다. Enter를 누르면 화면을 비우고 다음 단계를 보여 줍니다.

목적 → 조건 → 실시간 관제 → 결과 요약 → 조치 → After 조건 → 실시간 관제 → 결과 요약 → Before·After 비교 → 스토리, 모두 10개 화면입니다. 실제 시연과 기록 학습의 순서가 같습니다.

화면 위에는 장애 유형과 현재 단계, `화면 4 / 10`와 같은 진행 위치, 실제 시연인지 기록 학습인지가 나옵니다. 메뉴 4는 비교와 스토리 두 화면입니다.
실시간 관제 중에는 화면을 비우지 않고 로그와 관제 데이터를 이어서 출력합니다. 끝나면 정리 확인까지 읽은 뒤 Enter로 결과 요약을 봅니다. 관제 중에 누른 Enter는 무시합니다.
점검 실패나 중단이 있으면 안내를 읽을 수 있도록 Enter를 기다렸다가 메뉴로 돌아갑니다.
관제 출력과 메뉴 4의 비교는 24줄보다 깁니다. 터미널 창을 세로로 크게 열어 두면 윗부분을 보려고 스크롤하지 않아도 됩니다. 진행 위치는 맨 아래 Enter 안내에도 나옵니다.
파일이나 파이프로 출력하면 화면을 비우지 않고 이어서 씁니다.
스토리 링크에서 `o`를 입력하면 첫 화면을 브라우저에서 열 수 있습니다(Mac 터미널).

예상 실행 시간은 기존 실측과 새 Wrapper 시간 제한을 기준으로 잡았습니다. 설명 시간은 별도입니다.

| 메뉴 | Before + After 실행 시간 예상 | 새 실행 제한 |
| --- | --- | --- |
| 1 | 약 17.5 + 32.7초 | 각각 60초 |
| 2 | 약 24 + 60초 | 각각 60초 |
| 3 | 약 40 + 40초 | 각각 40초 |
| 4 | 기록 조회와 설명 | 앱 실행 없음 |

**실제 시연에서는 조건 화면(2, 6번)에서 Enter를 누르면 제공 Agent가 바로 실행됩니다.** 별도의 y/N 확인은 없으므로 조건과 최대 시간을 설명한 뒤 누르세요. 조건 화면이 나오기 전에 미리 누른 Enter는 무시합니다.
실행하지 않으려면 그 화면에서 Ctrl-C로 종료합니다. 실행하지 못한 단계는 메뉴 4의 비교표에 기존 기록으로 표시됩니다.
메뉴와 Enter 등 입력 대기 중 Ctrl-C를 누르면 시연 프로그램이 종료됩니다. 실행 중 Ctrl-C를 누르면 Wrapper의 정리를 기다리고 결과를 안내한 뒤 Enter로 메뉴에 돌아갑니다. TERM/HUP 신호는 입력 대기 중에는 바로 종료하며 실행 중에는 정리 후 종료합니다. 잔류 확인이 실패하면 이후 실제 실행은 차단되므로 안내된 명령으로 상태를 확인한 뒤 demo.sh를 다시 시작하세요.

<a id="step-2"></a>
<a id="step-2-시스템-관제-1분"></a>

### 관제 화면을 읽는 방법

| 화면 표시 | 뜻 | 색 |
| --- | --- | --- |
| `[앱 로그]` | 제공 프로그램이 기록한 문장 | 기본색 |
| `[앱 로그]` … `[CRITICAL]` | 앱이 심각한 상황으로 기록한 문장 | 붉은색 |
| `[Linux 관제]` | Watch가 Ubuntu에서 측정한 값 | 파란색 |
| `[실행 종료]` · `[정리 확인]` | 앱 종료와 잔류 확인 결과 | 녹색 |

색이 나오지 않는 환경에서도 앞머리로 누가 남긴 기록인지 구분할 수 있습니다.
앱 로그의 날짜·밀리초·`[INFO]`는 화면에서만 줄였습니다. 시각과 내용은 그대로이고 원본 기록은 바꾸지 않습니다.
PID는 실행 중인 프로세스의 번호이고, RSS는 실제 메모리에 올라와 있는 크기입니다.
기록 학습에서도 로그와 관제 표본을 시각 순서로 표시합니다. 핵심 로그가 길면 중간 줄을 생략하며 원문은 상세 기록에서 확인할 수 있습니다.

<a id="step-3"></a>
<a id="step-3-memory-leak-및-oom-분석-3분"></a>

### 메뉴 1 — 메모리 누수

Heap(앱 내부 Heap 지표)과 RSS는 서로 다른 측정값입니다. 앱이 Heap을 계산하는 방식은 미확인입니다.
한도를 올리면 종료가 늦어질 수 있습니다. 누수의 근본 원인은 여전히 남습니다.
[상세 실습](peer-review-detail.md#step-3)

<a id="step-4"></a>
<a id="step-4-cpu-장애-분석-3분"></a>

### 메뉴 2 — CPU 과점유

앱이 보고하는 Current Load와 Linux CPU%는 서로 다른 값입니다. 결과 요약과 비교표 아래에서 Current Load 최대값과 Linux CPU 최대 표본을 함께 확인합니다.
기존 실측에서는 OS CPU 급상승을 관측하지 못했고 로그에 Watchdog이라는 명칭도 없습니다. 공식 요구사항 4는 PARTIAL입니다.
[상세 실습](peer-review-detail.md#step-4)

<a id="step-5"></a>
<a id="step-5-deadlock-분석-3분"></a>

### 메뉴 3 — 교착상태(데드락)

락은 공유 자원을 한 번에 한 작업만 쓰도록 하는 장치입니다. 락 획득·대기 로그와 PID 생존, 로그 정지, 스레드 대기 위치를 함께 봅니다. 기록 학습에서는 작업 TID별 전체 대기 표본 수를 관제 출력 끝에 한 번 표시합니다.
`false`에서도 작업 스레드 두 개를 관측했습니다. 이 설정은 교착상태의 임시 회피입니다. 스택 추적을 확보하지 못해 정확한 코드 위치는 미확인입니다.
[상세 실습](peer-review-detail.md#step-5)

<a id="step-6"></a>
<a id="step-6-장애-분석-리포트와-종합-비교-2분"></a>

### 메뉴 4 — 종합 분석과 기술 보고서

시간 제한에 도달하면 Wrapper가 Agent를 종료합니다. 앱의 자체 종료와 구분하세요.
시간 제한 이후의 생존 여부는 미확인입니다. 비교표는 이번 세션의 실측값과 기존 기록의 출처를 표시합니다.

- [메모리 장애 보고서](reports/issue-1-oom-memoryguard.md)
- [CPU 장애 보고서](reports/issue-2-cpu-threshold.md)
- [교착상태 보고서](reports/issue-3-deadlock.md)

<a id="step-7"></a>
<a id="step-7-스케줄링-알고리즘-추론-1분"></a>

보너스 학습은 [스케줄링 추론](peer-review-detail.md#step-7)과 [보고서](reports/bonus-scheduling.md)를 참고하세요.

<a id="qna"></a>

## 질의응답

[상세 질의응답](peer-review-detail.md#qna)과 [평가 체크리스트](peer-review-checklist.md)에서 근거와 답변을 찾으세요.

<a id="마지막-정리"></a>
<a id="막혔을-때"></a>

메뉴 5로 종료합니다. 실제 앱을 활용한 새 자동 시연 프로그램의 동작과 전체 소요 시간은 아직 미확인입니다.
환경 점검 실패 시 기록 학습을 선택하거나 [문제 해결](peer-review-detail.md#막혔을-때)을 참고하세요.

[s5]: https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=5
[s6]: https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=6
[s7]: https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=7
[s8]: https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=8
[s9]: https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=9
[s10]: https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=10
[s11]: https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=11
[s12]: https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=12&v=2
[s13]: https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=13
