# B4-2 증빙 색인

요구사항 문장은 [Notion 미션 카드](https://app.notion.com/p/3d462d4e038081e4afddc74379e1602b)의 "Mission Core — 공식 요구사항"을 그대로 옮겼다. 공식 전문의 보관 위치는 아직 없다([START.md](START.md#공식-원문)). 증빙은 실제 실행한 결과만 적는다.

상태: `미착수` · `PASS` · `미검증` · `예외`

## 필수 (Mission Core)

| # | 공식 요구사항 | 상태 | 근거 (커밋 SHA · 로그 · 화면) | 확인일 |
| --- | --- | --- | --- | --- |
| 1 | 제공 `agent-leak-app` 실행에 필요한 일반 사용자·환경변수·키·포트·로그 조건을 충족한다. | 미검증 | 조건 구성과 정적 검증만 완료(M1.1): 전용 일반 사용자 `agent-runner`(nologin, 보조 그룹 없음), 공식 경로 변수, `secret.key` root:agent-runner 0640(공식 지정 값과 해시 일치, 2026-12-04), 15034 비어 있음, 로그 디렉터리 쓰기 권한 — `check-env.sh --as agent-runner` 결과는 [RESUME.md](RESUME.md#앱-배치와-권한-qa). 앱 실행으로 충족을 확인하는 것은 다음 승인 단계(M1.2) | 2026-12-04 |
| 2 | OOM 케이스에서 `monitor.sh`로 메모리 상승을 관찰하고 MemoryGuard 강제 종료 로그를 식별한다. | 미착수 | | |
| 3 | `MEMORY_LIMIT` 변경 전후를 최소 2회 실행해 생존 시간 차이를 기록한다. | 미착수 | | |
| 4 | CPU 케이스에서 특정 프로세스 CPU 급상승을 관제 도구로 확인하고 Watchdog 종료 로그를 식별한다. | 미착수 | | |
| 5 | `CPU_MAX_OCCUPY` 변경 전후를 비교한다. | 미착수 | | |
| 6 | Deadlock 케이스에서 PID 존재, CPU/MEM 정체, 로그 멈춤을 증명하고 스레드/락 대기를 논리적으로 추론한다. | 미착수 | | |
| 7 | `MULTI_THREAD_ENABLE` 변경으로 deadlock 재현/회피 결과를 비교한다. | 미착수 | | |
| 8 | 각 케이스 리포트에 Description, Evidence & Logs, Root Cause Analysis, Workaround & Verification을 포함한다. | 미착수 | | |
| 9 | OOM/CPU/Deadlock 각각의 필수 증거 자료를 첨부한다. | 미착수 | | |

## 준비 상태 (요구사항 판정 아님)

| 준비 항목 | 상태 | 위치 |
| --- | --- | --- |
| 프로세스 단위 연속 관측 (`monitor.sh watch`: CPU·RSS·스레드·LISTEN·소멸 시각) | 구축, 합성 프로세스로 자체 시험 143/143 (2026-12-04 최신 코드) | [monitoring.md](../monitoring.md), [자체 시험 기록](../evidence/m1.1-monitor-selftest.txt) |
| 실험 실행 래퍼 (`run-agent.sh` + `supervise.py`: 실험별 기록, 자발적 종료와 시그널 종료 구분, 승인 장치) | 구축, 위 자체 시험에 포함 | [monitoring.md §8](../monitoring.md#8-실행-래퍼-run-agentsh) |

자체 시험 수치는 도구가 동작한다는 확인일 뿐이다. 항목 2–9의 증거로 쓰지 않는다.

## 제출물

Notion 카드 "완료 기준 / 제출물" 원문:

> - OOM Crash, CPU Latency/Spike, Deadlock 각각 GitHub Issue 형식 기술 보고서 총 3건
> - PDF 또는 GitHub Repository 링크 형태 제출
> - 각 리포트에 현상·재현 증거·근본 원인·조치·Before/After 검증 포함

| 제출물 | 상태 | 위치 |
| --- | --- | --- |
| Issue 형식 리포트 — OOM Crash | 미착수 | |
| Issue 형식 리포트 — CPU Latency/Spike | 미착수 | |
| Issue 형식 리포트 — Deadlock | 미착수 | |
| 제출 (PDF 또는 GitHub Repository 링크) | 미제출 | |

## 보너스 (필수와 별개)

| 보너스 요구사항 | 상태 | 근거 |
| --- | --- | --- |
| 로그 타임스탬프와 실행 순서를 분석해 Round-Robin/FCFS/Priority 중 스케줄링 알고리즘을 추론하고 장단점 및 적합 서비스 유형을 정리한다. | 미착수 | |

## 별도 상태

| 구분 | 상태 |
| --- | --- |
| 기능 완료 (FEATURE_GATE) | 미진행 |
| 학습 완료 | 미진행 |
| 제출·동료평가 | 미진행 |
