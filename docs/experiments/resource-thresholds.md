# 추가 실험 — CPU·메모리 보호 동작의 경계

> **이 문서의 위치:** Owner 지시로 진행한 추가 실험이다. **공식 미션 요구사항이 아니며** Mission Core와 AI 사전평가 판정을 바꾸지 않는다. GPT 검수 전이다.
> 제공 앱은 실행하고 관찰하기만 했다. 디컴파일이나 리버스 엔지니어링은 하지 않았다.

## 한눈에 보기

| 설정 | 계속 동작한 값 | 앱이 스스로 종료한 값 | 관측된 경계 |
| --- | --- | --- | --- |
| `CPU_MAX_OCCUPY` (`MEMORY_LIMIT=512`) | 10~50 | 51~100 | **50과 51 사이** (50은 3회, 51은 3회 모두 같은 결과) |
| `MEMORY_LIMIT` (`CPU_MAX_OCCUPY=30`) | 257~512 | 50~256 | **256과 257 사이** (256은 3회, 257은 3회 모두 같은 결과) |

1. **경계는 앱 부팅 배너의 권장 기준과 일치한다.** 배너는 CPU 51 이상에 `Recommend Under 50%`, 메모리 256 이하에 `Recommend Over 256MB` 경고를 붙였다. 경고가 붙은 실행은 모두 앱이 스스로 끝났고, 경고가 없는 실행은 모두 150초 제한까지 동작했다.
2. **앱이 말하는 CPU 부하는 Linux가 잰 CPU와 다르다.** 설정 50에서 앱 부하는 50%까지 올랐지만 worker의 실제 CPU는 1초 표본으로 최대 10%, 실행 평균 1.9%였다.
3. **앱이 말하는 Heap은 Linux RSS와 거의 같이 움직인다.** 차이는 약 18MiB로 일정했다.

## 용어

| 용어 | 뜻 |
| --- | --- |
| Current Load | 앱의 `CpuWorker`가 로그에 적는 부하. 앱이 스스로 말하는 값이다 |
| worker CPU | Linux 커널이 기록한 worker 프로세스의 CPU 사용률. `monitor.sh watch`가 1초마다 잰다. 100%가 코어 1개이다 |
| Heap | 앱의 `MemoryWorker`가 쌓았다고 로그에 적는 메모리 |
| RSS | 프로세스가 실제로 차지한 물리 메모리. Linux가 잰 값이다 |
| Cooldown | 부하가 상한에 닿은 뒤 앱이 부하를 5%까지 낮추는 동작 |
| 메모리 정리 | 한도에 닿았을 때 앱이 쌓은 메모리를 비우고 계속 동작하는 것 (`Memory Cache Flushed`) |
| MemoryGuard | 한도에 닿았을 때 앱이 자기 프로세스를 종료하는 보호 기능 |

## 실행 조건과 재현

- 2026-12-30, 교육장 Intel Mac(Core i5-8600), OrbStack `b4-2-lab`(Ubuntu 24.04, x86_64). 총 **38회**, 순차 실행.
- 공통: `MULTI_THREAD_ENABLE=false`, 관제 1초, 회당 150초 제한. 실행은 기존 `run-agent.sh`, 관측은 기존 `monitor.sh watch`를 그대로 썼다.
- 실행 전 `prepare-demo.sh --bootstrap`: PASS 27 / FAIL 0. LAN 노출 꺼짐, 가짜 리스너의 Mac 전달은 `127.0.0.1`뿐이었다.
- 매 실행 전후로 남은 프로세스, 게스트와 Mac의 포트 15034, LAN 설정, 커널 `oom_kill`을 확인했다. 38회 모두 정상이었다.
- 실행 중 Mac 포트를 약 1초마다 확인했다. 표본 3,259개 중 루프백 전달 3,190개, 리스너 없음 69개, LAN 노출 0개.

