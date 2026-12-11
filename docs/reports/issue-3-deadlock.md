# [Incident] agent-leak-app: 두 작업 스레드가 서로의 락을 기다리는 Deadlock (프로세스는 살아 있으나 진행 없음)

- 환경: `b4-2-lab` (OrbStack 2.2.1, Ubuntu 24.04.5 x86_64, CPU 6), 실행 계정 `agent-runner`
- 실험일: 2026-12-04 (M1.4), 실행: `run-agent.sh --approved-app-run` (기록 1초 간격, 상한 90·60초)
- 증거: [deadlock.txt](../evidence/m1.2-m1.4/deadlock.txt), 비교용 [cpu-threshold.txt](../evidence/m1.2-m1.4/cpu-threshold.txt)의 `m13-cpu-occ30`
- 라벨(제안): `incident`, `deadlock`, `threads`

## Description

`MULTI_THREAD_ENABLE=true`로 실행하면 부팅 7초 뒤 작업 스레드 2개가 생긴다. 2초 뒤 두 스레드가 서로 상대가 가진 자원을 기다리며 `BLOCKED`를 남긴다. 그 뒤로 로그가 한 줄도 늘지 않는다. 프로세스(PID)는 살아 있다. CPU는 0, 메모리는 그대로이고, 스스로 끝나지 않아 래퍼의 시간 제한(SIGTERM)으로만 끝났다. 2회 모두 같았다.

| 실행 | 조건 (`MEMORY_LIMIT`/`CPU_MAX_OCCUPY`/`MULTI_THREAD_ENABLE`) | 결과 |
| --- | --- | --- |
| `m14-deadlock-mt-true` | 512 / 30 / **true** | 12:16:45.877 이후 로그 정지. 90초 상한까지 PID 유지, 래퍼 SIGTERM으로 종료 |
| `m14-deadlock-mt-true-r2` | 512 / 30 / **true** | 12:18:33.303 이후 로그 정지. 60초 상한까지 PID 유지, 래퍼 SIGTERM으로 종료 |
| `m13-cpu-occ30` | 512 / 30 / **false** | `Healthy System Monitoring`. Scheduler 작업 완료, Memory·CPU Worker가 150초 동안 계속 로그를 남김 |

## Evidence & Logs

**1. 락 대기 로그 (`agent_app.log`, `m14-deadlock-mt-true`).** 이 줄들이 이 실행의 마지막 로그다.

```
12:16:38,838 [WARNING] [System] CAUTION: Strict resource locking is enabled.
12:16:43,865 [INFO] [AgentWorker][Worker-Thread-1] LOCK ACQUIRED: [Shared_Memory_A]. (Holding...)
12:16:43,866 [INFO] [AgentWorker][Worker-Thread-2] LOCK ACQUIRED: [Socket_Pool_B]. (Holding...)
12:16:45,876 [INFO] [AgentWorker][Worker-Thread-1] Need resource [Socket_Pool_B] to finish job.
12:16:45,876 [INFO] [AgentWorker][Worker-Thread-1] WAITING for [Socket_Pool_B]... (Status: BLOCKED)
12:16:45,877 [INFO] [AgentWorker][Worker-Thread-2] Need resource [Shared_Memory_A] to write logs.
12:16:45,877 [INFO] [AgentWorker][Worker-Thread-2] WAITING for [Shared_Memory_A]... (Status: BLOCKED)
```

**2. PID 존재, CPU·MEM 정체 (worker `proc.csv`, 15초 간격 발췌).**

```
time,elapsed_s,state,proc_cpu_pct,sys_cpu_pct,rss_kib,vmsize_kib,threads,vol_ctxt
12:16:42.908,6.00,S,0.00,0.17,18480,28676,1,2
12:16:43.907,7.00,S,0.00,0.17,18560,176140,3,14     <- 스레드 2개 생성
12:17:05.912,29.01,S,0.00,0.17,18560,176140,3,14
12:17:35.907,59.00,S,0.00,0.33,18560,176140,3,14
12:18:05.905,89.00,S,0.00,0.34,18528,176140,3,14     <- 마지막 표본, PID 그대로
```

첫 실행에서 스레드가 생긴 뒤 82초 동안 다음이 모두 그대로였다(반복 실행은 52초 동안 RSS 18,476 KiB, `vol_ctxt` 16 고정):
- `proc_cpu_pct`는 0.00
- RSS는 18,560 → 18,528 KiB(32 KiB 감소, 증가 없음)
- `threads`는 3
- 자발적 문맥 교환 수 `vol_ctxt`는 14

**정정(2026-12-11):** `vol_ctxt`는 `/proc/PID/status`의 값으로 대상 PID(주 스레드)만의 자발적 문맥 교환 수다. 정상 실행 `m13-cpu-occ30`에서도 시작 약 4초 뒤부터 마지막 표본(149초)까지 35로 멈춰 있었다([cpu-threshold.txt](../evidence/m1.2-m1.4/cpu-threshold.txt)). 그래서 `vol_ctxt` 고정은 진행이 멈췄다는 근거가 되지 않는다. 판단은 로그 정지, CPU 0, 작업 스레드의 `futex_wait`로 한다.

