# B4-2 평가 체크리스트

공식 미션 요구사항이 **어느 시연 단계에서, 어떤 증거로 확인되는지** 찾는 색인입니다.

- 요구사항은 [증빙 색인](mission/evidence.md)에 옮겨 둔 Mission Core 9항목과 보너스 1항목입니다. **공식 동료평가 문항은 아직 확보하지 못했습니다.** 이 문서의 항목은 평가 문항이 아닙니다.
- 상태의 정본은 증빙 색인입니다. 이 문서는 그 상태를 옮겨 적었으며, 시연 문서를 정비한 것만으로 상태를 바꾸지 않았습니다.
- AI 사전평가 20개 항목은 별개의 기준이라 [아래 별도 표](#ai-사전평가-20개-항목)에서 관리합니다.
- 세 장애의 측정값과 비교표는 [통합 보고서](../MISSION_REPORT.md)에 있습니다.
- `bash scripts/demo.sh`의 메뉴로 세 장애를 실제 시연하거나 기록 학습을 할 수 있습니다. [시연 안내서](peer-review.md), [상세 직접 실습](peer-review-detail.md), [명령어 학습 안내서](peer-review-command-guide.md)를 참고하세요.

## 한눈에 보기

실제 시연 메뉴가 보여 주는 범위와 미션 스토리의 설명 범위, 기술 보고서 및 기존 증거를 함께 확인합니다. 새 자동 시연 프로그램의 실제 앱 실행 결과는 아직 미확인입니다.

| # | 요구사항 (요약) | 실제 시연 메뉴 | 스토리 화면 | 기술 보고서·원본 증거 | 상태 |
| --- | --- | --- | --- | --- | --- |
| [1](#mc1) | 사용자·환경변수·키·포트·로그 실행 조건 | 시작 점검, 1–3 | [2][s2] · [4][s4] | [첫 실행 기록](evidence/m1.2-m1.4/first-run.txt) | PASS |
| [2](#mc2) | 메모리 상승, MemoryGuard 로그 | 1 | [5][s5] · [6][s6] | [메모리 기록](evidence/m1.2-m1.4/oom-memoryguard.txt) | PASS |
| [3](#mc3) | MEMORY_LIMIT 생존 시간 비교 | 1 · 4 | [5][s5] · [6][s6] | [메모리 보고서](reports/issue-1-oom-memoryguard.md) | PASS |
| [4](#mc4) | CPU 급상승·Watchdog 로그 | 2 (앱 임계와 OS 표본) | [7][s7] · [8][s8] | [CPU 기록](evidence/m1.2-m1.4/cpu-threshold.txt) | **PARTIAL** |
| [5](#mc5) | CPU_MAX_OCCUPY 전후 비교 | 2 · 4 | [7][s7] · [8][s8] | [CPU 보고서](reports/issue-2-cpu-threshold.md) | PASS |
| [6](#mc6) | Deadlock 증명·락 대기 추론 | 3 | [9][s9] · [10][s10] · [11][s11] | [교착 기록](evidence/m1.2-m1.4/deadlock.txt) | PASS |
| [7](#mc7) | MULTI_THREAD_ENABLE 전후 비교 | 3 · 4 | [12][s12] | [교착 보고서](reports/issue-3-deadlock.md) | PASS |
| [8](#mc8) | 리포트 필수 4개 절 | 4 (결과 비교) | [13][s13] | [보고서 목록](#제출물) | 작성(검토 대기) |
| [9](#mc9) | 장애별 필수 증거 첨부 | 1–4 (관측) | [13][s13] | [증거 색인](mission/evidence.md) | 작성(검토 대기) |
| [보너스](#bonus) | 스케줄링 추론 | — | [SQ-1][sq-1] · [SQ-2][sq-2] · [SQ-3][sq-3] | [스케줄링 보고서](reports/bonus-scheduling.md) | 작성 |

PASS 6, PARTIAL 1, 작성(검토 대기) 2, 보너스 작성 1. 모두 2026-12-04 실측에 근거합니다.

### AI 사전평가 20항목의 확인 위치

2차 18/20 PASS입니다. #5·#15는 미통과이며 스택 추적은 미확보입니다. 상세 판정과 근거는 [AI 사전평가 20개 항목](#ai-사전평가-20개-항목)에 있습니다.

| # | 보완 요구 | 실제 시연 메뉴 | 스토리 화면 | 기술 보고서·원본 증거 |
| --- | --- | --- | --- | --- |
| 1 | OOM 증가 추세·비교 | 1 · 4 | [5][s5] · [6][s6] | [메모리 기록](evidence/m1.2-m1.4/oom-memoryguard.txt) |
| 2 | 한도별 생존 시간 | 1 · 4 | [6][s6] | [메모리 보고서](reports/issue-1-oom-memoryguard.md) |
| 3 | CPU 임계·종료 원인 | 2 | [7][s7] · [8][s8] | [CPU 기록](evidence/m1.2-m1.4/cpu-threshold.txt) |
| 4 | CPU 전후 비교 | 2 · 4 | [8][s8] | [CPU 보고서](reports/issue-2-cpu-threshold.md) |
| 5 | Deadlock PID·로그·자원 | 3 | [9][s9] · [11][s11] | [교착 기록](evidence/m1.2-m1.4/deadlock.txt) (미통과) |
| 6 | true/false 비교 | 3 · 4 | [12][s12] | [교착 보고서](reports/issue-3-deadlock.md) |
| 7 | Issue 형식 리포트 | 4 (결과 비교) | [13][s13] | [보고서 목록](#제출물) |
| 8 | PID·시각·핵심 로그 | 1–3 | [4][s4] · [6][s6] · [8][s8] · [11][s11] | [래퍼·커널 확인](evidence/m1.2-m1.4/wrapper-and-kernel-checks.txt) |
| 9 | 관제 데이터·CSV·주기 | 1–3 (관제 출력) | [2][s2] · [4][s4] | [관제 기록 형식](monitoring.md#4-monitorsh-watch-기록-형식) |
| 10 | 도구 선택·CPU 계산식 | 2 (표본) | [4][s4] · [7][s7] | [보고서 5-3절](../MISSION_REPORT.md#5-3-cpu-계산-기준) |
| 11 | 무응답 진단 순서 | 3 (관측) | [9][s9] · [11][s11] | [표본](evidence/m1.2-m1.4/live-samples.txt) · [보고서 6-2절](../MISSION_REPORT.md#6-2-장애가-동시에-일어났을-때) |
| 12 | 보호·경고·강제 종료 구분 | 1 | [5][s5] · [6][s6] | [래퍼·커널 확인](evidence/m1.2-m1.4/wrapper-and-kernel-checks.txt) |
| 13 | CPU 수치·종료 판단 | 2 | [7][s7] · [8][s8] | [CPU 기록](evidence/m1.2-m1.4/cpu-threshold.txt) |
| 14 | 교착상태 4대 조건 | 3 (락 로그) | [9][s9] · [10][s10] | [교착 보고서](reports/issue-3-deadlock.md) |
| 15 | 순환 대기·스택 추적 | 3 (대기 근거) | [10][s10] · [11][s11] | [교착 기록](evidence/m1.2-m1.4/deadlock.txt) (미통과) |
| 16 | 탐지·알림·샘플링 개선 | 1–3 (현 관제) | [5][s5] · [11][s11] | [보고서 5-5절](../MISSION_REPORT.md#5-5-운영-환경-개선-제안-아직-구현하지-않음) |
| 17 | 치명도·근본 예방 | 4 (비교) | [12][s12] · [13][s13] | [보고서 6-1절](../MISSION_REPORT.md#6-1-세-장애의-영향-비교) · [6-3절](../MISSION_REPORT.md#6-3-예방) |
| 18 | 동시 장애 대응 순서 | 4 (비교) | [13][s13] | [보고서 6-2절](../MISSION_REPORT.md#6-2-장애가-동시에-일어났을-때) |
| 19 | 코드 개선 대상 | 1–3 (임시 조치) | [6][s6] · [8][s8] · [12][s12] | [보고서 7절](../MISSION_REPORT.md#7-코드-수준의-개선-제안) |
| 20 | 회고·문서화·자동화 | 4 (정리) | [13][s13] | [보고서 8절](../MISSION_REPORT.md#8-회고-및-자동화-계획) |

## Mission Core

<a id="mc1"></a>

### 1. 실행 조건

> 제공 `agent-leak-app` 실행에 필요한 일반 사용자·환경변수·키·포트·로그 조건을 충족한다.

| 구분 | 내용 |
| --- | --- |
| 시연 | [STEP 0](peer-review-detail.md#step-0) · [STEP 1](peer-review-detail.md#step-1) 공통 설명, 선택한 장애 실행의 부팅 결과 |
| 확인할 명령·출력 | `check-env.sh` → `[RESULT] OK errors=0`, 앱 부팅 점검 `[1/6]`–`[6/6]` `[OK]` |
| 증적 | [first-run.txt](evidence/m1.2-m1.4/first-run.txt) · [port-exposure.txt](evidence/m1.2-m1.4/port-exposure.txt) |
| 리포트 | 해당 없음 ([README 실행 조건](../README.md#실행-조건)) |
| 미션 스토리 | [1 시스템 장애 분석][s1] · [2 실습 환경과 프로그램][s2] · [3 환경변수를 이용한 장애 재현][s3] · [4 프로세스와 관찰 대상][s4] |
| 상태 | **PASS** — 기록이 남은 14회 모두 부팅 점검 통과 |

<a id="mc2"></a>

### 2. 메모리 상승과 MemoryGuard

> OOM 케이스에서 `monitor.sh`로 메모리 상승을 관찰하고 MemoryGuard 강제 종료 로그를 식별한다.

| 구분 | 내용 |
| --- | --- |
| 시연 | [경로 A STEP 3](peer-review-detail.md#step-3) · 선택하지 않으면 기록 설명 |
| 확인할 명령·출력 | `worker/proc.csv`의 `rss_kib` 증가, `[MemoryGuard] Self-terminating process <worker PID>`, `oom_kill` 변화 없음 |
| 증적 | [oom-memoryguard.txt](evidence/m1.2-m1.4/oom-memoryguard.txt) · [wrapper-and-kernel-checks.txt](evidence/m1.2-m1.4/wrapper-and-kernel-checks.txt) |
| 리포트 | [OOM 리포트](reports/issue-1-oom-memoryguard.md) |
| 미션 스토리 | [5 메모리 누수][s5] · [6 메모리 보호와 종료][s6] |
| 상태 | **PASS** — 커널 OOM Killer가 아닌 앱의 자체 종료로 판별 |

<a id="mc3"></a>

### 3. `MEMORY_LIMIT` 비교

> `MEMORY_LIMIT` 변경 전후를 최소 2회 실행해 생존 시간 차이를 기록한다.

| 구분 | 내용 |
| --- | --- |
| 시연 | [경로 A STEP 3](peer-review-detail.md#step-3) · 선택하지 않으면 기록 설명 |
| 확인할 명령·출력 | `run.txt`의 `duration_ms`: 128 → 17,467 / 200 → 23,480 / 256 → 32,709. 경로 A는 256 실행, 128·200은 기존 실측 비교 |
| 증적 | [oom-memoryguard.txt](evidence/m1.2-m1.4/oom-memoryguard.txt) |
| 리포트 | [OOM 리포트 — Workaround & Verification](reports/issue-1-oom-memoryguard.md#workaround--verification) |
| 미션 스토리 | [5 메모리 누수][s5] · [6 메모리 보호와 종료][s6] |
| 상태 | **PASS** — 한도별 1회씩 3회 실행. 한도 변경은 임시 조치이며 누수 해결이 아님 |

<a id="mc4"></a>

### 4. CPU 급상승과 Watchdog

> CPU 케이스에서 특정 프로세스 CPU 급상승을 관제 도구로 확인하고 Watchdog 종료 로그를 식별한다.

| 구분 | 내용 |
| --- | --- |
| 시연 | [경로 B STEP 4](peer-review-detail.md#step-4) · 선택하지 않으면 기록 설명 |
| 확인할 명령·출력 | `CPU Threshold Violated!`, `signal=TERM`, `wrapper_sent=none`, 그리고 **오르지 않은** `proc_cpu_pct` |
| 증적 | [cpu-threshold.txt](evidence/m1.2-m1.4/cpu-threshold.txt) · [live-samples.txt](evidence/m1.2-m1.4/live-samples.txt) |
| 리포트 | [CPU 리포트](reports/issue-2-cpu-threshold.md) |
| 미션 스토리 | [7 CPU 사용률][s7] · [8 CPU 장애와 보호 기능][s8] |
| 상태 | **PARTIAL** |

| 요구 내용 | 결과 |
| --- | --- |
| 종료 로그 식별 | 확인(6/6). 단, `Watchdog`이라는 단어는 로그에 없음 |
| CPU 급상승을 관제 도구로 확인 | **확인하지 못함.** 앱의 Load 5 → 50%대 동안 worker `proc_cpu_pct` 최대 4–5 |

문서 보완으로는 PASS가 될 수 없습니다. 새 실측에서 OS CPU 급상승을 확인하거나, 현재 관측과 해석을 요구사항 충족으로 볼지 Owner와 평가자가 판단해야 합니다.

<a id="mc5"></a>

### 5. `CPU_MAX_OCCUPY` 비교

> `CPU_MAX_OCCUPY` 변경 전후를 비교한다.

| 구분 | 내용 |
| --- | --- |
| 시연 | [경로 B STEP 4](peer-review-detail.md#step-4) · 선택하지 않으면 기록 설명 |
| 확인할 명령·출력 | 80·100: `Threshold Violated` 후 종료 / 30·10: `Peak reached` ↔ `Cooldown complete` 반복 |
| 증적 | [cpu-threshold.txt](evidence/m1.2-m1.4/cpu-threshold.txt) · [other-runs.txt](evidence/m1.2-m1.4/other-runs.txt) |
| 리포트 | [CPU 리포트 — Workaround & Verification](reports/issue-2-cpu-threshold.md#workaround--verification) |
| 미션 스토리 | [7 CPU 사용률][s7] · [8 CPU 장애와 보호 기능][s8] |
| 상태 | **PASS** — 30·10은 150초 제한까지만 확인. OS CPU가 내려갔다는 비교는 아님 |

<a id="mc6"></a>

### 6. Deadlock 증명과 추론

> Deadlock 케이스에서 PID 존재, CPU/MEM 정체, 로그 멈춤을 증명하고 스레드/락 대기를 논리적으로 추론한다.

| 구분 | 내용 |
| --- | --- |
| 시연 | [경로 C STEP 5](peer-review-detail.md#step-5) · 선택하지 않으면 기록 설명 |
| 확인할 명령·출력 | `ps`의 PID·`etimes`, 로그 줄 수 고정, `ps -L`·`top -H`, `wchan=futex_wait`, `WAITING … BLOCKED` |
| 증적 | [deadlock.txt](evidence/m1.2-m1.4/deadlock.txt) · [live-samples.txt](evidence/m1.2-m1.4/live-samples.txt) |
| 리포트 | [Deadlock 리포트](reports/issue-3-deadlock.md) |
| 미션 스토리 | [9 스레드와 공유 자원][s9] · [10 교착상태의 발생 원리][s10] · [11 교착상태의 관찰과 진단][s11] |
| 상태 | **PASS** — 순환 대기는 로그와 커널 대기 지점에 근거한 추론 |

<a id="mc7"></a>

### 7. `MULTI_THREAD_ENABLE` 비교

> `MULTI_THREAD_ENABLE` 변경으로 deadlock 재현/회피 결과를 비교한다.

| 구분 | 내용 |
| --- | --- |
| 시연 | [경로 C STEP 5](peer-review-detail.md#step-5) · 선택하지 않으면 기록 설명 |
| 확인할 명령·출력 | `true`: 로그 정지(2/2) / `false`: 작업 완료 후 계속 진행 |
| 증적 | [deadlock.txt](evidence/m1.2-m1.4/deadlock.txt) · [cpu-threshold.txt](evidence/m1.2-m1.4/cpu-threshold.txt)의 `m13-cpu-occ30` |
| 리포트 | [Deadlock 리포트 — Workaround & Verification](reports/issue-3-deadlock.md#workaround--verification) |
| 미션 스토리 | [12 교착상태의 조치와 예방][s12] |
| 상태 | **PASS** — `false`는 회피 방법이며 근본 해결이 아님 |

<a id="mc8"></a>

### 8. 리포트 구성

> 각 케이스 리포트에 Description, Evidence & Logs, Root Cause Analysis, Workaround & Verification을 포함한다.

| 구분 | 내용 |
| --- | --- |
| 시연 | [STEP 6](peer-review-detail.md#step-6) |
| 확인할 명령·출력 | `grep -n '^## ' docs/reports/issue-*.md` → 3건 모두 네 절 존재 |
| 증적 | 리포트 자체 |
| 리포트 | [OOM](reports/issue-1-oom-memoryguard.md) · [CPU](reports/issue-2-cpu-threshold.md) · [Deadlock](reports/issue-3-deadlock.md) |
| 미션 스토리 | [13 세 가지 장애 종합 정리][s13] |
| 상태 | **작성(검토 대기)** — GitHub Issue 미등록 |

<a id="mc9"></a>

### 9. 필수 증거 첨부

> OOM/CPU/Deadlock 각각의 필수 증거 자료를 첨부한다.

| 구분 | 내용 |
| --- | --- |
| 시연 | STEP [3](peer-review-detail.md#step-3) · [4](peer-review-detail.md#step-4) · [5](peer-review-detail.md#step-5) · [6](peer-review-detail.md#step-6) |
| 확인할 명령·출력 | 각 STEP의 `기록(앱 실행 없음)` 명령 |
| 증적 | [docs/evidence/m1.2-m1.4/](evidence/m1.2-m1.4/) — 원본에서 검토·정제한 발췌 9개 파일 |
| 리포트 | 리포트 3건의 Evidence & Logs 절 |
| 미션 스토리 | [13 세 가지 장애 종합 정리][s13] |
| 상태 | **작성(검토 대기)** — CPU는 급상승 증거가 아니라 급상승을 관측하지 못한 기록 |

<a id="bonus"></a>

## 보너스 — 스케줄링 추론

> 로그 타임스탬프와 실행 순서를 분석해 Round-Robin/FCFS/Priority 중 스케줄링 알고리즘을 추론하고 장단점 및 적합 서비스 유형을 정리한다.

| 구분 | 내용 |
| --- | --- |
| 시연 | [STEP 7](peer-review-detail.md#step-7) |
| 확인할 명령·출력 | A→B→C가 약 100 ms씩 번갈아 실행, `Preempted` → `Resumed` |
| 증적 | [scheduler-bonus.txt](evidence/m1.2-m1.4/scheduler-bonus.txt) |
| 리포트 | [bonus-scheduling.md](reports/bonus-scheduling.md) |
| 미션 스토리 | [SQ-1 실행 순서 읽기][sq-1] · [SQ-2 세 방식의 시간축][sq-2] · [SQ-3 어울리는 서비스][sq-3] |
| 상태 | **작성** — 앱 내부 작업 스케줄러에 대한 추론. Linux 커널 스케줄러 판정이 아님 |

## 제출물

| 완료 기준 | 상태 |
| --- | --- |
| 장애별 Issue 형식 리포트 3건 | 작성(검토 대기), GitHub Issue 미등록 |
| PDF 또는 GitHub Repository 링크로 제출 | **미제출** |

## 추가 실험 없이는 해결할 수 없는 항목

| 항목 | 필요한 것 |
| --- | --- |
| 요구사항 4의 OS CPU 급상승 | 새 실측(다른 하드웨어나 조건 포함) 또는 요구사항 해석에 대한 판단 |
| 최종 `supervise.py`로 제공 앱 실행 | 실행 승인 후 재실습에서 확인 |
| 실제 앱 실행 중의 Mac 포트 상태(LAN 노출을 끈 뒤) | [재실습 가이드 §0](hands-on-guide.md#0-시작-전에-꼭--포트-노출-확인) 절차, 다른 컴퓨터에서의 접근 시험 |
| 앱이 실행 중일 때의 `monitor.sh health` 판정 | [STEP 2](peer-review-detail.md#step-2) 선택 정상 실행 실습 |
| 시나리오 경계(`MEMORY_LIMIT` 256–300, `CPU_MAX_OCCUPY` 30–80) | 별도 실험. 필수 요구사항은 아님 |

## 예상 질문과 답변 위치

공식 문항이 아니라 시연을 준비하며 정리한 질문입니다. [시연 안내서 질의응답](peer-review-detail.md#qna)과 아래 참고 질문을 함께 봅니다.

| 질문 | 답의 핵심 | 위치 |
| --- | --- | --- |
| 종료 코드 137이면 커널이 죽인 것 아닌가? | 앱이 스스로 SIGKILL을 보내도 137. 세 기록을 함께 본다 | [STEP 3](peer-review-detail.md#step-3) |
| 한도를 올리면 해결된 것 아닌가? | 128→256에서 생존 시간이 17.5→32.7초로 늘었지만 모두 종료됐다 | [STEP 3](peer-review-detail.md#step-3) |
| CPU가 안 올랐는데 왜 CPU 장애인가? | 앱 내부 지표로 종료된 사실만 확인했고, 그래서 PARTIAL이다 | [STEP 4](peer-review-detail.md#step-4) |
| CPU가 0이면 교착상태인가? | 쉬는 프로세스도 같다. 락 로그와 대기 지점까지 맞아야 한다 | [STEP 5](peer-review-detail.md#step-5) |
| 멀티스레드를 끄면 해결인가? | 회피다. 근본 해결은 락 순서 통일이다 | [STEP 5](peer-review-detail.md#step-5) |
| Linux가 Round-Robin을 쓴다는 뜻인가? | 아니다. 앱 안의 작업 순서를 추론한 것이다 | [STEP 7](peer-review-detail.md#step-7) |

## AI 사전평가 20개 항목

> **공식 미션 요구사항 9개와 다른 기준입니다.** 1차 **3/20 PASS**, 2차 **18/20 PASS**(#5·#15 미통과), 남은 재평가 기회 1회입니다. Owner가 전달한 결과입니다([1차 결과 기록](mission/ai-assessment-r1.md) · [2차 결과 기록](mission/ai-assessment-r2.md)). `보완 요구`는 공식 평가 문항의 원문이 아니라 Owner가 받은 AI 평가 결과를 정리한 것입니다. `보완 방법`은 **통과 판정이 아닙니다.**

| # | 1차 결과 | 2차 결과 | 보완 요구 | STEP | 보고서 | 근거 | 보완 방법 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 미통과 | PASS | OOM 증가 추세·전후 비교·생존 시간 | 3 | [2절](../MISSION_REPORT.md#2-bug-memory-leak--oom) | [oom-memoryguard L1–L88](evidence/m1.2-m1.4/oom-memoryguard.txt#L1-L88), [oom-memoryguard L89–L183](evidence/m1.2-m1.4/oom-memoryguard.txt#L89-L183), [oom-memoryguard L184–L291](evidence/m1.2-m1.4/oom-memoryguard.txt#L184-L291) | 기존 증적 재배치 |
| 2 | 미통과 | PASS | `MEMORY_LIMIT` 설정별 생존 시간 | 3 | [2절](../MISSION_REPORT.md#2-bug-memory-leak--oom) | [oom-memoryguard L1–L88](evidence/m1.2-m1.4/oom-memoryguard.txt#L1-L88), [oom-memoryguard L89–L183](evidence/m1.2-m1.4/oom-memoryguard.txt#L89-L183), [oom-memoryguard L184–L291](evidence/m1.2-m1.4/oom-memoryguard.txt#L184-L291) | 기존 증적 재배치 |
| 3 | 미통과 | PASS | CPU 임계 초과 시점 및 종료 원인 | 4 | [3절](../MISSION_REPORT.md#3-bug-cpu-latency--cpu-threshold) | [cpu-threshold L113–L207](evidence/m1.2-m1.4/cpu-threshold.txt#L113-L207), [래퍼·커널 확인](evidence/m1.2-m1.4/wrapper-and-kernel-checks.txt) | 기존 증적 재배치. **한계 유지:** OS CPU 급상승 미관측 |
| 4 | 미통과 | PASS | `CPU_MAX_OCCUPY`별 Before/After 및 생존 시간 | 4 | [3절](../MISSION_REPORT.md#3-bug-cpu-latency--cpu-threshold) | [cpu-threshold L1–L112](evidence/m1.2-m1.4/cpu-threshold.txt#L1-L112), [cpu-threshold L113–L207](evidence/m1.2-m1.4/cpu-threshold.txt#L113-L207), [cpu-threshold L208–L560](evidence/m1.2-m1.4/cpu-threshold.txt#L208-L560), [cpu-threshold L561–L930](evidence/m1.2-m1.4/cpu-threshold.txt#L561-L930) | 기존 증적 재배치 |
| 5 | 미통과 | 미통과 | Deadlock PID·로그 정지·자원 변화 묶음 | 5 | [4절](../MISSION_REPORT.md#4-bug-deadlock) | [deadlock L1–L170](evidence/m1.2-m1.4/deadlock.txt#L1-L170), [deadlock L171–L310](evidence/m1.2-m1.4/deadlock.txt#L171-L310) | 기존 증적 재배치 |
| 6 | 미통과 | PASS | `MULTI_THREAD_ENABLE` true/false 비교 | 5 | [4절](../MISSION_REPORT.md#4-bug-deadlock) | [deadlock L1–L170](evidence/m1.2-m1.4/deadlock.txt#L1-L170), [deadlock L171–L310](evidence/m1.2-m1.4/deadlock.txt#L171-L310), [cpu-threshold L208–L560](evidence/m1.2-m1.4/cpu-threshold.txt#L208-L560) | 기존 증적 재배치 |
| 7 | 미통과 | PASS | Issue 형식 장애 리포트 3건과 템플릿 | 6 | [2절](../MISSION_REPORT.md#2-bug-memory-leak--oom), [3절](../MISSION_REPORT.md#3-bug-cpu-latency--cpu-threshold), [4절](../MISSION_REPORT.md#4-bug-deadlock) | [OOM](reports/issue-1-oom-memoryguard.md), [CPU](reports/issue-2-cpu-threshold.md), [Deadlock](reports/issue-3-deadlock.md), [공통 리포트 양식(STEP 6)](peer-review-detail.md#step-6) | 기존 증적 재배치 |
| 8 | 미통과 | PASS | 사건별 PID·타임스탬프·핵심 로그 | 3–5 | [2절](../MISSION_REPORT.md#2-bug-memory-leak--oom), [3절](../MISSION_REPORT.md#3-bug-cpu-latency--cpu-threshold), [4절](../MISSION_REPORT.md#4-bug-deadlock) | [oom-memoryguard L184–L291](evidence/m1.2-m1.4/oom-memoryguard.txt#L184-L291), [cpu-threshold L113–L207](evidence/m1.2-m1.4/cpu-threshold.txt#L113-L207), [deadlock L1–L170](evidence/m1.2-m1.4/deadlock.txt#L1-L170) | 기존 증적 재배치 |
| 9 | PASS | PASS | 관제 데이터 추출·CSV 컬럼·샘플링 주기 | 2 | [5-2절](../MISSION_REPORT.md#5-2-csv-주요-열), [5-4절](../MISSION_REPORT.md#5-4-샘플링-주기) | [관제 설계 4절](monitoring.md#4-monitorsh-watch-기록-형식), [CSV 추출 명령(STEP 2)](peer-review-detail.md#step-2) | 기존 PASS 유지 |
| 10 | PASS | PASS | 도구 선택·옵션·CPU 계산식 | 2 | [5-3절](../MISSION_REPORT.md#5-3-cpu-계산-기준) | [관제 설계 5절](monitoring.md#5-cpu-사용률-기준--두-값을-섞지-않는다), [명령어 해설](peer-review-command-guide.md#step-2) | 기존 PASS 유지 |
| 11 | PASS | PASS | 무응답 프로세스의 진단 도구 및 사용 순서 | 5 | [4절](../MISSION_REPORT.md#4-bug-deadlock), [6-2절](../MISSION_REPORT.md#6-2-장애가-동시에-일어났을-때) | [deadlock.txt](evidence/m1.2-m1.4/deadlock.txt), [live-samples.txt](evidence/m1.2-m1.4/live-samples.txt) | PID·로그·자원·스레드·대기 지점·락 로그 순서, 기존 PASS 유지 |
| 12 | 미통과 | PASS | 메모리 경고 기준과 보호 정책·강제 종료 구분 | 2, 3 | [2절](../MISSION_REPORT.md#2-bug-memory-leak--oom), [5-1절](../MISSION_REPORT.md#5-1-무엇이-감시하고-무엇이-종료하나) | [oom-memoryguard L184–L291](evidence/m1.2-m1.4/oom-memoryguard.txt#L184-L291), [래퍼·커널 확인](evidence/m1.2-m1.4/wrapper-and-kernel-checks.txt) | 신규 설명 보강 |
| 13 | 미통과 | PASS | CPU 과점유 수치와 종료 판단의 연결 | 4 | [3절](../MISSION_REPORT.md#3-bug-cpu-latency--cpu-threshold), [5-1절](../MISSION_REPORT.md#5-1-무엇이-감시하고-무엇이-종료하나) | [cpu-threshold L113–L207](evidence/m1.2-m1.4/cpu-threshold.txt#L113-L207), [래퍼·커널 확인](evidence/m1.2-m1.4/wrapper-and-kernel-checks.txt) | 신규 설명 보강. **한계 유지:** OS CPU 급상승 미관측 |
| 14 | 미통과 | PASS | 교착상태 4대 조건의 정의와 사례 | 5 | [4절](../MISSION_REPORT.md#4-bug-deadlock) | [deadlock L1–L170](evidence/m1.2-m1.4/deadlock.txt#L1-L170) | 신규 설명 보강 |
| 15 | 미통과 | 미통과 | 순환 대기 타임라인 및 스택 추적 여부 | 5 | [4절](../MISSION_REPORT.md#4-bug-deadlock) | [deadlock L1–L170](evidence/m1.2-m1.4/deadlock.txt#L1-L170), [live-samples](evidence/m1.2-m1.4/live-samples.txt) | 신규 설명 보강. **한계 유지:** 스택 추적 미확보 |
| 16 | 미통과 | PASS | 탐지 개선·알림·샘플링 조정 제안 | 2 | [5-5절](../MISSION_REPORT.md#5-5-운영-환경-개선-제안-아직-구현하지-않음) | — (실측이 아닌 설명·제안) | 신규 설명 보강 |
| 17 | 미통과 | PASS | 장애별 치명도 판단 및 근본 예방 | 6 | 치명도: [6-1절](../MISSION_REPORT.md#6-1-세-장애의-영향-비교) · 예방: [6-3절](../MISSION_REPORT.md#6-3-예방) | — (실측이 아닌 설명·제안) | 사용자 영향·확산·데이터 손실 판단 / 락 순서·메모리 회수 등 근본 예방 구분 |
| 18 | 미통과 | PASS | 동시 장애 대응 우선순위 결정 절차 | 6 | [6-2절](../MISSION_REPORT.md#6-2-장애가-동시에-일어났을-때) | — (실측이 아닌 설명·제안) | 신규 설명 보강 |
| 19 | 미통과 | PASS | 코드 수준의 개선 대상과 기대 효과 | 3–5 | [7절](../MISSION_REPORT.md#7-코드-수준의-개선-제안) | — (실측이 아닌 설명·제안) | 신규 설명 보강 |
| 20 | 미통과 | PASS | 회고·문서화·자동화 계획 | 6 | [8절](../MISSION_REPORT.md#8-회고-및-자동화-계획) | [수행 기록](mission/RESUME.md) | 신규 설명 보강 |

- #11은 [1차 결과 기록](mission/ai-assessment-r1.md)에 당시 전달받은 표현(`supervise.py` 흐름)이 남아 있으며 Owner 지시로 문항 대응을 무응답 프로세스 진단 순서로 정리했습니다. 1차·2차 결과는 그대로입니다.
- **기존 증적 재배치:** 이미 있던 측정값을 [통합 보고서](../MISSION_REPORT.md) 본문에 모았습니다. 새 실험은 하지 않았습니다.
- **#3·#13의 한계:** 임계 초과 시각과 종료 기록은 있지만, OS CPU 급상승과 `Watchdog` 명칭은 기록에 없습니다. 종료 판단은 앱 내부의 `Current Load`와 연결되며 OS CPU 수치와는 연결되지 않습니다. 이와 별개로 공식 요구사항 4는 PARTIAL입니다.
- **#5·#15의 미통과 사유:** 스택 추적이 없어 순환 대기의 실행 경로를 확인하기에 불충분하다는 평가를 받았습니다(2026-12-20 22:52:17). 순환 대기는 락 로그의 시간 순서와 스레드 상태로 추론했습니다. 실제 스택 추적은 확보하지 않았습니다.

### #5·#15 — 교착상태 식별과 순환 대기 추론

2차 미통과 상태를 유지합니다. 스택 추적이 없어 코드의 실제 호출 경로 확인이 불충분했습니다. [STEP 5](peer-review-detail.md#step-5)의 아래 증거를 연결해 설명합니다.

| 관측 (기존 실측) | 이것이 말해 주는 것 | 아직 모르는 것 |
| --- | --- | --- |
| PID 48536이 90,026ms 제한까지 생존, CPU 0.00%, RSS 18,560→18,528 KiB, 마지막 로그 뒤 80.8초 정지 | 프로세스 종료와 작업 정지는 다름. 작업이 멈췄을 가능성 | 단순 대기와 교착을 이 증거만으로 구별할 수 없음 |
| TID 48601·48602의 futex_wait 각 81표본, do_select 각 2표본 | 작업 스레드가 실제로 기다리는 중 | 어떤 락·코드 줄에서 기다리는지는 wchan만으로 알 수 없음. 주 스레드는 정상에도 futex_wait |
| 12:16:43.865 T1 A 획득 → 43.866 T2 B 획득 → 45.876 T1 B 대기 → 45.877 T2 A 대기 | T1→B→T2→A→T1 순환 대기를 추론 | 스택 추적 미확보, 내부 실행 경로 미확인 |

[deadlock.txt](evidence/m1.2-m1.4/deadlock.txt#L1-L170) · [live-samples.txt](evidence/m1.2-m1.4/live-samples.txt) · [통합 보고서 4절](../MISSION_REPORT.md#4-bug-deadlock).

<a id="reference-questions"></a>
## 참고 질문 21개와 핵심 답변

참고 자료 "미션 오디세이 B4-2 평가 해설"은 **교육생이 작성한 자료이며 공식 평가 문항이 아닙니다. 질문 원문은 이 저장소에서 확인하지 못해 옮기지 않았고, 주제는 AI 사전평가 보완 요구와 Owner의 대응표로 적었습니다. 구분 안의 번호를 순서대로 1:1로 이은 것은 원문으로 확인하지 않은 대응입니다.** 아래는 기존 실측 또는 이를 근거로 한 추론·개선 제안입니다.

### 실험 결과 및 증거 (1-1~1-8 ↔ AI #1~8)

| 참고 번호 | AI # | 주제 | 핵심 답변 | 증거 | 시연 STEP | 스토리 |
| --- | --- | --- | --- | --- | --- | --- |
| 1-1 | 1 | OOM 증가 추세·종료 | 256 실행에서 RSS 18,424→274,464 KiB, MemoryGuard 로그 후 종료했습니다. oom_kill은 0→0이므로 앱 보호 종료로 추론합니다. | [메모리 실측](evidence/m1.2-m1.4/oom-memoryguard.txt#L184-L291), [커널 기록](evidence/m1.2-m1.4/wrapper-and-kernel-checks.txt) | [3](peer-review-detail.md#step-3) | [5][s5]·[6][s6] |
| 1-2 | 2 | MEMORY_LIMIT 비교 | 128·200·256의 생존 시간은 17,467·23,480·32,709ms였습니다. 한도를 높여 종료 시점이 늦어졌지만 모두 종료했습니다. | [메모리 실측](evidence/m1.2-m1.4/oom-memoryguard.txt) | [3](peer-review-detail.md#step-3) | [5][s5]·[6][s6] |
| 1-3 | 3 | CPU 임계와 종료 | Load 50.61% 위반 직후 TERM, wrapper_sent=none으로 자체 종료를 추론합니다. OS CPU 최대 4.01%, 실제 급상승 미관측입니다. | [CPU 실측](evidence/m1.2-m1.4/cpu-threshold.txt#L113-L207) | [4](peer-review-detail.md#step-4) | [7][s7]·[8][s8] |
| 1-4 | 4 | CPU 전후 비교 | 100은 24.0초에 종료, 30은 150초 제한까지 동작했습니다. 실제 CPU 감소나 150초 이후의 동작은 확인 못했습니다. | [CPU 실측](evidence/m1.2-m1.4/cpu-threshold.txt) | [4](peer-review-detail.md#step-4) | [7][s7]·[8][s8] |
| 1-5 | 5 | 교착 증거 묶음 | PID 48536 생존, CPU 0.00%, 로그 80.8초 정지와 두 작업 TID futex_wait가 함께 관측됐습니다. 스택 추적은 미확보로 2차 미통과입니다. | [교착 실측](evidence/m1.2-m1.4/deadlock.txt#L1-L170), [표본](evidence/m1.2-m1.4/live-samples.txt) | [5](peer-review-detail.md#step-5) | [9][s9]·[10][s10]·[11][s11] |
| 1-6 | 6 | true/false 비교 | true는 90초 제한까지 15줄에 정지, false는 150초 제한까지 138줄로 계속 진행했습니다. false는 임시 회피입니다. | [교착 실측](evidence/m1.2-m1.4/deadlock.txt), [정상 기록](evidence/m1.2-m1.4/cpu-threshold.txt#L208-L560) | [5](peer-review-detail.md#step-5) | [12][s12] |
| 1-7 | 7 | 기술 보고서 | 장애별 3건에 4개 필수 절을 작성했습니다. 검토 대기이며 GitHub Issue 미등록입니다. | [OOM](reports/issue-1-oom-memoryguard.md)·[CPU](reports/issue-2-cpu-threshold.md)·[Deadlock](reports/issue-3-deadlock.md) | [6](peer-review-detail.md#step-6) | [13][s13] |
| 1-8 | 8 | PID·시각의 근거 | 기존 256 실행 부모 42483·worker 42496, 12:06:21.718에 MemoryGuard 종료 로그가 남았습니다. PID·시각으로 관제와 종료 기록을 연결합니다. | [메모리 실측](evidence/m1.2-m1.4/oom-memoryguard.txt#L184-L291) | [3](peer-review-detail.md#step-3) | [4][s4]·[6][s6] |

### 기술 활용 (2-1~2-3 ↔ AI #9~11)

| 참고 번호 | AI # | 주제 | 핵심 답변 | 증거 | 시연 STEP | 스토리 |
| --- | --- | --- | --- | --- | --- | --- |
| 2-1 | 9 | 관제 CSV·표본 | Watch가 1초마다 시각·PID·CPU·RSS·스레드 수를 기록합니다. 256 마지막 표본 RSS는 274464 KiB입니다. | [보고서 5-2·5-4절](../MISSION_REPORT.md#5-2-csv-주요-열) | [2](peer-review-detail.md#step-2) | [2][s2]·[4][s4] |
| 2-2 | 10 | 도구 선택·CPU 계산 | top은 반복 표본, ps는 순간 상태와 평균 CPU를 봅니다. proc_cpu_pct는 코어 하나를 100, sys_cpu_pct는 전체를 100으로 계산합니다. 합성 부하 최대 100.61을 측정했습니다. | [보고서 3절](../MISSION_REPORT.md#3-bug-cpu-latency--cpu-threshold), [5-3절](../MISSION_REPORT.md#5-3-cpu-계산-기준) | [2](peer-review-detail.md#step-2)·[4](peer-review-detail.md#step-4) | [4][s4]·[7][s7] |
| 2-3 | 11 | 무응답 프로세스의 진단 도구 및 사용 순서 | PID 48536 생존 확인 → 로그 진행 → CPU/RSS → ps -L/top -H → wchan → 락 로그 순으로 확인합니다. 80.8초 로그 정지와 두 작업 TID 대기를 함께 해석합니다. | [교착 실측](evidence/m1.2-m1.4/deadlock.txt), [표본](evidence/m1.2-m1.4/live-samples.txt), [보고서 6-2절](../MISSION_REPORT.md#6-2-장애가-동시에-일어났을-때) | [5](peer-review-detail.md#step-5) | [9][s9]·[11][s11] |

### 원리 이해 (3-1~3-4 ↔ AI #12~15)

| 참고 번호 | AI # | 주제 | 핵심 답변 | 증거 | 시연 STEP | 스토리 |
| --- | --- | --- | --- | --- | --- | --- |
| 3-1 | 12 | 메모리 보호와 강제 종료 | `health`의 MEM 10% 경고는 알리기만 하고, MemoryGuard는 `MEMORY_LIMIT`에서 앱을 스스로 끝내며, 커널 OOM Killer는 서버 메모리가 부족할 때 동작합니다. 256 실행은 275MB ≥ 256MB 로그, oom_kill 0→0, wrapper_sent=none이므로 MemoryGuard로 추론합니다. | [메모리 실측](evidence/m1.2-m1.4/oom-memoryguard.txt#L184-L291), [커널 기록](evidence/m1.2-m1.4/wrapper-and-kernel-checks.txt) | [3](peer-review-detail.md#step-3) | [5][s5]·[6][s6] |
| 3-2 | 13 | CPU 과점유 수치와 종료 판단 | 100 설정도 내부 Load 50.61%에서 위반했으므로 설정값과 보호 기준이 따로 있는 것으로 보입니다. Watchdog 명칭 및 OS 급상승은 미확인입니다. | [CPU 실측](evidence/m1.2-m1.4/cpu-threshold.txt#L113-L207) | [4](peer-review-detail.md#step-4) | [7][s7]·[8][s8] |
| 3-3 | 14 | 교착상태 4대 조건 | 43.865 T1의 A 획득, 43.866 T2의 B 획득 뒤 상대 자원 대기는 상호 배제·점유 대기·순환 대기와 맞습니다. 비선점은 간접 근거에 의한 추론입니다. | [교착 실측](evidence/m1.2-m1.4/deadlock.txt#L1-L170), [보고서 4절](../MISSION_REPORT.md#4-bug-deadlock) | [5](peer-review-detail.md#step-5) | [9][s9]·[10][s10] |
| 3-4 | 15 | 순환 대기와 스택 추적 | 12:16:45.876 T1이 B 대기, 45.877 T2가 A 대기하여 T1→B→T2→A→T1을 추론합니다. 스택 추적 미확보, 2차 미통과입니다. | [교착 실측](evidence/m1.2-m1.4/deadlock.txt#L1-L170), [표본](evidence/m1.2-m1.4/live-samples.txt) | [5](peer-review-detail.md#step-5) | [10][s10]·[11][s11] |

### 관제 개선 · 치명도와 예방 · 대응 우선순위 · 코드 개선 · 회고 (4-1~4-6 ↔ AI #16~20)

4-2(치명도 판단)와 4-3(근본 예방)은 AI #17 하나를 나눈 것입니다. 이 구분의 답은 실측이 아니라 기존 기록에 근거한 판단과 **개선 제안**입니다. 제공 앱에서 시험하지 않았습니다.

| 참고 번호 | AI # | 주제 | 핵심 답변 | 증거 | 시연 STEP | 스토리 |
| --- | --- | --- | --- | --- | --- | --- |
| 4-1 | 16 | 탐지·알림·샘플링 개선 | 지금 관제는 멈춘 프로그램을 놓칩니다. RSS 증가율, 로그 정체(교착 실행에서 80.8초), 연속 초과를 감지해 알리고 이상할 때만 샘플링 간격을 줄이는 것을 제안합니다. | [5-5절](../MISSION_REPORT.md#5-5-운영-환경-개선-제안-아직-구현하지-않음) | [2](peer-review-detail.md#step-2)·[질의응답](peer-review-detail.md#qna) | [5][s5]·[11][s11] |
| 4-2 | 17 | 장애별 치명도 판단 | 장애 종류만으로 정하지 않고 사용자가 지금 쓸 수 있는지, 다른 서비스로 번지는지, 데이터를 잃는지로 판단합니다. 메모리는 확산 위험이 크고, 교착상태는 PID가 살아 있어 가장 늦게 발견되기 쉽습니다. | [6-1절](../MISSION_REPORT.md#6-1-세-장애의-영향-비교) | [6](peer-review-detail.md#step-6) | [13][s13] |
| 4-3 | 17 | 근본 예방 | 한도 조정이나 false 설정은 임시 조치입니다. 근본 예방은 쓴 메모리를 돌려주고, 한 번에 하는 일을 제한하고, 모든 스레드가 같은 순서로 락을 잡게 하는 것입니다. | [6-3절](../MISSION_REPORT.md#6-3-예방)·[7절](../MISSION_REPORT.md#7-코드-수준의-개선-제안) | [6](peer-review-detail.md#step-6) | [12][s12]·[13][s13] |
| 4-4 | 18 | 동시 장애 대응 우선순위 | 서비스 응답과 서버 자원 확인 → 확산 방지 → **재시작 전에** 증거 저장 → 위험이 큰 쪽부터 임시 조치 → 작업이 진행되는지 확인 → 원인 수정 순서입니다. | [6-2절](../MISSION_REPORT.md#6-2-장애가-동시에-일어났을-때) | [6](peer-review-detail.md#step-6) | [13][s13] |
| 4-5 | 19 | 코드 수준 개선 대상 | 메모리는 불필요한 참조 제거와 캐시 크기 제한, CPU는 작업 분할, 교착상태는 A→B 한 가지 순서로 락 획득과 시간 제한입니다. 한도를 올리거나 false로 바꾸지 않고도 끝까지 동작하는지로 효과를 확인합니다. | [7절](../MISSION_REPORT.md#7-코드-수준의-개선-제안) | [3](peer-review-detail.md#step-3)·[4](peer-review-detail.md#step-4)·[5](peer-review-detail.md#step-5) | [6][s6]·[8][s8]·[12][s12] |
| 4-6 | 20 | 회고·문서화·자동화 | 처음에는 부모 PID만 재서 누수가 보이지 않았고, Worker를 따로 기록하도록 고쳤습니다. 다음 자동화는 `run.txt`로 비교표 만들기, 그다음은 로그 정체 감지입니다. 개인 소감은 발표자가 덧붙입니다. | [8절](../MISSION_REPORT.md#8-회고-및-자동화-계획) | [2](peer-review-detail.md#step-2)·[6](peer-review-detail.md#step-6) | [4][s4]·[13][s13] |

## 공식 동료평가 문항 — 미확보

| 문항 번호 | 문항 원문 | 시연 STEP | 답변 | 증적 |
| --- | --- | --- | --- | --- |
| (문항 확보 후 기록) | | | | |

[s1]: https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=1
[s2]: https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=2
[s3]: https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=3
[s4]: https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=4
[s5]: https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=5
[s6]: https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=6
[s7]: https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=7
[s8]: https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=8
[s9]: https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=9
[s10]: https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=10
[s11]: https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=11
[s12]: https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=12&v=2
[s13]: https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=13
[sq-1]: https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=SQ-1
[sq-2]: https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=SQ-2
[sq-3]: https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=SQ-3