```bash
bash scripts/prepare-demo.sh --bootstrap          # 환경과 LAN 비노출 확인. 실패하면 중단
bash scripts/experiments/run-thresholds.sh ~/b42-out my-cpu-050:512:50 my-mem-257:257:30   # 이름:메모리:CPU
```

> 제공 앱을 실행하므로 Owner의 단계 승인이 있을 때만 쓴다. 이미 쓴 실행 이름은 거부한다.

저장된 증거로 집계와 그래프를 다시 만드는 것은 앱 실행 없이 가능하다.

```bash
python3 scripts/experiments/thresholds.py summary
python3 scripts/experiments/thresholds.py charts
```

**로그를 섞지 않은 방법:** 앱 로그는 여러 실행이 한 파일에 이어진다. Wrapper가 실행 직전에 남긴 로그 크기 이후만 그 실행의 로그로 썼고, 모든 줄의 시각이 실행 구간 안에 있고 부팅이 한 번뿐인지 집계할 때 검사한다.

## 1. CPU 실험

![설정값별 앱 부하 최대값과 Linux CPU 최대값](img/cpu-by-setting.svg)

파란 막대는 앱이 말하는 부하, 주황 막대는 Linux가 잰 CPU이다. 50까지는 앱이 살아남고 51부터는 끝난다.

![부하의 시간 변화](img/cpu-traces.svg)

30과 50에서는 부하가 상한까지 올랐다가 5%로 내려가는 과정이 반복된다. 100에서는 cooldown 없이 올라가다가 끝난다.

