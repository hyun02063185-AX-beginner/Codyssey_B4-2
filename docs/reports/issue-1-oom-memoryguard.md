# [Incident] agent-leak-app: Memory Leak으로 MemoryGuard가 프로세스를 강제 종료 (OOM Crash)

- 환경: `b4-2-lab` (OrbStack 2.2.1, Ubuntu 24.04.5 x86_64, 메모리 15 GiB, CPU 6), 실행 계정 `agent-runner`
- 실험일: 2026-12-04 (M1.2), 실행: `run-agent.sh --approved-app-run` (기록 1초 간격, 상한 150초)
- 증거: [oom-memoryguard.txt](../evidence/m1.2-m1.4/oom-memoryguard.txt), 비교용 [cpu-threshold.txt](../evidence/m1.2-m1.4/cpu-threshold.txt)의 `m13-cpu-occ30`
- 라벨(제안): `incident`, `memory-leak`, `oom`

## Description

`MEMORY_LIMIT`을 256 이하로 주고 앱을 실행하면 작업 프로세스(worker)의 메모리가 일정한 속도로 계속 늘어난다. 한도를 넘는 순간 앱의 `MemoryGuard`가 `Self-terminating`을 남기고 프로세스가 SIGKILL로 끝난다. 한도가 작을수록 일찍 죽는다.

| 실행 | `MEMORY_LIMIT` | 생존 시간 | 마지막 Heap 로그 | worker 최대 RSS (`monitor.sh watch`) | 종료 |
| --- | --- | --- | --- | --- | --- |
| `m12-oom-limit128` | 128 | **17.5 s** (17,467 ms) | 150 MB | 146,368 KiB | `signal=KILL` (137) |
| `m12-oom-limit200` | 200 | **23.5 s** (23,480 ms) | 200 MB | 197,684 KiB | `signal=KILL` (137) |
| `m12-oom-limit256` | 256 | **32.7 s** (32,709 ms) | 275 MB | 274,464 KiB | `signal=KILL` (137) |
| `m12-oom-limit300` | 300 | (누수 시나리오 없음, CPU 시나리오로 진행) | — | 18,444 KiB | `signal=TERM` (143, [CPU 리포트](issue-2-cpu-threshold.md)) |

공통 조건: `CPU_MAX_OCCUPY=80`, `MULTI_THREAD_ENABLE=false`, 나머지 5개 경로 변수 동일.

## Evidence & Logs

**1. 메모리 상승 (관제 도구).** `monitor.sh watch`가 1초마다 worker의 `/proc/<pid>/status`에서 RSS를 기록했다. `m12-oom-limit256` 발췌(5초 간격으로 줄임, 전체 행은 증거 파일의 `--- worker proc.csv` 절):

```
time,elapsed_s,state,proc_cpu_pct,rss_kib
12:05:49.228,0.00,S,,18424
12:05:54.222,5.00,R,1.00,52560
12:05:59.223,10.00,S,0.00,95236
12:06:04.222,15.00,S,4.01,146444
12:06:09.225,20.00,S,0.00,172048
12:06:14.231,25.01,S,0.00,223256
12:06:19.225,30.00,S,3.00,274464
12:06:21.231,32.01,S,0.00,274464     <- 마지막 표본, 12:06:21.718 MemoryGuard 종료
```

CPU는 거의 쓰지 않으면서(`proc_cpu_pct` 0–4) 메모리만 늘었다. 앱이 찍는 `Current Heap`은 3.05초마다 25 MB씩 늘었다(약 8.2 MB/s). RSS도 같은 계단으로 늘어서 Heap 값과 거의 같았다(256 실험: Heap 275 MB, RSS 최대 274,464 KiB ≈ 268 MiB).

**2. MemoryGuard 강제 종료 로그 (앱 로그 `/var/log/agent-app/agent_app.log`).**

```
2026-12-04 12:06:21,718 [INFO] [MemoryWorker] Current Heap: 275MB
2026-12-04 12:06:21,718 [CRITICAL] [MemoryGuard] Memory limit exceeded (275MB >= 256MB) / (Recommend Over 256MB)
2026-12-04 12:06:21,718 [CRITICAL] [MemoryGuard] Self-terminating process 42496 to prevent system instability.
```

`42496`은 `run.txt`의 `worker_pid`와 같다. 부팅 배너도 `[ MEMORY ] Limit: 256MB [ WARNING: Recommend Over 256MB ]`로 경고했다.

