# B4-2 증빙 색인

요구사항 문장은 [Notion 미션 카드](https://app.notion.com/p/3d462d4e038081e4afddc74379e1602b)의 "Mission Core — 공식 요구사항"을 그대로 옮겼다. 공식 전문에서 추출한 정리본을 비공개 Notion에 보관했고, 축자 전문·원본 PDF와는 대조하지 않았다([START.md](START.md#공식-원문)). 증빙은 실제 실행한 결과만 적는다.

상태: `미착수` · `PASS` · `PARTIAL`(일부만 확인) · `작성(검토 대기)` · `미검증` · `예외`

## 필수 (Mission Core)

| # | 공식 요구사항 | 상태 | 근거 (커밋 SHA · 로그 · 화면) | 확인일 |
| --- | --- | --- | --- | --- |
| 1 | 제공 `agent-leak-app` 실행에 필요한 일반 사용자·환경변수·키·포트·로그 조건을 충족한다. | PASS | 2026-12-04 M1.2 첫 실행(기록이 남은 14회 모두 같음): 앱 부팅 점검 `[1/6]`–`[6/6]` 모두 `[OK]` — `Running as service user 'agent-runner' (uid=999)`, `All required Envs correct`, `Verified 'secret.key' with correct key string.`(값 미출력), `Port 15034 is available.`, `Log directory is writable`. `ss`로 worker가 `0.0.0.0:15034` LISTEN, `agent_app.log` 생성(agent-runner 소유). 사전 검증 `check-env.sh` `errors=0`. [first-run.txt](../evidence/m1.2-m1.4/first-run.txt)(preflight·부팅 점검 14회·로그 소유권), [port-exposure.txt](../evidence/m1.2-m1.4/port-exposure.txt)(LISTEN), [실습 가이드 §2](../hands-on-guide.md#2-첫-실행--앱이-요구하는-조건-확인). **주의:** 0.0.0.0 바인딩이 OrbStack 설정으로 Mac LAN에 노출됨(BLOCKER, RESUME) | 2026-12-04 |
| 2 | OOM 케이스에서 `monitor.sh`로 메모리 상승을 관찰하고 MemoryGuard 강제 종료 로그를 식별한다. | PASS | `monitor.sh watch`(worker) RSS 18,424 → 274,464 KiB(256 실험), `[CRITICAL] [MemoryGuard] Memory limit exceeded (275MB >= 256MB)`·`Self-terminating process <worker PID>`, `oom_kill` 0→0·dmesg OOM 줄 없음([wrapper-and-kernel-checks.txt](../evidence/m1.2-m1.4/wrapper-and-kernel-checks.txt), Claude 실측)으로 커널 OOM killer와 구분. `run.txt`의 `signal=KILL`·`wrapper_sent=none`은 부모의 `wait4` 결과이고, worker를 MemoryGuard가 끝냈다는 것은 앱 로그에 근거한 판단. [oom-memoryguard.txt](../evidence/m1.2-m1.4/oom-memoryguard.txt), [리포트](../reports/issue-1-oom-memoryguard.md) | 2026-12-04 |
| 3 | `MEMORY_LIMIT` 변경 전후를 최소 2회 실행해 생존 시간 차이를 기록한다. | PASS | 128 → 17.5 s, 200 → 23.5 s, 256 → 32.7 s (다른 조건 동일). 300·512는 누수 시나리오가 시작되지 않음(CPU 시나리오). [리포트](../reports/issue-1-oom-memoryguard.md) | 2026-12-04 |
| 4 | CPU 케이스에서 특정 프로세스 CPU 급상승을 관제 도구로 확인하고 Watchdog 종료 로그를 식별한다. | **PARTIAL** | 종료 로그 식별: `[CRITICAL] [CpuWorker] CPU Threshold Violated! (50.6–54.5%)` 직후 SIGTERM 종료, `wrapper_sent=none`(6/6). `Watchdog`이라는 단어는 로그에 없음(Owner 확인 필요). **CPU 급상승은 관제 도구로 확인하지 못함:** 앱 보고 Load 5→50%인 동안 위반 6회에서 worker `proc_cpu_pct` 최대 4–5, `sys_cpu_pct` 최대 1.17, `ru_utime` 0.31–0.47초, 실행 중 `ps -L` 표본 worker 0.7% 이하·`top -b -H` 상위 행 모두 0.0%([live-samples.txt](../evidence/m1.2-m1.4/live-samples.txt)) — 예상과 다른 결과로 기록. [cpu-threshold.txt](../evidence/m1.2-m1.4/cpu-threshold.txt), [리포트](../reports/issue-2-cpu-threshold.md) | 2026-12-04 |
| 5 | `CPU_MAX_OCCUPY` 변경 전후를 비교한다. | PASS | 80·100 → 24–36.5 s 뒤 Threshold Violated + SIGTERM(6/6). 30·10 → `Healthy System Monitoring`, `Peak reached`에서 cooldown 반복, 150 s 상한까지 생존(2/2). [리포트](../reports/issue-2-cpu-threshold.md) | 2026-12-04 |
| 6 | Deadlock 케이스에서 PID 존재, CPU/MEM 정체, 로그 멈춤을 증명하고 스레드/락 대기를 논리적으로 추론한다. | PASS | `true`: BLOCKED 로그(Thread-1 A 보유·B 대기, Thread-2 B 보유·A 대기) 뒤 로그 정지, PID 90·60 s 유지, `proc_cpu_pct` 0, RSS 18,560→18,528 KiB·`vol_ctxt` 14(90 s 실행) / 18,476 KiB·16(60 s 실행) 고정, 세 스레드 `wchan=futex_wait`, `ps -L`·`top -H` 표본([live-samples.txt](../evidence/m1.2-m1.4/live-samples.txt)). 순환 대기 추론(관측과 추론 구분). [deadlock.txt](../evidence/m1.2-m1.4/deadlock.txt), [리포트](../reports/issue-3-deadlock.md) | 2026-12-04 |
| 7 | `MULTI_THREAD_ENABLE` 변경으로 deadlock 재현/회피 결과를 비교한다. | PASS | `true` 2/2 deadlock, `false`(같은 512/30) 정상 진행·작업 스레드 `do_select`. [리포트](../reports/issue-3-deadlock.md) | 2026-12-04 |
| 8 | 각 케이스 리포트에 Description, Evidence & Logs, Root Cause Analysis, Workaround & Verification을 포함한다. | 작성(검토 대기) | [OOM](../reports/issue-1-oom-memoryguard.md) · [CPU](../reports/issue-2-cpu-threshold.md) · [Deadlock](../reports/issue-3-deadlock.md). GitHub Issue 등록은 GPT 검수·Owner 승인 뒤 | 2026-12-04 |
| 9 | OOM/CPU/Deadlock 각각의 필수 증거 자료를 첨부한다. | 작성(검토 대기) | 검토·정제한 발췌 [docs/evidence/m1.2-m1.4/](../evidence/m1.2-m1.4/) (키 값·개인 정보 없음 확인). 원본 기록은 게스트 `/var/lib/agent-lab/experiments/`(Git 밖) | 2026-12-04 |

## 준비 상태 (요구사항 판정 아님)

| 준비 항목 | 상태 | 위치 |
| --- | --- | --- |
| 프로세스 단위 연속 관측 (`monitor.sh watch`: CPU·RSS·스레드·LISTEN·소멸 시각) | 구축, 합성 프로세스로 자체 시험 M1.1 143/143 → M1.2 worker 감시 추가 후 145/145 (앱 로그 사본 시험 5개는 앱 로그가 있어 설계대로 건너뜀) | [monitoring.md](../monitoring.md), [자체 시험 기록](../evidence/m1.1-monitor-selftest.txt) |
| 실험 실행 래퍼 (`run-agent.sh` + `supervise.py`: 실험별 기록, 자발적 종료와 시그널 종료 구분, 승인 장치) | 구축, 위 자체 시험에 포함 | [monitoring.md §8](../monitoring.md#8-실행-래퍼-run-agentsh--supervisepy) |

M1.2에서 worker 자식 프로세스 감시를 추가했다(자체 시험 145/145, [기록](../evidence/m1.2-monitor-selftest.txt)). 자체 시험 수치는 도구가 동작한다는 확인일 뿐이다. 항목 2–9의 증거로 쓰지 않는다.

## 제출물

Notion 카드 "완료 기준 / 제출물" 원문:

> - OOM Crash, CPU Latency/Spike, Deadlock 각각 GitHub Issue 형식 기술 보고서 총 3건
> - PDF 또는 GitHub Repository 링크 형태 제출
> - 각 리포트에 현상·재현 증거·근본 원인·조치·Before/After 검증 포함

| 제출물 | 상태 | 위치 |
| --- | --- | --- |
| Issue 형식 리포트 — OOM Crash | 작성(GPT 검수·Owner 승인 대기, Issue 미등록) | [issue-1-oom-memoryguard.md](../reports/issue-1-oom-memoryguard.md) |
| Issue 형식 리포트 — CPU Latency/Spike | 작성(GPT 검수·Owner 승인 대기, Issue 미등록) | [issue-2-cpu-threshold.md](../reports/issue-2-cpu-threshold.md) |
| Issue 형식 리포트 — Deadlock | 작성(GPT 검수·Owner 승인 대기, Issue 미등록) | [issue-3-deadlock.md](../reports/issue-3-deadlock.md) |
| 제출 (PDF 또는 GitHub Repository 링크) | 미제출 | |

## 보너스 (필수와 별개)

| 보너스 요구사항 | 상태 | 근거 |
| --- | --- | --- |
| 로그 타임스탬프와 실행 순서를 분석해 Round-Robin/FCFS/Priority 중 스케줄링 알고리즘을 추론하고 장단점 및 적합 서비스 유형을 정리한다. | 작성 | 앱 내부 Scheduler 로그로 Round-Robin 추론(커널 스케줄러 판정 아님). [bonus-scheduling.md](../reports/bonus-scheduling.md), [scheduler-bonus.txt](../evidence/m1.2-m1.4/scheduler-bonus.txt) |

## 별도 상태

| 구분 | 상태 |
| --- | --- |
| 기능 완료 (FEATURE_GATE) | 미판정 (Mission Core 6/9 PASS — 1·2·3·5·6·7, 4 PARTIAL, 8·9 작성·검토 대기) |
| 학습 완료 | 미진행 |
| 제출·동료평가 | 미진행 |