| 실행 | 설정 | 앱 Load 최대 | 첫 cooldown 시작 (시각 · 부하) | 첫 cooldown 종료 (시각 · 부하) | 시작/종료 횟수 | 상승 / cooldown 소요(초) | 위반 로그 | worker CPU 최대 / 평균 | 생존 | 종료 주체 · 신호 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| [cpu-010-r1](../evidence/resource-thresholds/th-cpu-010-r1.txt) | 10 | 10.00% | 5.38초 · 10.00% | 11.62초 · 5.00% | 14 / 13 | 2.1~12.5 / 3.1~9.3 | 없음 | 8.00% / 1.39% | 150.1초 | Wrapper 시간 제한 · TERM |
| [cpu-020-r1](../evidence/resource-thresholds/th-cpu-020-r1.txt) | 20 | 20.00% | 14.71초 · 20.00% | 30.30초 · 5.00% | 6 / 6 | 9.4~15.6 / 9.3~15.6 | 없음 | 8.99% / 1.57% | 150.1초 | Wrapper 시간 제한 · TERM |
| [cpu-030-r1](../evidence/resource-thresholds/th-cpu-030-r1.txt) | 30 | 30.00% | 14.67초 · 30.00% | 27.14초 · 5.00% | 4 / 4 | 11.5~21.8 / 12.5~21.9 | 없음 | 14.01% / 1.60% | 150.1초 | Wrapper 시간 제한 · TERM |
| [cpu-040-r1](../evidence/resource-thresholds/th-cpu-040-r1.txt) | 40 | 40.00% | 27.14초 · 40.00% | 52.09초 · 5.00% | 3 / 3 | 15.6~23.9 / 18.7~28.1 | 없음 | 9.01% / 1.75% | 150.1초 | Wrapper 시간 제한 · TERM |
| [cpu-049-r1](../evidence/resource-thresholds/th-cpu-049-r1.txt) | 49 | 49.00% | 27.20초 · 49.00% | 58.38초 · 5.00% | 3 / 2 | 23.9~34.3 / 31.2 | 없음 | 9.02% / 1.96% | 150.1초 | Wrapper 시간 제한 · TERM |
| [cpu-049-r2](../evidence/resource-thresholds/th-cpu-049-r2.txt) | 49 | 49.00% | 30.27초 · 49.00% | 64.61초 · 5.00% | 2 / 2 | 27.1~37.5 / 34.3~43.7 | 없음 | 9.00% / 1.81% | 150.1초 | Wrapper 시간 제한 · TERM |
| [cpu-050-r1](../evidence/resource-thresholds/th-cpu-050-r1.txt) | 50 | 50.00% | 39.61초 · 50.00% | 70.82초 · 5.00% | 2 / 2 | 28.1~36.4 / 28.1~31.2 | 없음 | 10.02% / 1.93% | 150.1초 | Wrapper 시간 제한 · TERM |
| [cpu-050-r2](../evidence/resource-thresholds/th-cpu-050-r2.txt) | 50 | 50.00% | 33.39초 · 50.00% | 70.81초 · 5.00% | 2 / 2 | 30.2~37.5 / 24.9~37.4 | 없음 | 8.07% / 1.82% | 150.0초 | Wrapper 시간 제한 · TERM |
| [cpu-050-r3](../evidence/resource-thresholds/th-cpu-050-r3.txt) | 50 | 50.00% | 30.31초 · 50.00% | 70.87초 · 5.00% | 3 / 2 | 24.9~28.1 / 21.8~40.6 | 없음 | 10.00% / 1.99% | 150.0초 | Wrapper 시간 제한 · TERM |
| [cpu-051-r1](../evidence/resource-thresholds/th-cpu-051-r1.txt) | 51 | 51.00% | 35.45초 · 51.00% | 없음 | 1 / 0 | 33.3 / – | **있음** (36.55초 · 51.00%) | 4.00% / 0.72% | 36.5초 | 앱 자체 종료 · TERM |
| [cpu-051-r2](../evidence/resource-thresholds/th-cpu-051-r2.txt) | 51 | 51.00% | 32.33초 · 51.00% | 없음 | 1 / 0 | 30.2 / – | **있음** (33.44초 · 51.00%) | 5.00% / 0.76% | 33.4초 | 앱 자체 종료 · TERM |
| [cpu-051-r3](../evidence/resource-thresholds/th-cpu-051-r3.txt) | 51 | 51.00% | 35.42초 · 51.00% | 없음 | 1 / 0 | 33.3 / – | **있음** (36.53초 · 51.00%) | 5.01% / 0.83% | 36.5초 | 앱 자체 종료 · TERM |
| [cpu-060-r1](../evidence/resource-thresholds/th-cpu-060-r1.txt) | 60 | 51.19% | 없음 | 없음 | 0 / 0 | – / – | **있음** (27.17초 · 51.19%) | 5.00% / 0.76% | 27.2초 | 앱 자체 종료 · TERM |
| [cpu-070-r1](../evidence/resource-thresholds/th-cpu-070-r1.txt) | 70 | 58.30% | 없음 | 없음 | 0 / 0 | – / – | **있음** (30.29초 · 58.30%) | 6.01% / 1.03% | 30.3초 | 앱 자체 종료 · TERM |
| [cpu-080-r1](../evidence/resource-thresholds/th-cpu-080-r1.txt) | 80 | 58.28% | 없음 | 없음 | 0 / 0 | – / – | **있음** (36.53초 · 58.28%) | 5.00% / 0.80% | 36.5초 | 앱 자체 종료 · TERM |
| [cpu-090-r1](../evidence/resource-thresholds/th-cpu-090-r1.txt) | 90 | 51.21% | 없음 | 없음 | 0 / 0 | – / – | **있음** (33.41초 · 51.21%) | 4.00% / 0.88% | 33.4초 | 앱 자체 종료 · TERM |
| [cpu-100-r1](../evidence/resource-thresholds/th-cpu-100-r1.txt) | 100 | 55.92% | 없음 | 없음 | 0 / 0 | – / – | **있음** (30.32초 · 55.92%) | 5.00% / 0.90% | 30.3초 | 앱 자체 종료 · TERM |