**3. 스레드 상태 (`threads.csv` 요약, `ps -L`, `top -H`).** `threads.csv`의 `wchan`은 커널 안에서 그 스레드가 기다리는 함수다.

| | Deadlock (`true`) | 정상 (`false`, `m13-cpu-occ30`) |
| --- | --- | --- |
| 주 스레드 | `futex_wait` 83 / `do_select` 7 | `futex_wait` 147 / `do_select` 3 |
| 작업 스레드 1 | **`futex_wait` 81** / `do_select` 2 | `do_select` 145 (`R` 1) |
| 작업 스레드 2 | **`futex_wait` 81** / `do_select` 2 | `do_select` 146 |

실행 중 `ps -L -o pid,tid,ni,pcpu,stat,wchan`(12:17:01, 12:17:21, [live-samples.txt](../evidence/m1.2-m1.4/live-samples.txt))에서도 worker의 TID 3개가 모두 `SNl`이었다(N: nice 10, l: 멀티스레드). `top -b -H`에서도 세 TID 모두 `S`, 0.0%였다.

**4. 종료 (`run.txt`).** `stop_reason=max_runtime`, `wrapper_sent=TERM`, `signal=TERM`, `duration_ms=90026`. 앱은 스스로 끝나지 않았다.

## Root Cause Analysis

- **관측 사실:**
  - 로그: Thread-1은 `Shared_Memory_A`를 가진 채 `Socket_Pool_B`를 기다린다. Thread-2는 `Socket_Pool_B`를 가진 채 `Shared_Memory_A`를 기다린다.
  - 그 뒤 로그 정지, CPU 0, RSS 정지.
  - 작업 스레드 두 개가 모두 커널의 `futex_wait`에 있다. 정상 조건의 작업 스레드는 `do_select`(시간 대기)에 있었다.
- **추론:** 두 스레드가 락 두 개를 **서로 반대 순서로** 잡는다(A→B, B→A). 각자 첫 락을 쥔 채 두 번째 락을 기다리므로 순환 대기가 생겼다. Deadlock의 네 조건이 모두 성립한다:
  - 상호 배제
  - 점유 대기
  - 비선점(타임아웃 없이 기다림)
  - 순환 대기

  Linux에서 사용자 공간 락(mutex 등)을 기다리는 스레드는 보통 `futex` 시스템 호출로 잠들므로 `wchan=futex_wait`가 이와 맞는다. 주 스레드의 `futex_wait`는 로그의 `Waiting for worker threads to complete`와 맞는다. 작업 스레드의 끝(join)을 기다리는 것으로 보인다. 락의 실제 구현(어떤 라이브러리인지)은 바이너리를 보지 않고는 확정할 수 없다.
- **왜 CPU·메모리가 정체하나:** 잠든(blocked) 스레드는 스케줄되지 않으므로 CPU를 쓰지 않는다. 새 할당도 하지 않는다. Spin 방식이었다면 CPU가 100% 근처였을 것이다. 0이므로 잠드는 방식의 대기다.

## Workaround & Verification

- **임시 조치:** `MULTI_THREAD_ENABLE=false`로 동시 실행을 끈다. 근본 수정은 다음 중 하나다:
  - 모든 스레드가 같은 순서로 락을 잡게 한다(lock ordering).
  - 두 자원을 한 번에 얻는다.
  - 타임아웃을 두고 실패 시 놓는다(`try_lock`).
- **Before (`true`, 2/2):** 부팅 9초 뒤 BLOCKED 2줄, 그 뒤 로그 정지, 60·90초 동안 PID 유지·CPU 0·`futex_wait`. 시간 제한으로만 종료.
- **After (`false`, `m13-cpu-occ30`·`m13-cpu-occ10`):**
  - `Scenario Selected: [Healthy System Monitoring]`.
  - Scheduler 작업 A·B·C가 1.1초 만에 `All tasks completed.`.
  - 그 뒤 150초 동안 Memory·CPU Worker 로그가 계속 늘었다.
  - 작업 스레드는 `do_select`였다.
- **검증 한계:** `true`에 다른 조건(누수·CPU 시나리오 조건)을 함께 준 경우는 시험하지 않았다.

## 재현

> **실행 전제:** [실습 가이드 §0](../hands-on-guide.md#0-시작-전에-꼭--포트-노출-확인)의 포트 노출 조건(Owner 승인, LAN 비노출 확인)을 만족할 때만 실행한다. 확인할 수 없으면 실행하지 않는다.

```bash
sudo /opt/agent-app/bin/run-agent.sh --approved-app-run --name deadlock --interval 1 --max-runtime 60 \
  --set MEMORY_LIMIT=512 --set CPU_MAX_OCCUPY=30 --set MULTI_THREAD_ENABLE=true -- /opt/agent-app/agent-leak-app &
sleep 20; P=$(sed -n 's/^worker_pid=//p' "$(ls -1d /var/lib/agent-lab/experiments/*-deadlock | tail -1)/run.txt")
ps -L -o pid,tid,stat,pcpu,wchan:20 -p "$P"; top -b -H -n 1 -p "$P" | tail -n +7
```

자세한 순서와 해석은 [실습 가이드 §6](../hands-on-guide.md#6-deadlock--스레드-락-대기).
