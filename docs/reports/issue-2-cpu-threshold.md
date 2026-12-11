# [Incident] agent-leak-app: CPU 부하 임계 초과(Threshold Violated) 후 SIGTERM 종료 (CPU Latency/Spike)

- 환경: `b4-2-lab` (OrbStack 2.2.1, Ubuntu 24.04.5 x86_64, CPU 6), 실행 계정 `agent-runner`
- 실험일: 2026-12-04 (M1.3), 실행: `run-agent.sh --approved-app-run` (기록 1초 간격, 상한 150초)
- 증거: [cpu-threshold.txt](../evidence/m1.2-m1.4/cpu-threshold.txt), [other-runs.txt](../evidence/m1.2-m1.4/other-runs.txt)(같은 조건 반복 3회), [oom-memoryguard.txt](../evidence/m1.2-m1.4/oom-memoryguard.txt)의 `m12-oom-limit300`
- 라벨(제안): `incident`, `cpu`, `watchdog`

## Description

`MEMORY_LIMIT`/`CPU_MAX_OCCUPY`가 300/80, 512/80, 512/100(시험한 조합)이면 `CpuWorker`가 시작된다. 앱이 보고하는 부하(`Current Load`)는 5%에서 약 3초마다 올라간다. 약 50%가 찍히고 약 0.1초 뒤 `CPU Threshold Violated!`가 찍힌다. 그 직후 프로세스가 SIGTERM으로 끝난다(위반 로그 시각과 `run.txt` `end_ts`의 차이 2–4 ms, 6회). `CPU_MAX_OCCUPY`를 30·10으로 낮추면 같은 Worker가 한도에서 멈추고 식힌다(cooldown). 이 경우 150초 상한까지 정상 동작했다.

**예상과 다른 관측:** 앱이 보고한 부하는 50%까지 올랐다. 그러나 관제 도구로 잰 실제 CPU 사용률은 오르지 않았다. 위반 6회에서 worker `proc_cpu_pct`는 최대 4–5%, 시스템 전체 `sys_cpu_pct`는 최대 1.17%였다. `ru_utime_s`는 0.31–0.47초였다. 실행 중 표본(`m13-cpu-occ100`, [live-samples.txt](../evidence/m1.2-m1.4/live-samples.txt))에서 `ps -L`의 worker는 0.7% 이하였다. `top -b -H`의 상위 행은 모두 0.0%였고 앱 스레드는 상위에 없었다. 그래서 "특정 프로세스의 CPU 급상승을 관제 도구로 확인"은 **확인하지 못했다**. 아래에 있는 그대로 적는다.

| 실행 | `MEMORY_LIMIT` / `CPU_MAX_OCCUPY` | 생존 시간 | 위반 시점 Load | worker 최대 `proc_cpu_pct` | 종료 |
| --- | --- | --- | --- | --- | --- |
| `m12-oom-limit512` | 512 / 80 | 36.5 s | 50.62% | 5.00 | `signal=TERM` (143), `wrapper_sent=none` |
| `m12-oom-limit512-r2` | 512 / 80 | 33.4 s | 51.97% | 4.01 | 같음 |
| `m12-oom-limit512-r3` | 512 / 80 | 24.1 s | 54.52% | 4.00 | 같음 |
| `m12-oom-limit512-r4` | 512 / 80 | 36.5 s | 52.44% | 5.01 | 같음 |
| `m12-oom-limit300` | 300 / 80 | 24.1 s | 51.92% | 5.01 | 같음 |
| `m13-cpu-occ100` | 512 / 100 | 24.0 s | 50.61% | 4.01 | 같음 |
| `m13-cpu-occ30` | 512 / 30 | 150 s 상한까지 생존 | (위반 없음, `Peak reached (30.00%)` 후 cooldown 반복) | 10.02 | 래퍼의 시간 초과 SIGTERM (`stop_reason=max_runtime`) |
| `m13-cpu-occ10` | 512 / 10 | 150 s 상한까지 생존 | (위반 없음, `Peak reached (10.00%)` 후 cooldown 반복) | 6.00 | 위와 같음 |

모두 `MULTI_THREAD_ENABLE=false`이다. `CPU_MAX_OCCUPY`를 80→100으로 바꾼 것만 다른 실행이 `m12-oom-limit512`와 `m13-cpu-occ100`이다. 30·10과 비교한 것도 같은 512 조건이다.

## Evidence & Logs

**1. 앱 로그 (`agent_app.log`, `m13-cpu-occ100`).**

```
2026-12-04 12:10:30,951 [INFO] [CpuWorker] Started. Maximum CPU Limit: 100%
2026-12-04 12:10:30,951 [INFO] [CpuWorker] Current Load: 5.00%
2026-12-04 12:10:34,069 [INFO] [CpuWorker] Current Load: 12.21%
...
2026-12-04 12:10:52,774 [INFO] [CpuWorker] Current Load: 50.61%
2026-12-04 12:10:52,876 [CRITICAL] [CpuWorker] CPU Threshold Violated! (50.61000000000001%).
```

부팅 배너(`app.stdout.log`): `[ CPU    ] Limit: 100%  [ WARNING: Recommend Under 50% ]`. 30·10에서는 이 경고가 나오지 않았다.

**2. 종료 (`run.txt`).** `exit_kind=signal`, `signal=TERM`, `wrapper_sent=none`, `stop_reason=none`, `duration_ms=24046`. 래퍼는 신호를 보내지 않았다. 위반 로그(12:10:52.876) 직후 프로세스가 끝났다(`end_ts` 12:10:52.879).