- 시각은 실행 시작부터 잰 값이다. 소요 시간은 가장 짧은 값과 긴 값이다. 시작 횟수가 종료보다 1 많은 실행은 cooldown 도중에 시간 제한으로 끝났다.
- 51~100에서는 메모리 작업이 시작되지 않았다. 그래서 worker CPU를 10~50의 값과 바로 비교할 수 없다.

### 관측된 경계

- **50.00%는 위반이 아니었고 51.00%는 위반이었다.** 50 조건은 부하가 50.00%에 7번 닿았지만 위반 로그가 없었다.
- **51 조건에서는 `Peak reached (51.00%). Starting cooldown...`이 찍히고도 약 1.1초 뒤 위반으로 끝났다**(3회 모두). 즉 cooldown을 시작하는 상한과 종료를 결정하는 기준은 별개로 보인다.

  ```
  12:53:19,078 [INFO] [CpuWorker] Peak reached (51.00%). Starting cooldown...
  12:53:20,083 [INFO] [CpuWorker] Current Load: 51.00%
  12:53:20,185 [CRITICAL] [CpuWorker] CPU Threshold Violated! (51%).
  ```

- 60~100은 부하가 설정값에 닿기 전, 51.19~58.30%에서 끝났다. 설정값을 높여도 더 높은 부하까지 버티지 않았다. 부하가 한 번에 오르는 폭이 일정하지 않아 50을 처음 넘는 값이 매번 다르다.
- 생존 시간(27~37초)도 설정값과 비례하지 않았다. 60은 27초, 51은 33~37초였다.

## 2. 메모리 실험

![설정값별 Heap과 RSS 최대값](img/mem-by-limit.svg)

255~258의 최대 메모리는 거의 같은데, 256까지는 앱이 끝나고 257부터는 살아남는다. 메모리를 더 많이 써서 끝난 것이 아니라 한도에 닿았을 때의 **대응이 다르다**.

![Heap과 RSS의 시간 변화](img/mem-traces.svg)

