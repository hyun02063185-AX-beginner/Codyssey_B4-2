# B4-2 평가 체크리스트

공식 미션 요구사항이 **어느 시연 단계에서, 어떤 증거로 확인되는지** 찾는 색인입니다.

- 요구사항은 [증빙 색인](mission/evidence.md)에 옮겨 둔 Mission Core 9항목과 보너스 1항목입니다. **공식 동료평가 문항은 아직 확보하지 못했습니다.** 이 문서의 항목은 평가 문항이 아닙니다.
- 상태의 정본은 증빙 색인입니다. 이 문서는 그 상태를 옮겨 적었으며, 시연 문서를 정비한 것만으로 상태를 바꾸지 않았습니다.
- AI 사전평가 20개 항목은 별개의 기준이라 [아래 별도 표](#ai-사전평가-20개-항목)에서 관리합니다.
- 세 장애의 측정값과 비교표는 [통합 보고서](../MISSION_REPORT.md)에 있습니다.
- 시연 순서는 [시연 안내서](peer-review.md), 명령의 뜻은 [명령어 학습 안내서](peer-review-command-guide.md)에 있습니다.

## 한눈에 보기

| # | 요구사항 (요약) | STEP | 상태 |
| --- | --- | --- | --- |
| [1](#mc1) | 일반 사용자·환경변수·키·포트·로그 실행 조건 | 0, 1 | PASS |
| [2](#mc2) | 메모리 상승 관찰, MemoryGuard 종료 로그 | 3 | PASS |
| [3](#mc3) | `MEMORY_LIMIT` 변경 전후 생존 시간 | 3 | PASS |
| [4](#mc4) | CPU 급상승 관측, Watchdog 종료 로그 | 4 | **PARTIAL** |
| [5](#mc5) | `CPU_MAX_OCCUPY` 변경 전후 비교 | 4 | PASS |
| [6](#mc6) | Deadlock 증명과 스레드·락 대기 추론 | 5 | PASS |
| [7](#mc7) | `MULTI_THREAD_ENABLE` 재현·회피 비교 | 5 | PASS |
| [8](#mc8) | 리포트의 필수 4개 절 | 6 | 작성(검토 대기) |
| [9](#mc9) | 장애별 필수 증거 첨부 | 3–6 | 작성(검토 대기) |
| [보너스](#bonus) | 스케줄링 알고리즘 추론 | 7 | 작성 |

PASS 6, PARTIAL 1, 작성(검토 대기) 2, 보너스 작성 1. 모두 2026-12-04 실측에 근거합니다.

## Mission Core

<a id="mc1"></a>

### 1. 실행 조건

> 제공 `agent-leak-app` 실행에 필요한 일반 사용자·환경변수·키·포트·로그 조건을 충족한다.

| 구분 | 내용 |
| --- | --- |
| 시연 | [STEP 0](peer-review.md#step-0-linux-실습-환경-준비-1분) · [STEP 1](peer-review.md#step-1-애플리케이션과-프로세스-구조-1분) |
| 확인할 명령·출력 | `check-env.sh` → `[RESULT] OK errors=0`, 앱 부팅 점검 `[1/6]`–`[6/6]` `[OK]` |
| 증적 | [first-run.txt](evidence/m1.2-m1.4/first-run.txt) · [port-exposure.txt](evidence/m1.2-m1.4/port-exposure.txt) |
| 리포트 | 해당 없음 ([README 실행 조건](../README.md#실행-조건)) |
| 미션 스토리 | [3-1][s3-1] · [3-2][s3-2] |
| 상태 | **PASS** — 기록이 남은 14회 모두 부팅 점검 통과 |

<a id="mc2"></a>

### 2. 메모리 상승과 MemoryGuard

> OOM 케이스에서 `monitor.sh`로 메모리 상승을 관찰하고 MemoryGuard 강제 종료 로그를 식별한다.

| 구분 | 내용 |
| --- | --- |
| 시연 | [STEP 3](peer-review.md#step-3-memory-leak-및-oom-분석-3분) |
| 확인할 명령·출력 | `worker/proc.csv`의 `rss_kib` 증가, `[MemoryGuard] Self-terminating process <worker PID>`, `oom_kill` 변화 없음 |
| 증적 | [oom-memoryguard.txt](evidence/m1.2-m1.4/oom-memoryguard.txt) · [wrapper-and-kernel-checks.txt](evidence/m1.2-m1.4/wrapper-and-kernel-checks.txt) |
| 리포트 | [OOM 리포트](reports/issue-1-oom-memoryguard.md) |
| 미션 스토리 | [4-1][s4-1] · [4-2][s4-2] · [4-3][s4-3] |
| 상태 | **PASS** — 커널 OOM Killer가 아닌 앱의 자체 종료로 판별 |

<a id="mc3"></a>

### 3. `MEMORY_LIMIT` 비교

> `MEMORY_LIMIT` 변경 전후를 최소 2회 실행해 생존 시간 차이를 기록한다.

| 구분 | 내용 |
| --- | --- |
| 시연 | [STEP 3](peer-review.md#step-3-memory-leak-및-oom-분석-3분) |
| 확인할 명령·출력 | `run.txt`의 `duration_ms`: 128 → 17,467 / 200 → 23,480 / 256 → 32,709 |
| 증적 | [oom-memoryguard.txt](evidence/m1.2-m1.4/oom-memoryguard.txt) |
| 리포트 | [OOM 리포트 — Workaround & Verification](reports/issue-1-oom-memoryguard.md#workaround--verification) |
| 미션 스토리 | [4-4][s4-4] |
| 상태 | **PASS** — 한도별 1회씩 3회 실행. 한도 변경은 임시 조치이며 누수 해결이 아님 |

<a id="mc4"></a>

### 4. CPU 급상승과 Watchdog

> CPU 케이스에서 특정 프로세스 CPU 급상승을 관제 도구로 확인하고 Watchdog 종료 로그를 식별한다.

| 구분 | 내용 |
| --- | --- |
| 시연 | [STEP 4](peer-review.md#step-4-cpu-장애-분석-3분) |
| 확인할 명령·출력 | `CPU Threshold Violated!`, `signal=TERM`, `wrapper_sent=none`, 그리고 **오르지 않은** `proc_cpu_pct` |
| 증적 | [cpu-threshold.txt](evidence/m1.2-m1.4/cpu-threshold.txt) · [live-samples.txt](evidence/m1.2-m1.4/live-samples.txt) |
| 리포트 | [CPU 리포트](reports/issue-2-cpu-threshold.md) |
| 미션 스토리 | [5-1][s5-1] · [5-2][s5-2] |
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
| 시연 | [STEP 4](peer-review.md#step-4-cpu-장애-분석-3분) |
| 확인할 명령·출력 | 80·100: `Threshold Violated` 후 종료 / 30·10: `Peak reached` ↔ `Cooldown complete` 반복 |
| 증적 | [cpu-threshold.txt](evidence/m1.2-m1.4/cpu-threshold.txt) · [other-runs.txt](evidence/m1.2-m1.4/other-runs.txt) |
| 리포트 | [CPU 리포트 — Workaround & Verification](reports/issue-2-cpu-threshold.md#workaround--verification) |
| 미션 스토리 | [5-3][s5-3] |
| 상태 | **PASS** — 30·10은 150초 제한까지만 확인. OS CPU가 내려갔다는 비교는 아님 |

<a id="mc6"></a>

### 6. Deadlock 증명과 추론

> Deadlock 케이스에서 PID 존재, CPU/MEM 정체, 로그 멈춤을 증명하고 스레드/락 대기를 논리적으로 추론한다.

| 구분 | 내용 |
| --- | --- |
| 시연 | [STEP 5](peer-review.md#step-5-deadlock-분석-3분) |
| 확인할 명령·출력 | `ps`의 PID·`etimes`, 로그 줄 수 고정, `ps -L`·`top -H`, `wchan=futex_wait`, `WAITING … BLOCKED` |
| 증적 | [deadlock.txt](evidence/m1.2-m1.4/deadlock.txt) · [live-samples.txt](evidence/m1.2-m1.4/live-samples.txt) |
| 리포트 | [Deadlock 리포트](reports/issue-3-deadlock.md) |
| 미션 스토리 | [6-1][s6-1] · [6-2][s6-2] · [6-3][s6-3] |
| 상태 | **PASS** — 순환 대기는 로그와 커널 대기 지점에 근거한 추론 |

<a id="mc7"></a>

### 7. `MULTI_THREAD_ENABLE` 비교

> `MULTI_THREAD_ENABLE` 변경으로 deadlock 재현/회피 결과를 비교한다.

| 구분 | 내용 |
| --- | --- |
| 시연 | [STEP 5](peer-review.md#step-5-deadlock-분석-3분) |
| 확인할 명령·출력 | `true`: 로그 정지(2/2) / `false`: 작업 완료 후 계속 진행 |
| 증적 | [deadlock.txt](evidence/m1.2-m1.4/deadlock.txt) · [cpu-threshold.txt](evidence/m1.2-m1.4/cpu-threshold.txt)의 `m13-cpu-occ30` |
| 리포트 | [Deadlock 리포트 — Workaround & Verification](reports/issue-3-deadlock.md#workaround--verification) |
| 미션 스토리 | [6-4][s6-4] |
| 상태 | **PASS** — `false`는 회피 방법이며 근본 해결이 아님 |

<a id="mc8"></a>

### 8. 리포트 구성

> 각 케이스 리포트에 Description, Evidence & Logs, Root Cause Analysis, Workaround & Verification을 포함한다.

| 구분 | 내용 |
| --- | --- |
| 시연 | [STEP 6](peer-review.md#step-6-장애-분석-리포트와-종합-비교-2분) |
| 확인할 명령·출력 | `grep -n '^## ' docs/reports/issue-*.md` → 3건 모두 네 절 존재 |
| 증적 | 리포트 자체 |
| 리포트 | [OOM](reports/issue-1-oom-memoryguard.md) · [CPU](reports/issue-2-cpu-threshold.md) · [Deadlock](reports/issue-3-deadlock.md) |
| 미션 스토리 | [7-1][s7-1] · [7-2][s7-2] |
| 상태 | **작성(검토 대기)** — GitHub Issue 미등록 |

<a id="mc9"></a>

### 9. 필수 증거 첨부

> OOM/CPU/Deadlock 각각의 필수 증거 자료를 첨부한다.

| 구분 | 내용 |
| --- | --- |
| 시연 | STEP [3](peer-review.md#step-3-memory-leak-및-oom-분석-3분) · [4](peer-review.md#step-4-cpu-장애-분석-3분) · [5](peer-review.md#step-5-deadlock-분석-3분) · [6](peer-review.md#step-6-장애-분석-리포트와-종합-비교-2분) |
| 확인할 명령·출력 | 각 STEP의 `기록 경로` 명령 |
| 증적 | [docs/evidence/m1.2-m1.4/](evidence/m1.2-m1.4/) — 원본에서 검토·정제한 발췌 9개 파일 |
| 리포트 | 리포트 3건의 Evidence & Logs 절 |
| 미션 스토리 | [7-2][s7-2] |
| 상태 | **작성(검토 대기)** — CPU는 급상승 증거가 아니라 급상승을 관측하지 못한 기록 |

<a id="bonus"></a>

## 보너스 — 스케줄링 추론

> 로그 타임스탬프와 실행 순서를 분석해 Round-Robin/FCFS/Priority 중 스케줄링 알고리즘을 추론하고 장단점 및 적합 서비스 유형을 정리한다.

| 구분 | 내용 |
| --- | --- |
| 시연 | [STEP 7](peer-review.md#step-7-스케줄링-알고리즘-추론-1분) |
| 확인할 명령·출력 | A→B→C가 약 100 ms씩 번갈아 실행, `Preempted` → `Resumed` |
| 증적 | [scheduler-bonus.txt](evidence/m1.2-m1.4/scheduler-bonus.txt) |
| 리포트 | [bonus-scheduling.md](reports/bonus-scheduling.md) |
| 미션 스토리 | [SQ-1][sq-1] · [SQ-2][sq-2] · [SQ-3][sq-3] |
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
| 앱이 실행 중일 때의 `monitor.sh health` 판정 | [STEP 2](peer-review.md#step-2-시스템-관제-1분) 실시간 시연 |
| 시나리오 경계(`MEMORY_LIMIT` 256–300, `CPU_MAX_OCCUPY` 30–80) | 별도 실험. 필수 요구사항은 아님 |

## 예상 질문과 답변 위치

공식 문항이 아니라 시연을 준비하며 정리한 질문입니다.

| 질문 | 답의 핵심 | 위치 |
| --- | --- | --- |
| 종료 코드 137이면 커널이 죽인 것 아닌가? | 앱이 스스로 SIGKILL을 보내도 137. 세 기록을 함께 본다 | [STEP 3](peer-review.md#step-3-memory-leak-및-oom-분석-3분) |
| 한도를 올리면 해결된 것 아닌가? | 죽는 시점만 늦어진다. 증가 속도는 그대로다 | [STEP 3](peer-review.md#step-3-memory-leak-및-oom-분석-3분) |
| CPU가 안 올랐는데 왜 CPU 장애인가? | 앱 내부 지표로 종료된 사실만 확인했고, 그래서 PARTIAL이다 | [STEP 4](peer-review.md#step-4-cpu-장애-분석-3분) |
| CPU가 0이면 교착상태인가? | 쉬는 프로세스도 같다. 락 로그와 대기 지점까지 맞아야 한다 | [STEP 5](peer-review.md#step-5-deadlock-분석-3분) |
| 멀티스레드를 끄면 해결인가? | 회피다. 근본 해결은 락 순서 통일이다 | [STEP 5](peer-review.md#step-5-deadlock-분석-3분) |
| Linux가 Round-Robin을 쓴다는 뜻인가? | 아니다. 앱 안의 작업 순서를 추론한 것이다 | [STEP 7](peer-review.md#step-7-스케줄링-알고리즘-추론-1분) |

## 추가 기록란

AI 사전평가 결과는 아래에 기록했습니다. 공식 동료평가 문항은 확보한 뒤 채웁니다.

### AI 사전평가 20개 항목

> **공식 미션 요구사항 9개와 다른 기준입니다.** 1차 결과는 3/20 PASS이고 2차 평가는 아직 하지 않았습니다([1차 결과 기록](mission/ai-assessment-r1.md)). `보완 요구`는 공식 평가 문항의 원문이 아니라 Owner가 받은 AI 평가 결과를 정리한 것입니다. `보완 방법`은 **통과 판정이 아닙니다.**

| # | 1차 결과 | 보완 요구 | STEP | 보고서 | 근거 | 보완 방법 |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | 미통과 | OOM 증가 추세·전후 비교·생존 시간 | 3 | [2절](../MISSION_REPORT.md#2-bug-memory-leak--oom) | [oom-memoryguard L1–L88](evidence/m1.2-m1.4/oom-memoryguard.txt#L1-L88), [oom-memoryguard L89–L183](evidence/m1.2-m1.4/oom-memoryguard.txt#L89-L183), [oom-memoryguard L184–L291](evidence/m1.2-m1.4/oom-memoryguard.txt#L184-L291) | 기존 증적 재배치 |
| 2 | 미통과 | `MEMORY_LIMIT` 설정별 생존 시간 | 3 | [2절](../MISSION_REPORT.md#2-bug-memory-leak--oom) | [oom-memoryguard L1–L88](evidence/m1.2-m1.4/oom-memoryguard.txt#L1-L88), [oom-memoryguard L89–L183](evidence/m1.2-m1.4/oom-memoryguard.txt#L89-L183), [oom-memoryguard L184–L291](evidence/m1.2-m1.4/oom-memoryguard.txt#L184-L291) | 기존 증적 재배치 |
| 3 | 미통과 | CPU 임계 초과 시점 및 종료 원인 | 4 | [3절](../MISSION_REPORT.md#3-bug-cpu-latency--cpu-threshold) | [cpu-threshold L113–L207](evidence/m1.2-m1.4/cpu-threshold.txt#L113-L207), [래퍼·커널 확인](evidence/m1.2-m1.4/wrapper-and-kernel-checks.txt) | 기존 증적 재배치. **한계 유지:** OS CPU 급상승 미관측 |
| 4 | 미통과 | `CPU_MAX_OCCUPY`별 Before/After 및 생존 시간 | 4 | [3절](../MISSION_REPORT.md#3-bug-cpu-latency--cpu-threshold) | [cpu-threshold L1–L112](evidence/m1.2-m1.4/cpu-threshold.txt#L1-L112), [cpu-threshold L113–L207](evidence/m1.2-m1.4/cpu-threshold.txt#L113-L207), [cpu-threshold L208–L560](evidence/m1.2-m1.4/cpu-threshold.txt#L208-L560), [cpu-threshold L561–L930](evidence/m1.2-m1.4/cpu-threshold.txt#L561-L930) | 기존 증적 재배치 |
| 5 | 미통과 | Deadlock PID·로그 정지·자원 변화 묶음 | 5 | [4절](../MISSION_REPORT.md#4-bug-deadlock) | [deadlock L1–L170](evidence/m1.2-m1.4/deadlock.txt#L1-L170), [deadlock L171–L310](evidence/m1.2-m1.4/deadlock.txt#L171-L310) | 기존 증적 재배치 |
| 6 | 미통과 | `MULTI_THREAD_ENABLE` true/false 비교 | 5 | [4절](../MISSION_REPORT.md#4-bug-deadlock) | [deadlock L1–L170](evidence/m1.2-m1.4/deadlock.txt#L1-L170), [deadlock L171–L310](evidence/m1.2-m1.4/deadlock.txt#L171-L310), [cpu-threshold L208–L560](evidence/m1.2-m1.4/cpu-threshold.txt#L208-L560) | 기존 증적 재배치 |
| 7 | 미통과 | Issue 형식 장애 리포트 3건과 템플릿 | 6 | [2절](../MISSION_REPORT.md#2-bug-memory-leak--oom), [3절](../MISSION_REPORT.md#3-bug-cpu-latency--cpu-threshold), [4절](../MISSION_REPORT.md#4-bug-deadlock) | [OOM](reports/issue-1-oom-memoryguard.md), [CPU](reports/issue-2-cpu-threshold.md), [Deadlock](reports/issue-3-deadlock.md), [공통 리포트 양식(STEP 6)](peer-review.md#step-6-장애-분석-리포트와-종합-비교-2분) | 기존 증적 재배치 |
| 8 | 미통과 | 사건별 PID·타임스탬프·핵심 로그 | 3–5 | [2절](../MISSION_REPORT.md#2-bug-memory-leak--oom), [3절](../MISSION_REPORT.md#3-bug-cpu-latency--cpu-threshold), [4절](../MISSION_REPORT.md#4-bug-deadlock) | [oom-memoryguard L184–L291](evidence/m1.2-m1.4/oom-memoryguard.txt#L184-L291), [cpu-threshold L113–L207](evidence/m1.2-m1.4/cpu-threshold.txt#L113-L207), [deadlock L1–L170](evidence/m1.2-m1.4/deadlock.txt#L1-L170) | 기존 증적 재배치 |
| 9 | PASS | 관제 데이터 추출·CSV 컬럼·샘플링 주기 | 2 | [5-2절](../MISSION_REPORT.md#5-2-csv-주요-열), [5-4절](../MISSION_REPORT.md#5-4-샘플링-주기) | [관제 설계 4절](monitoring.md#4-monitorsh-watch-기록-형식), [CSV 추출 명령(STEP 2)](peer-review.md#step-2-시스템-관제-1분) | 기존 PASS 유지 |
| 10 | PASS | 도구 선택·옵션·CPU 계산식 | 2 | [5-3절](../MISSION_REPORT.md#5-3-cpu-계산-기준) | [관제 설계 5절](monitoring.md#5-cpu-사용률-기준--두-값을-섞지-않는다), [명령어 해설](peer-review-command-guide.md#step-2-시스템-관제) | 기존 PASS 유지 |
| 11 | PASS | `supervise.py` 신호 처리·대기·종료 기록 흐름 | 2 | [5-1절](../MISSION_REPORT.md#5-1-무엇이-감시하고-무엇이-종료하나) | [관제 설계 8절](monitoring.md#8-실행-래퍼-run-agentsh--supervisepy)(신호 처리·중지·`wait4` 종료 기록), [7절](monitoring.md#7-대상-식별pid-재사용-방지종료-감지)(종료 감지) | 기존 PASS 유지 |
| 12 | 미통과 | 메모리 경고 기준과 보호 정책·강제 종료 구분 | 2, 3 | [2절](../MISSION_REPORT.md#2-bug-memory-leak--oom), [5-1절](../MISSION_REPORT.md#5-1-무엇이-감시하고-무엇이-종료하나) | [oom-memoryguard L184–L291](evidence/m1.2-m1.4/oom-memoryguard.txt#L184-L291), [래퍼·커널 확인](evidence/m1.2-m1.4/wrapper-and-kernel-checks.txt) | 신규 설명 보강 |
| 13 | 미통과 | CPU 과점유 수치와 종료 판단의 연결 | 4 | [3절](../MISSION_REPORT.md#3-bug-cpu-latency--cpu-threshold), [5-1절](../MISSION_REPORT.md#5-1-무엇이-감시하고-무엇이-종료하나) | [cpu-threshold L113–L207](evidence/m1.2-m1.4/cpu-threshold.txt#L113-L207), [래퍼·커널 확인](evidence/m1.2-m1.4/wrapper-and-kernel-checks.txt) | 신규 설명 보강. **한계 유지:** OS CPU 급상승 미관측 |
| 14 | 미통과 | 교착상태 4대 조건의 정의와 사례 | 5 | [4절](../MISSION_REPORT.md#4-bug-deadlock) | [deadlock L1–L170](evidence/m1.2-m1.4/deadlock.txt#L1-L170) | 신규 설명 보강 |
| 15 | 미통과 | 순환 대기 타임라인 및 스택 추적 여부 | 5 | [4절](../MISSION_REPORT.md#4-bug-deadlock) | [deadlock L1–L170](evidence/m1.2-m1.4/deadlock.txt#L1-L170), [live-samples](evidence/m1.2-m1.4/live-samples.txt) | 신규 설명 보강. **한계 유지:** 스택 추적 미확보 |
| 16 | 미통과 | 탐지 개선·알림·샘플링 조정 제안 | 2 | [5-5절](../MISSION_REPORT.md#5-5-운영-환경-개선-제안-아직-구현하지-않음) | — (실측이 아닌 설명·제안) | 신규 설명 보강 |
| 17 | 미통과 | 장애별 치명도와 예방책 | 6 | [6-1절](../MISSION_REPORT.md#6-1-세-장애의-영향-비교), [6-3절](../MISSION_REPORT.md#6-3-예방) | — (실측이 아닌 설명·제안) | 신규 설명 보강 |
| 18 | 미통과 | 동시 장애 대응 우선순위 결정 절차 | 6 | [6-2절](../MISSION_REPORT.md#6-2-장애가-동시에-일어났을-때) | — (실측이 아닌 설명·제안) | 신규 설명 보강 |
| 19 | 미통과 | 코드 수준의 개선 대상과 기대 효과 | 3–5 | [7절](../MISSION_REPORT.md#7-코드-수준의-개선-제안) | — (실측이 아닌 설명·제안) | 신규 설명 보강 |
| 20 | 미통과 | 회고·문서화·자동화 계획 | 6 | [8절](../MISSION_REPORT.md#8-회고-및-자동화-계획) | [수행 기록](mission/RESUME.md) | 신규 설명 보강 |

- **기존 증적 재배치:** 이미 있던 측정값을 [통합 보고서](../MISSION_REPORT.md) 본문에 모았습니다. 새 실험은 하지 않았습니다.
- **#3·#13의 한계:** 임계 초과 시각과 종료 기록은 있지만, OS CPU 급상승과 `Watchdog` 명칭은 기록에 없습니다. 종료 판단은 앱 내부의 `Current Load`와 연결되며 OS CPU 수치와는 연결되지 않습니다. 이와 별개로 공식 요구사항 4는 PARTIAL입니다.
- **#15의 한계:** 순환 대기는 락 로그의 시간 순서와 스레드 상태로 추론했습니다. 실제 스택 추적은 확보하지 않았습니다.

### 공식 동료평가 문항 — 미확보

| 문항 번호 | 문항 원문 | 시연 STEP | 답변 | 증적 |
| --- | --- | --- | --- | --- |
| (문항 확보 후 기록) | | | | |

[s3-1]: https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=3-1
[s3-2]: https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=3-2
[s4-1]: https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=4-1
[s4-2]: https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=4-2
[s4-3]: https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=4-3
[s4-4]: https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=4-4
[s5-1]: https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=5-1
[s5-2]: https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=5-2
[s5-3]: https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=5-3
[s6-1]: https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=6-1
[s6-2]: https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=6-2
[s6-3]: https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=6-3
[s6-4]: https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=6-4
[s7-1]: https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=7-1
[s7-2]: https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=7-2
[sq-1]: https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=SQ-1
[sq-2]: https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=SQ-2
[sq-3]: https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=SQ-3