**3. Watchdog 로그.** 로그와 표준 출력 어디에도 `Watchdog`이라는 단어는 없다. 이 앱에서 Watchdog 역할을 하는 종료 로그는 `[CRITICAL] [CpuWorker] CPU Threshold Violated!`이다. 그 직후 SIGTERM 종료가 이어졌다. 이것이 공식 요구의 "Watchdog 종료 로그"에 해당한다고 **판단**했지만, 이름이 다르므로 Owner 확인이 필요하다.

**4. 관제 도구의 CPU (worker `proc.csv`, `m12-oom-limit512`).** 6초 간격 발췌. `proc_cpu_pct`는 100 = 1코어, `sys_cpu_pct`는 머신 전체 기준이다.

```
time,elapsed_s,state,proc_cpu_pct,sys_cpu_pct,rss_kib
12:06:33.407,6.00,S,1.00,0.67,18412
12:06:45.411,18.01,S,2.00,0.50,18412
12:06:57.404,30.00,S,3.00,0.84,18412      <- 앱 로그 Current Load 36.56%
12:07:03.408,36.00,S,0.00,0.17,18412      <- 앱 로그 Current Load 50.62%, 0.3초 뒤 위반
```

`run.txt`의 커널 집계도 같다: 36.5초 동안 `ru_utime_s=0.38`, `ru_stime_s=0.01`. 실제로 CPU를 1%쯤 썼다는 뜻이다. 위반 6회 전체로는 `ru_utime_s` 0.31–0.47, `sys_cpu_pct` 최대 1.17이다. `m13-cpu-occ100` 실행 중 `ps -L` 표본에서도 worker는 `S` 상태, 0.7% 이하였다. `top -b -H` 상위 행은 모두 0.0%였다([live-samples.txt](../evidence/m1.2-m1.4/live-samples.txt)).

## Root Cause Analysis

- **관측 사실:**
  - `CPU_MAX_OCCUPY`가 배너 권장값(50% 미만)을 넘으면 부하가 50% 근처까지 오르고 `Threshold Violated` 뒤 SIGTERM으로 끝났다(6/6). 권장값 아래(30·10)에서는 부하가 한도에서 멈추고 cooldown을 반복했다(2/2).
  - 앱이 보고한 부하와 커널이 잰 CPU 시간은 크게 달랐다.
- **추론:** 앱의 `CpuWorker`는 자기 부하 지표(`Current Load`)를 점점 올리면서, 내부 임계(관측상 약 50%)를 넘으면 자기 프로세스를 SIGTERM으로 끝내는 감시 로직(Watchdog 역할)을 가진다. `CPU_MAX_OCCUPY`가 낮으면 그 값이 부하 상한으로 쓰여 임계에 닿지 않는다.
  - 80과 100에서 모두 50% 근처에서 위반했다. 그래서 위반 임계는 `CPU_MAX_OCCUPY` 자체가 아니라 50% 근처의 고정값으로 보인다.
  - 실제 CPU가 오르지 않은 것으로 보아, 이 환경에서 `Current Load`는 실제로 CPU를 쓰는 연산이 아니라 앱 내부에서 만든 값으로 **보인다**. 이 둘은 내부 구현을 보지 않고는 확정할 수 없다.
- **확인하지 못한 것:**
  - 40·50·60 등 경계 값은 시험하지 않았다(백로그).
  - 다른 하드웨어(Apple Silicon 등)에서 실제 CPU 사용 양상이 다른지도 확인하지 않았다.

## Workaround & Verification

- **임시 조치:** `CPU_MAX_OCCUPY`를 권장값 아래(30 이하)로 둔다. 근본 수정은 부하를 스스로 제한하는 코드(속도 조절, 작업 분할)이며, 환경변수는 원인 확인과 임시 조치 검증 수단이다.
- **Before:** `CPU_MAX_OCCUPY=80/100` → 24–36.5초 뒤 `Threshold Violated` + SIGTERM (6/6).
- **After:** `CPU_MAX_OCCUPY=30/10` → `Peak reached (30.00%)`/`(10.00%)` 후 `Cooldown complete (5.00%)` 반복. 150초 상한까지 위반 없음(2/2). 끝난 이유는 래퍼의 시간 제한(`stop_reason=max_runtime`)이다.
- **검증 한계:** CPU 급상승 자체를 관제 도구에서 볼 수 없었다. 그래서 "CPU가 실제로 내려갔다"는 Before/After 비교는 할 수 없다. 비교는 앱 로그의 부하 곡선, 종료 여부, 생존 시간으로 했다.

## 재현

> **실행 전제:** [실습 가이드 §0](../hands-on-guide.md#0-시작-전에-꼭--포트-노출-확인)의 포트 노출 조건(Owner 승인, LAN 비노출 확인)을 만족할 때만 실행한다. 확인할 수 없으면 실행하지 않는다.

```bash
sudo /opt/agent-app/bin/run-agent.sh --approved-app-run --name cpu-80 --interval 1 --max-runtime 150 \
  --set MEMORY_LIMIT=512 --set CPU_MAX_OCCUPY=80 --set MULTI_THREAD_ENABLE=false -- /opt/agent-app/agent-leak-app
```

자세한 순서와 해석은 [실습 가이드 §5](../hands-on-guide.md#5-cpu-spike--threshold-violated).