| 실행 | 설정 | Heap 최대 (MB) | RSS 최대: 1초 표본 / 커널 집계 (MiB) | MemoryGuard 종료 | `Reached Limit` / `Flushed` | 생존 | 종료 주체 · 신호 | `oom_kill` |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| [mem-050-r1](../evidence/resource-thresholds/th-mem-050-r1.txt) | 50 | 50 | 43.2 / 68.2 | **있음** (50MB) | 0 / 0 | 5.2초 | 앱 자체 종료 · KILL | 0 → 0 |
| [mem-100-r1](../evidence/resource-thresholds/th-mem-100-r1.txt) | 100 | 100 | 93.1 / 117.9 | **있음** (100MB) | 0 / 0 | 11.3초 | 앱 자체 종료 · KILL | 0 → 0 |
| [mem-150-r1](../evidence/resource-thresholds/th-mem-150-r1.txt) | 150 | 150 | 143.2 / 168.0 | **있음** (150MB) | 0 / 0 | 17.4초 | 앱 자체 종료 · KILL | 0 → 0 |
| [mem-200-r1](../evidence/resource-thresholds/th-mem-200-r1.txt) | 200 | 200 | 193.2 / 218.0 | **있음** (200MB) | 0 / 0 | 23.4초 | 앱 자체 종료 · KILL | 0 → 0 |
| [mem-250-r1](../evidence/resource-thresholds/th-mem-250-r1.txt) | 250 | 250 | 243.2 / 268.0 | **있음** (250MB) | 0 / 0 | 29.5초 | 앱 자체 종료 · KILL | 0 → 0 |
| [mem-255-r1](../evidence/resource-thresholds/th-mem-255-r1.txt) | 255 | 275 | 268.2 / 293.0 | **있음** (275MB) | 0 / 0 | 32.6초 | 앱 자체 종료 · KILL | 0 → 0 |
| [mem-256-r1](../evidence/resource-thresholds/th-mem-256-r1.txt) | 256 | 275 | 268.2 / 293.0 | **있음** (275MB) | 0 / 0 | 32.5초 | 앱 자체 종료 · KILL | 0 → 0 |
| [mem-256-r2](../evidence/resource-thresholds/th-mem-256-r2.txt) | 256 | 275 | 268.2 / 293.0 | **있음** (275MB) | 0 / 0 | 32.6초 | 앱 자체 종료 · KILL | 0 → 0 |
| [mem-256-r3](../evidence/resource-thresholds/th-mem-256-r3.txt) | 256 | 275 | 268.2 / 293.0 | **있음** (275MB) | 0 / 0 | 32.6초 | 앱 자체 종료 · KILL | 0 → 0 |
| [mem-257-r1](../evidence/resource-thresholds/th-mem-257-r1.txt) | 257 | 275 | 268.5 / 293.2 | 없음 | 4 / 4 | 150.1초 | Wrapper 시간 제한 · TERM | 0 → 0 |
| [mem-257-r2](../evidence/resource-thresholds/th-mem-257-r2.txt) | 257 | 275 | 268.4 / 293.2 | 없음 | 4 / 4 | 150.1초 | Wrapper 시간 제한 · TERM | 0 → 0 |
| [mem-257-r3](../evidence/resource-thresholds/th-mem-257-r3.txt) | 257 | 275 | 268.6 / 293.4 | 없음 | 4 / 4 | 150.0초 | Wrapper 시간 제한 · TERM | 0 → 0 |
| [mem-258-r1](../evidence/resource-thresholds/th-mem-258-r1.txt) | 258 | 275 | 268.5 / 293.3 | 없음 | 4 / 4 | 150.0초 | Wrapper 시간 제한 · TERM | 0 → 0 |
| [mem-275-r1](../evidence/resource-thresholds/th-mem-275-r1.txt) | 275 | 275 | 288.4 / 293.1 | 없음 | 4 / 4 | 150.1초 | Wrapper 시간 제한 · TERM | 0 → 0 |
| [mem-276-r1](../evidence/resource-thresholds/th-mem-276-r1.txt) | 276 | 300 | 293.6 / 318.3 | 없음 | 3 / 3 | 150.1초 | Wrapper 시간 제한 · TERM | 0 → 0 |
| [mem-300-r1](../evidence/resource-thresholds/th-mem-300-r1.txt) | 300 | 300 | 293.4 / 318.3 | 없음 | 3 / 3 | 150.1초 | Wrapper 시간 제한 · TERM | 0 → 0 |
| [mem-350-r1](../evidence/resource-thresholds/th-mem-350-r1.txt) | 350 | 350 | 343.5 / 368.3 | 없음 | 3 / 3 | 150.0초 | Wrapper 시간 제한 · TERM | 0 → 0 |
| [mem-400-r1](../evidence/resource-thresholds/th-mem-400-r1.txt) | 400 | 400 | 393.5 / 418.2 | 없음 | 2 / 2 | 150.1초 | Wrapper 시간 제한 · TERM | 0 → 0 |
| [mem-450-r1](../evidence/resource-thresholds/th-mem-450-r1.txt) | 450 | 450 | 443.5 / 468.4 | 없음 | 2 / 2 | 150.0초 | Wrapper 시간 제한 · TERM | 0 → 0 |
| [mem-500-r1](../evidence/resource-thresholds/th-mem-500-r1.txt) | 500 | 500 | 493.3 / 518.2 | 없음 | 2 / 2 | 150.0초 | Wrapper 시간 제한 · TERM | 0 → 0 |
| [mem-512-r1](../evidence/resource-thresholds/th-mem-512-r1.txt) | 512 | 525 | 522.9 / 543.3 | 없음 | 2 / 2 | 150.0초 | Wrapper 시간 제한 · TERM | 0 → 0 |