**3. 종료 방식 (`run.txt`, `supervise.py`가 `wait4`로 기록).** `exit_kind=signal`, `signal=KILL`, `wrapper_sent=none`, `stop_reason=none`. 래퍼는 아무 신호도 보내지 않았다. 이 값은 **부모** 프로세스의 종료 상태다. worker의 종료 방식은 `wait4`로 받을 수 없다. MemoryGuard가 worker를 끝냈다는 것은 앱 로그(`Self-terminating process <worker PID>`)와 worker `watch`의 소멸 시각에 근거한 판단이다.

**4. 커널 OOM killer가 아님.** 실행 전후 `/proc/vmstat`의 `oom_kill` 카운터가 `0 → 0`이었다([wrapper-and-kernel-checks.txt](../evidence/m1.2-m1.4/wrapper-and-kernel-checks.txt), Claude 실측). 같은 시간대 `dmesg`에도 `oom`·`Killed process` 줄이 없었다. 메모리 15 GiB 중 약 270 MB만 썼으므로 시스템 메모리 부족 상황도 아니었다.

## Root Cause Analysis

- **관측 사실:** worker의 RSS가 앱의 Heap 로그와 같은 속도로 해제 없이 계속 늘었다. 한도에 닿은 바로 그 밀리초에 `MemoryGuard` CRITICAL 로그가 찍혔고, 프로세스는 SIGKILL로 끝났다. 래퍼는 신호를 보내지 않았고 커널 OOM 카운터는 그대로였다.
- **추론:** 앱 내부의 `MemoryWorker`가 할당한 메모리를 놓아주지 않는다(메모리 누수). 앱 자신의 감시 기능 `MemoryGuard`가 `MEMORY_LIMIT`과 비교해 자기 worker를 SIGKILL로 끝낸다. 커널 OOM killer가 아니라 **애플리케이션 수준의 자체 종료**다. 부모 프로세스도 같은 `signal=KILL`로 끝났다. 부모가 worker의 종료 신호를 그대로 이어받는 구조로 보이지만, 내부 구현은 확인하지 않았다(디컴파일 금지).
- **생존 시간이 한도에 비례하는 이유:** 증가 속도가 일정(약 8.2 MB/s)하므로 생존 시간 ≈ 한도 ÷ 증가 속도 + 시작 지연 약 2초. 128 → 17.5 s, 200 → 23.5 s, 256 → 32.7 s.
- **확인하지 못한 것:** 누수가 어떤 자료구조에서 생기는지는 바이너리를 보지 않는 한 알 수 없다.

## Workaround & Verification

- **임시 조치:** `MEMORY_LIMIT`을 배너가 권하는 256보다 크게(300·512) 준다. 근본 수정은 누수 코드를 고치는 것이며, 환경변수 변경은 원인 확인과 임시 조치 검증 수단이다.
- **Before:** `MEMORY_LIMIT=128/200/256` → 누수 시나리오, 17.5–32.7초 후 MemoryGuard SIGKILL (3회 모두).
- **After:**
  - `MEMORY_LIMIT=300/512`(CPU 80)에서는 누수 시나리오 자체가 시작되지 않았다(5회). 대신 CPU 시나리오로 진행했다([CPU 리포트](issue-2-cpu-threshold.md)).
  - 세 조건을 모두 권장 범위로 둔 `512/30/false`(`m13-cpu-occ30`)에서는 Heap이 525 MB에서 `Memory Cache Flushed. Process Stabilized.`로 되돌아가는 정상 동작이 2번 보였다. worker RSS 최대 530,856 KiB였고, 150초 상한까지 MemoryGuard 종료 없이 살아 있었다.
- **주의:** `MEMORY_LIMIT`은 시나리오 선택에도 영향을 준다(≤256 누수, ≥300 CPU). "한도를 올리면 생존 시간이 늘어난다"는 128→256 구간에서만 측정했다. 256과 300 사이 경계는 시험하지 않았다.

## 재현

> **실행 전제:** [실습 가이드 §0](../hands-on-guide.md#0-시작-전에-꼭--포트-노출-확인)의 포트 노출 조건(Owner 승인, LAN 비노출 확인)을 만족할 때만 실행한다. 확인할 수 없으면 실행하지 않는다.

```bash
sudo /opt/agent-app/bin/run-agent.sh --approved-app-run --name oom-128 --interval 1 --max-runtime 150 \
  --set MEMORY_LIMIT=128 --set CPU_MAX_OCCUPY=80 --set MULTI_THREAD_ENABLE=false -- /opt/agent-app/agent-leak-app
awk '/^oom_kill /' /proc/vmstat     # 실행 전후 비교
```

자세한 순서와 해석은 [실습 가이드 §4](../hands-on-guide.md#4-oom-memory-leak--memoryguard).