- 커널 집계는 `run.txt`의 `ru_maxrss`이다. 1초 표본은 마지막 25MB가 늘어난 직후의 종료나 정리를 놓치므로 대체로 더 작다.

### 정리 전후의 변화

| 실행 | 설정 | 정리 시각(초) | 정리 직전 Heap | 정리 직전 → 직후 RSS (MiB) | 정리 후 첫 Heap 로그 |
| --- | --- | --- | --- | --- | --- |
| [mem-257-r1](../evidence/resource-thresholds/th-mem-257-r1.txt) | 257 | 33.69 · 69.30 · 104.84 · 140.32 | 275MB | 268.5 → 18.4 · 268.4 → 68.4 · 268.4 → 68.4 · 268.4 → 68.4 | 25MB, 약 5초 뒤 |
| [mem-300-r1](../evidence/resource-thresholds/th-mem-300-r1.txt) | 300 | 36.80 · 75.33 · 113.86 | 300MB | 293.4 → 18.4 · 293.4 → 68.4 · 293.4 → 68.4 | 25MB, 약 5초 뒤 |
| [mem-400-r1](../evidence/resource-thresholds/th-mem-400-r1.txt) | 400 | 48.92 · 99.80 | 400MB | 393.5 → 18.4 · 393.4 → 168.4 | 25MB, 약 5초 뒤 |
| [mem-512-r1](../evidence/resource-thresholds/th-mem-512-r1.txt) | 512 | 64.24 · 130.28 | 525MB | 522.9 → 18.4 · 517.6 → 67.5 | 25MB, 약 5초 뒤 |

- `Memory Usage Reached Limit`과 `Memory Cache Flushed`는 항상 짝으로 나왔고 간격은 3~11ms였다(21회 실행, 55번). 나머지 실행의 값은 [flushes.tsv](../evidence/resource-thresholds/flushes.tsv)에 있다.
- 앱은 정리 직후의 Heap을 로그에 남기지 않는다. 약 5초 뒤 첫 로그가 25MB이다.
- 첫 정리 뒤 RSS는 시작 수준(약 18MiB)으로 돌아왔다. 두 번째부터는 대부분 약 68MiB, 네 번은 약 168MiB가 남았다. 남은 구간에서는 Heap이 다시 늘어도 RSS가 그대로여서, 남은 메모리를 다시 쓰는 것으로 보인다(추론).

### 관측된 경계

- **256 이하는 MemoryGuard 종료, 257 이상은 정리 후 계속 동작이다.** 두 동작이 한 실행에서 함께 나온 적은 없다.
- **실제로 반응하는 값은 설정값이 아니라 그 이상인 첫 25MB 배수이다.** Heap이 약 3.05초마다 25MB씩 늘기 때문이다. 256은 275MB, 512는 525MB에서 반응했다. 275는 275MB, 276은 300MB에서 정리해 이 관계를 확인했다.
- 종료 조건에서 한도를 올리면 생존 시간이 늘어난다(50은 5초, 256은 33초). 계속 늘어나는 메모리를 해결한 것은 아니다.
- 커널 `oom_kill`은 38회 모두 0 → 0이다. 종료는 커널이 아니라 앱이 했다.

## 3. 앱의 숫자와 Linux의 숫자

| | 앱이 말하는 값 | Linux가 잰 값 | 관계 |
| --- | --- | --- | --- |
| CPU | Current Load 최대 10~58% | worker CPU 1초 표본 최대 4~17%, 평균 0.6~2.0% | **서로 다르다.** 50 조건에서 부하는 50%인데 평균 CPU는 1.9%이다 |
| 메모리 | Heap 최대 50~525MB | 커널 집계 RSS 최대 68~543MiB | **거의 같다.** RSS는 Heap보다 약 18MiB 크다 |

- 설정값 10에서 50으로 올릴 때 평균 worker CPU는 1.4%에서 1.9%로 조금 늘었다. 관계가 전혀 없다고 할 수는 없지만 앱 부하의 증가 폭과는 크게 다르다.
- CPU 최대값은 1초 표본 하나의 값이라 흔들린다. 가장 큰 17.02%(`mem-257-r2`)는 메모리 정리 직후에 나왔다.
- **그래서 이 실험은 "CPU 급상승을 관제 도구로 확인"한 증거가 아니다.** 기존의 CPU 관측 PARTIAL 판정을 바꿀 근거를 찾지 못했다.
- 실무에서는 앱이 보고하는 지표만 믿지 않고 OS가 잰 값과 함께 본다. 이번처럼 두 값이 다르면 무엇을 잰 값인지부터 확인한다.

## 4. 사실, 추론, 미확인

**관측 사실**
- CPU 50 이하(9회)는 cooldown을 반복했고 51 이상(8회)은 위반 로그 뒤 SIGTERM으로 끝났다.
- 메모리 256 이하(9회)는 MemoryGuard 로그 뒤 SIGKILL로 끝났고 257 이상(12회)은 정리를 반복했다.
- 앱 자체 종료 17회는 모두 `stop_reason=none`, `wrapper_sent=none`이다. 나머지 21회는 Wrapper가 150초에 SIGTERM을 보냈다. SIGTERM은 양쪽에 다 나오므로 신호 이름만으로 구분하지 않았다.
- 배너 경고가 없는 실행에서만 `Scenario Selected: [Healthy System Monitoring]`이 찍혔다.

**추론** (내부 구현은 확인하지 않음)
- 앱은 시작할 때 설정값을 권장 기준과 비교해 실행할 동작을 고르는 것으로 보인다. 경고 유무와 이후 동작이 38회 모두 일치했다.
- CPU 종료 기준은 설정값과 무관하게 50% 바로 위에 고정된 것으로 보인다.
- Current Load는 실제 CPU 사용량이 아니라 앱이 만들어 내는 값으로 보인다.

**미확인**
- 부하 50.00%와 51.00% 사이의 정확한 종료 기준. 이번에는 51.00% 미만의 위반이 없었다. 이전 실험에서는 [50.61%](../evidence/m1.2-m1.4/cpu-threshold.txt)의 위반이 있었다.
- 종료 신호를 보낸 프로세스. 앱 로그와 Wrapper 기록으로 앱의 자체 종료라고 판단했으며 신호의 발신자를 직접 추적하지는 않았다.
- 이번에 고정한 조건 밖의 조합. CPU 경계는 메모리 512, 메모리 경계는 CPU 30에서만 확인했다.
- 150초 이후의 동작, `MULTI_THREAD_ENABLE=true`, 다른 CPU 구조(arm64)에서의 결과.
- 경계 밖의 조건은 대부분 1회만 실행했다.

## 5. 증거

| 파일 | 내용 |
| --- | --- |
| [evidence/resource-thresholds/](../evidence/resource-thresholds/) `th-*.txt` | 실행별 `run.txt`, 그 실행의 앱 로그와 표준 출력, worker와 부모의 1초 관제값(열 일부) |
| [bootstrap.txt](../evidence/resource-thresholds/bootstrap.txt) | 실험 전 환경과 LAN 비노출 점검 결과 |
| [summary.tsv](../evidence/resource-thresholds/summary.tsv) | 38회의 집계 |
| [cycles.tsv](../evidence/resource-thresholds/cycles.tsv) | cooldown 한 번마다의 시작·종료 시각과 부하 |
| [flushes.tsv](../evidence/resource-thresholds/flushes.tsv) | 메모리 정리 한 번마다의 전후 값 |

계정 이름(`invoked_by`)만 빼고 옮겼다. 관제 원본 전체는 게스트의 `/var/lib/agent-lab/experiments/*-th-*`에 있다. RSS와 CPU의 최대값은 집계 도구와 별개로 `awk`로 다시 계산해 38회 모두 일치했다.
