# B4-2 동료평가 시연 안내서

B4-1에서 만든 서버 관제 기술로 **장애를 발견하고, 증거로 원인을 추론하고, 조치 전후를 비교하는 과정**을 보여 주는 문서입니다. 위에서 아래로 따라가면 발표가 끝납니다.

```text
환경 확인 → 앱 실행 → 관제 → 메모리 장애 → CPU 장애 → 교착상태 → 종합 비교·리포트 → 스케줄링 추론 → 정리
 (STEP 0)  (STEP 1) (STEP 2)  (STEP 3)    (STEP 4)   (STEP 5)     (STEP 6)          (STEP 7)
```

- 명령어와 옵션의 뜻: [명령어 학습 안내서](peer-review-command-guide.md) · 요구사항별 근거: [평가 체크리스트](peer-review-checklist.md) · 혼자 전체를 반복할 때: [재실습 가이드](hands-on-guide.md)
- 공식 동료평가 문항은 아직 확보하지 못했습니다. 이 문서는 공식 미션 요구사항을 기준으로 구성한 것이며 합격 판정이 아닙니다.

## 시연 전에 정할 것

### 시간 계획

목표는 약 15분입니다. **설계 목표이며 실제로 잰 시간이 아닙니다.** 환경 구축과 질의응답은 제외합니다.

| STEP | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 목표(분) | 1 | 1 | 1 | 3 | 3 | 3 | 2 | 1 |

### 두 가지 시연 경로

| 경로 | 언제 | 무엇을 보여 주나 |
| --- | --- | --- |
| **실시간** | 아래 조건을 **모두** 만족할 때 | 제공 앱을 4번 실행(정상 1, 장애 3)하고, 나머지 비교는 기존 실측 기록으로 설명 |
| **기록** | 하나라도 만족하지 못할 때 | 앱을 실행하지 않고, 각 STEP의 `기록 경로` 명령으로 2026-12-04 실측 기록을 읽으며 설명 |

실시간 경로의 조건:

1. [README Quick Start](../README.md#0-quick-start--환경-준비-및-시연-시작)의 `scripts/prepare-demo.sh`가 `[DONE] 시연 준비 완료`로 끝났다.
2. [재실습 가이드 §0-1](hands-on-guide.md#0-1-앱을-띄우기-전에-가짜-리스너로-전달-경로-확인-필수)의 가짜 리스너 확인을 통과했고, 리스너가 끝난 뒤 포트가 비었다.
3. Owner가 이번 시연의 제공 앱 실행을 승인했다. `[DONE]`은 환경 점검 결과일 뿐 실행 승인이 아닙니다.

> 앱은 게스트에서 `0.0.0.0:15034`로 열립니다. OrbStack 설정에 따라 Mac의 LAN으로 노출될 수 있어서 2번 확인이 필요합니다([실측 기록](evidence/m1.2-m1.4/port-exposure.txt)).

### 터미널 세 개

| 이름 | 위치 | 용도 |
| --- | --- | --- |
| **Mac** | 호스트 Mac, 저장소 루트 | 환경 확인, 기존 기록·리포트 열기 |
| **A** | Linux 게스트 `b4-2-lab` | 앱 실행. 실행 중에는 다른 명령을 입력하지 않음 |
| **B** | Linux 게스트 `b4-2-lab` | 실행 중인 앱 관찰 |

A와 B는 새 Mac 터미널에서 각각 `orbctl run -m b4-2-lab bash`로 들어갑니다. 명령 블록마다 어느 터미널인지 적었습니다.

### 결과의 종류

| 표시 | 뜻 |
| --- | --- |
| **실시간** | 지금 화면에 나온 값. PID, 시각, 자원 사용량은 매번 다릅니다 |
| **기존 실측** | 2026-12-04에 `b4-2-lab`에서 제공 앱을 실행한 기록(15회 실행, 14회 보존) |
| **합성 시험** | 제공 앱이 아닌 `fake-agent.py`로 관제 도구를 시험한 결과. 장애의 증거로 쓰지 않습니다 |

---

## STEP 0. Linux 실습 환경 준비 (1분)

**1. 설명할 내용**

장애를 일으키는 실험이므로 Mac이 아닌 격리된 Linux 게스트에서, root가 아닌 전용 계정으로 실행합니다. 앱을 띄우기 전에 조건부터 확인해야 "환경이 틀린 것"과 "앱의 장애"를 구별할 수 있습니다.

**2. 직접 실행할 명령어**

Mac:

```bash
orbctl list
orbctl config show | grep -E 'machines\.(expose_ports_to_lan|forward_ports)'
```

B (게스트). 앞의 함수는 이후 STEP에서 씁니다. `pick 이름`은 **지금 실행 중인** 그 실험의 기록 디렉터리를 `D`, worker PID를 `P`에 담고(없으면 `중단`), `runlog 디렉터리`는 누적된 앱 로그에서 그 실행 구간만 보여 줍니다. 터미널 B를 새로 열면 다시 입력합니다.

```bash
RUNS=()
val() { sed -n "s/^$1=//p" "$2/run.txt"; }
alive() {
  local t; t=$(val worker_start_ticks "$1")
  [ -n "$t" ] && [ "$(awk '{print $22}' "/proc/$(val worker_pid "$1")/stat" 2>/dev/null)" = "$t" ]
}
pick() {
  D=$(ls -1d /var/lib/agent-lab/experiments/*-"$1" | tail -1); P=$(val worker_pid "$D")
  if [ -n "$P" ] && [ -z "$(val end_ts "$D")" ] && alive "$D"
  then RUNS+=("$D"); echo "기록 $D / worker PID $P"
  else D=; P=; echo "중단: 실행 중인 $1 실험이 없습니다"; return 1; fi
}
runlog() {
  local s e; s=$(val start_ts "$1" | cut -c1-23 | tr T. ' ,'); e=$(val end_ts "$1" | cut -c1-23 | tr T. ' ,')
  [ -n "$s" ] && { [ -n "$e" ] || alive "$1"; } || { echo "중단: 실험 기록을 읽을 수 없습니다"; return 1; }
  awk -v s="$s" -v e="$e" '$0 >= s && (e == "" || $0 <= e "~")' /var/log/agent-app/agent_app.log
}

hostname; . /etc/os-release; echo "$PRETTY_NAME"; uname -m
id agent-runner
sudo /opt/agent-app/bin/check-env.sh --as agent-runner \
  --set MEMORY_LIMIT=512 --set CPU_MAX_OCCUPY=30 --set MULTI_THREAD_ENABLE=false
```

**3. 확인할 핵심 출력**

- `b4-2-lab`이 `running`, `machines.expose_ports_to_lan: false`
- Ubuntu 24.04, `x86_64`(Apple Silicon Mac은 `aarch64`)
- `id` 결과에 `sudo` 그룹이 없음
- `[OK] KEY secret.key present (… content not shown)`, `[OK] PORT tcp/15034 is free`, 마지막 줄 `[RESULT] OK errors=0`

**4. 결과 해석**

경로, 권한, 키 파일의 존재, 포트, 실행 계정 점검을 통과했습니다. 이후 앱이 실패하면 이 항목들은 원인에서 먼저 제외할 수 있습니다. 키 내용이 맞는지는 앱이 부팅할 때 스스로 검사하므로 STEP 1에서 확인합니다.

**기록 경로** · Mac:

```bash
grep -E 'RESULT|KEY|PORT|Checking|Verifying' docs/evidence/m1.2-m1.4/first-run.txt
```

**5. 미션 스토리 연결** · [1-1 왜 원인을 찾아야 할까][s1-1] · [3-1 장애를 하나씩 일으키는 조건][s3-1]

**6. 관련 증적 및 리포트** · [first-run.txt](evidence/m1.2-m1.4/first-run.txt) · [README 환경변수 8개](../README.md#환경변수-8개) · [명령어 해설](peer-review-command-guide.md#step-0-linux-실습-환경-준비)

## STEP 1. 애플리케이션과 프로세스 구조 (1분)

**1. 설명할 내용**

- 제공받은 것은 실행 파일 `agent-leak-app` 하나입니다. 소스는 없고 디컴파일은 금지입니다.
- 직접 만든 것은 실행 래퍼 `run-agent.sh`·`supervise.py`, 사전 검증 `check-env.sh`, B4-1 `monitor.sh`에 더한 `watch` 모드입니다.
- 앱은 부모와 worker, 두 프로세스로 동작하고 실제 일은 worker가 합니다.

**2. 직접 실행할 명령어**

A (게스트). 정상 조건이며 120초 뒤 자동으로 끝납니다. 이 실행 하나를 STEP 2의 관제 대상, STEP 4·5의 After, STEP 7의 로그로 계속 씁니다.

```bash
sudo /opt/agent-app/bin/run-agent.sh --approved-app-run --name peer-run --interval 1 --max-runtime 120 \
  --set MEMORY_LIMIT=512 --set CPU_MAX_OCCUPY=30 --set MULTI_THREAD_ENABLE=false \
  -- /opt/agent-app/agent-leak-app
```

B (게스트). A에 `worker child pid=…` 줄이 나오면 **바로** 실행해, worker가 포트를 열었는지 봅니다.

```bash
pick peer-run && R=$D
sudo ss -H -ltnp 'sport = :15034'
```

Mac. 위에서 LISTEN 줄을 본 다음 이어서 확인합니다.

```bash
lsof -nP -iTCP:15034 -sTCP:LISTEN; echo "lsof 종료 코드=$?"
```

`127.0.0.1:15034`나 `[::1]:15034` 이외의 주소(`*:15034` 등)가 하나라도 보이거나 `lsof`가 오류를 내면 **A에서 즉시 `Ctrl-C`**로 멈추고 기록 경로로 바꿉니다. 목록 없이 종료 코드 1이면 Mac에 열린 포트가 없는 것이므로 계속해도 됩니다.

B (게스트). `pick`이 출력한 경로는 A의 `started … ->` 뒤 경로와 같아야 합니다.

```bash
PP=$(val pid "$D")
ps -o pid,ppid,user,ni,nlwp,rss,stat,args -p "$PP,$P"
pstree -aps "$P"
sudo grep -E '^\[[1-6]/6\]' "$D/app.stdout.log"
```

`R`은 이 정상 실행의 기록 위치입니다. STEP 4·5·7에서 비교할 때 다시 씁니다.

**3. 확인할 핵심 출력**

- A: `started pid=… as agent-runner`, `worker child pid=… found; watching it too`
- B: 앱 프로세스가 두 줄이고, 둘째 줄의 PPID가 첫째 줄의 PID와 같음. 사용자는 둘 다 `agent-r+`(agent-runner의 줄임 표시)
- B: 앱의 부팅 점검 `[1/6]`–`[6/6]`이 모두 `[OK]`

**4. 결과 해석**

부모는 일을 거의 하지 않습니다. 포트 LISTEN, 메모리 증가, 스레드 생성은 worker에서 관측됩니다. 기존 실측의 첫 실행에서는 부모만 기록해 RSS가 2,200 KiB로 고정되어 장애가 보이지 않았고, 그래서 래퍼가 worker도 따로 기록하도록 고쳤습니다. **관찰 대상을 잘못 고르면 장애가 있어도 보이지 않습니다.**

**기록 경로** · Mac:

```bash
grep -E '^(run_user|approved_app_run|pid|worker_pid)=' docs/evidence/m1.2-m1.4/first-run.txt
sed -n '/=== CPU sample 1/,/=== CPU sample 2/p' docs/evidence/m1.2-m1.4/live-samples.txt | tail -n 5
```

**5. 미션 스토리 연결** · [2-1 프로세스에서 무엇을 잴까][s2-1] · [2-2 스레드][s2-2] · [3-2 실행 주체와 기록 주체][s3-2] · [3-3 왜 장애가 기록에 없었을까][s3-3]

**6. 관련 증적 및 리포트** · [live-samples.txt](evidence/m1.2-m1.4/live-samples.txt) · [README 부모와 worker](../README.md#부모-프로세스와-worker-프로세스) · [명령어 해설](peer-review-command-guide.md#step-1-애플리케이션과-프로세스-구조)

## STEP 2. 시스템 관제 (1분)

**1. 설명할 내용**

| | `monitor.sh health` (B4-1에서 가져옴) | `monitor.sh watch` (B4-2에서 추가) |
| --- | --- | --- |
| 질문 | 지금 서버가 정상인가 | 이 프로세스가 시간에 따라 어떻게 변하나 |
| 대상 | 프로세스·포트 생존, 서버 전체 CPU·메모리·디스크 | 프로세스 하나의 CPU·RSS·스레드 |
| 결과 | 한 시점의 판정과 종료 코드 | 1초마다 한 줄씩 쌓이는 CSV |

**2. 직접 실행할 명령어** · B (게스트). STEP 1의 앱이 실행 중일 때:

```bash
W=$(mktemp -d /tmp/b42-peer.XXXXXX) &&
sudo env MONITOR_LOG_FILE="$W/health.log" /opt/agent-app/bin/monitor.sh health; echo "exit=$?"

sudo /opt/agent-app/bin/monitor.sh watch --pid "$P" --interval 1 --duration 5 --out "${W:?}/watch"

ps -o pid,stat,ni,pcpu,rss,etimes -p "$P"
top -b -n 1 -p "$P" | tail -n 2
tail -n 5 "$R/worker/proc.csv" | cut -d, -f1,6,7,8,10,12
```

마지막 명령의 열은 시각, 상태, `proc_cpu_pct`, `sys_cpu_pct`, `rss_kib`, 스레드 수입니다. 래퍼가 `watch`로 실행 시작부터 남기고 있는 기록입니다.

**3. 확인할 핵심 출력**

- `health`: `OK PROCESS`, `OK PORT`, `SUMMARY result=HEALTHY exit=0`. 방화벽은 `WARNING`일 수 있습니다. B4-2 환경에는 UFW를 구성하지 않았고, 경고는 종료 코드를 바꾸지 않습니다.
- `watch` 기록: 1초 간격으로 줄이 쌓임

> 제공 앱이 실행 중인 상태의 `health` 판정은 **아직 실측 기록이 없습니다**(앱이 없을 때 `UNHEALTHY`가 되는 것만 합성 시험으로 확인). 위 출력은 예상이며, 다르게 나오면 나온 그대로 설명합니다.

**4. 결과 해석**

`health`가 `HEALTHY`여도 메모리가 계속 늘고 있는지는 알 수 없습니다. 한 시점의 값으로는 "높다"까지만, 연속 기록이 있어야 "늘고 있다"거나 "멈췄다"를 말할 수 있습니다. STEP 5의 교착상태도 PID와 포트는 살아 있습니다.

끝나면 A가 `ended`를 출력할 때까지 기다립니다. 시간이 남아 있으면 A에서 `Ctrl-C`로 먼저 끝내도 됩니다.

**기록 경로** · 제공 앱 없이 관제 도구만 보여 주려면 [lab-guide.md §3](lab-guide.md#3-실행-래퍼로-합성-부하-실험-한-번)의 합성 부하를 씁니다(**합성 시험**이라고 밝힙니다). 기존 실측의 `watch` 기록은 Mac에서 봅니다.

```bash
grep -n -A 12 'worker proc.csv' docs/evidence/m1.2-m1.4/oom-memoryguard.txt | head -n 14
```

**5. 미션 스토리 연결** · [1-2 매분 점검으로 알 수 있는 범위][s1-2] · [2-1 무엇을 잴까][s2-1] · [3-2 누가 기록을 남길까][s3-2]

**6. 관련 증적 및 리포트** · [관제 설계](monitoring.md) · [합성 시험 기록 145/145](evidence/m1.2-monitor-selftest.txt) · [명령어 해설](peer-review-command-guide.md#step-2-시스템-관제)

## STEP 3. Memory Leak 및 OOM 분석 (3분)

**1. 설명할 내용**

메모리가 줄지 않고 늘다가 프로세스가 갑자기 죽는 장애입니다. **누가 죽였는지**를 종료 코드만으로 단정하지 않고 세 가지 기록으로 판별합니다.

**2. 직접 실행할 명령어**

B (게스트). 실행 전 커널 OOM 카운터와 커널 로그의 OOM 줄 수를 적어 둡니다.

```bash
grep oom_kill /proc/vmstat
sudo dmesg >/dev/null && sudo dmesg | grep -ciE 'out of memory|killed process'
```

A (게스트):

```bash
sudo /opt/agent-app/bin/run-agent.sh --approved-app-run --name peer-oom --interval 1 --max-runtime 90 \
  --set MEMORY_LIMIT=128 --set CPU_MAX_OCCUPY=80 --set MULTI_THREAD_ENABLE=false \
  -- /opt/agent-app/agent-leak-app
```

B (게스트). A에 `worker child pid=…`가 나오면 실행합니다. 프로세스가 사라지면 저절로 끝납니다.

```bash
pick peer-oom &&
while ps -o etimes=,rss= -p "$P"; do sleep 2; done
```

B (게스트). A에 `ended`가 나온 뒤:

```bash
cut -d, -f1,10 "$D/worker/proc.csv"
runlog "$D" | grep -E 'MemoryWorker|MemoryGuard'
grep -E '^(worker_pid|duration_ms|exit_kind|signal|wrapper_sent|stop_reason)=' "$D/run.txt"
grep oom_kill /proc/vmstat
sudo dmesg >/dev/null && sudo dmesg | grep -ciE 'out of memory|killed process'
```

Mac. 한도를 바꾼 기존 실측과 비교합니다.

```bash
grep -E '^(env_MEMORY_LIMIT|duration_ms|signal|wrapper_sent)=' docs/evidence/m1.2-m1.4/oom-memoryguard.txt
```

마지막 네 줄(`env_MEMORY_LIMIT=300`)은 누수가 아니라 CPU 시나리오가 시작된 실행입니다.

**3. 확인할 핵심 출력**

- `monitor.sh watch`가 남긴 `proc.csv`의 `rss_kib`(첫 명령, 둘째 열)가 계단처럼 커지고 줄지 않음
- `Memory limit exceeded (…MB >= 128MB)`, `Self-terminating process <PID>`의 PID가 `worker_pid`와 같음
- `signal=KILL`, `wrapper_sent=none`, `oom_kill` 값과 커널 로그의 OOM 줄 수가 실행 전과 같음(숫자 대신 오류가 나오면 확인하지 못한 것)

| `MEMORY_LIMIT` (기존 실측) | 생존 시간 | worker RSS 표본 최대 | 종료 |
| --- | --- | --- | --- |
| 128 | 약 17.5초 | 146,368 KiB | `signal=KILL` |
| 200 | 약 23.5초 | 197,684 KiB | `signal=KILL` |
| 256 | 약 32.7초 | 274,464 KiB | `signal=KILL` |

**4. 결과 해석**

| 누가 끝냈나 | 있어야 할 흔적 | 이번 결과 |
| --- | --- | --- |
| 실행 래퍼 | `wrapper_sent=TERM` 또는 `KILL` | `none` |
| 커널 OOM Killer | `oom_kill` 증가, `dmesg`의 `Killed process` | 없음 |
| 앱의 MemoryGuard | 앱 로그 `Self-terminating process` | **있음** |

- **관측:** 앱 로그의 Heap이 약 3초마다 25MB씩 늘고 RSS도 계단처럼 따라 늘었습니다. 한도에 이르자 MemoryGuard 로그를 남기고 끝났습니다.
- **`signal`의 범위:** `run.txt`의 `signal`은 래퍼가 확인한 **부모** 프로세스의 종료 신호입니다. worker가 스스로 끝났다는 판단은 MemoryGuard 로그의 PID와 worker가 사라진 시각에 근거합니다.
- **추론:** 앱이 할당한 메모리를 돌려주지 않는 누수로 보입니다. 소스를 보지 않았으므로 어떤 자료구조가 원인인지는 알 수 없습니다.
- **임시 조치:** 시험한 128·200·256에서는 `MEMORY_LIMIT`을 올릴수록 죽는 시점이 늦어졌습니다. 늘어나는 속도는 그대로이므로 **누수를 고친 것이 아닙니다.**
- **근본 해결:** 다 쓴 메모리를 해제하도록 코드를 고치는 것입니다.

**기록 경로** · Mac:

```bash
sed -n '/run 20261204T120548-m12-oom-limit256/,/run 20261204T120952/p' docs/evidence/m1.2-m1.4/oom-memoryguard.txt | grep -E 'MemoryWorker|MemoryGuard|^(worker_pid|signal|wrapper_sent|duration_ms)='
grep -A 8 '=== m12-oom-limit' docs/evidence/m1.2-m1.4/wrapper-and-kernel-checks.txt | grep -E '===|oom_kill|dmesg'
```

**5. 미션 스토리 연결** · [4-1 무엇이 쌓일까][s4-1] · [4-2 Heap과 RSS][s4-2] · [4-3 누가 끝냈을까][s4-3] · [4-4 한도를 높이면 해결될까][s4-4]

**대표 기록** · [통합 보고서 2절](../MISSION_REPORT.md#2-bug-memory-leak--oom): `m12-oom-limit256`(worker 42496)의 RSS·MemoryGuard 로그·종료 기록과 128/200/256 비교표

**예방 제안** · 참조 제거, 자원 해제, 캐시 크기 제한([7-1](../MISSION_REPORT.md#7-1-memory-leak--다-쓴-메모리를-돌려준다)). 실제로 고친 결과가 아니라 제안입니다.

**6. 관련 증적 및 리포트** · [OOM 리포트](reports/issue-1-oom-memoryguard.md) · [oom-memoryguard.txt](evidence/m1.2-m1.4/oom-memoryguard.txt) · [wrapper-and-kernel-checks.txt](evidence/m1.2-m1.4/wrapper-and-kernel-checks.txt) · [명령어 해설](peer-review-command-guide.md#step-3-memory-leak-및-oom-분석)

## STEP 4. CPU 장애 분석 (3분)

**1. 설명할 내용**

앱은 "부하가 50%를 넘었다"며 종료됩니다. 그런데 운영체제가 잰 CPU는 오르지 않았습니다. **앱이 스스로 말하는 값과 OS가 잰 값을 구분하고, 확인하지 못한 것은 못 했다고 말하는 것**이 이 STEP의 핵심입니다.

**2. 직접 실행할 명령어**

A (게스트):

```bash
sudo /opt/agent-app/bin/run-agent.sh --approved-app-run --name peer-cpu --interval 1 --max-runtime 90 \
  --set MEMORY_LIMIT=512 --set CPU_MAX_OCCUPY=80 --set MULTI_THREAD_ENABLE=false \
  -- /opt/agent-app/agent-leak-app
```

B (게스트). A에 `worker child pid=…`가 나오면 OS가 잰 CPU를 3초 간격으로 8번 봅니다.

```bash
pick peer-cpu &&
top -b -d 3 -n 8 -p "$P" | grep --line-buffered 'agent-l'
```

B (게스트). A에 `ended`가 나온 뒤 앱의 값과 OS의 값을 나란히 봅니다.

```bash
runlog "$D" | grep CpuWorker
awk -F, 'NR>1 && $7+0>p {p=$7+0} NR>1 && $8+0>s {s=$8+0} END {print "proc_cpu_pct max=" p+0, "sys_cpu_pct max=" s+0}' "$D/worker/proc.csv"
grep -E '^(duration_ms|signal|wrapper_sent|stop_reason|ru_utime_s)=' "$D/run.txt"
```

B (게스트). After는 STEP 1의 `CPU_MAX_OCCUPY=30` 실행입니다.

```bash
runlog "$R" | grep -E 'Peak reached|Cooldown complete|Threshold'
grep -E '^(duration_ms|stop_reason|wrapper_sent)=' "$R/run.txt"
```

**3. 확인할 핵심 출력**

- 앱 로그: `Current Load`가 5%에서 올라 약 50%를 넘고 `CPU Threshold Violated!`
- `run.txt`: `signal=TERM`, `wrapper_sent=none`
- OS 측정: `top`의 `%CPU`와 `proc_cpu_pct`가 앱의 값만큼 오르는지 **그대로 읽기**

| `CPU_MAX_OCCUPY` (기존 실측, 512 / false) | 앱 Load | 결과 | worker `proc_cpu_pct` 표본 최대 |
| --- | --- | --- | --- |
| 80 (4회) | 50–55%에서 위반 | 24.1–36.5초 뒤 SIGTERM | 4–5 |
| 100 (1회) | 50.61%에서 위반 | 24.0초 뒤 SIGTERM | 4 |
| 30 (1회) | 30%에서 낮추기 반복 | 150초 제한까지 생존 | 10 |
| 10 (1회) | 10%에서 낮추기 반복 | 150초 제한까지 생존 | 6 |

**4. 결과 해석**

- **관측:** 앱 내부 부하 `Current Load`가 약 50%를 넘으면 위반 로그 직후 SIGTERM으로 끝납니다. 80과 100에서 모두 50% 근처였으므로, 기준은 `CPU_MAX_OCCUPY` 값 자체가 아닌 것으로 보입니다.
- **관측하지 못한 것:** OS가 잰 CPU 급상승. 기존 실측에서 위반 6회의 worker `proc_cpu_pct`는 최대 4–5(코어 1개 = 100), 서버 전체는 최대 1.17이었습니다.
- **추론:** 앱 안에 자기 부하를 감시해 스스로 끝내는 기능(Watchdog 역할)이 있고, `Current Load`는 실제 CPU 사용량이 아니라 앱이 내부에서 만든 값으로 보입니다.
- **도구 문제가 아닌 근거:** 같은 `monitor.sh watch`가 합성 부하에서는 `proc_cpu_pct`를 약 100까지 기록했습니다(**합성 시험**, 제공 앱의 증거가 아님).
- **임시 조치와 한계:** 30·10으로 낮추면 종료되지 않았습니다. 다만 "150초 제한까지 살아 있었다"까지만 확인했고 그 이후는 모릅니다.

> **요구사항 4는 PARTIAL입니다.** 이유는 두 가지입니다. ① 관제 도구로 CPU 급상승을 확인하지 못했습니다. ② 종료 로그에 `Watchdog`이라는 단어가 없어 `CPU Threshold Violated!`를 그 로그로 보는 것은 판단입니다. 시연 중 OS CPU가 실제로 오른다면 새 관측으로 따로 기록하고, 기존 기록이나 판정을 그 자리에서 바꾸지 않습니다.

**기록 경로** · Mac:

```bash
sed -n '/run 20261204T121028-m13-cpu-occ100/,/worker threads.csv/p' docs/evidence/m1.2-m1.4/cpu-threshold.txt | grep -E 'CpuWorker|^(signal|wrapper_sent|duration_ms|ru_utime_s)='
sed -n '/run 20261204T121028-m13-cpu-occ100/,/worker threads.csv/p' docs/evidence/m1.2-m1.4/cpu-threshold.txt | grep -E '^12:10:[0-9.]+,' | cut -d, -f1,4,5
grep -E 'proc_cpu_pct|sys_cpu_pct' docs/evidence/m1.2-monitor-selftest.txt
```

둘째 명령의 열은 시각, `proc_cpu_pct`, `sys_cpu_pct`입니다. 셋째 명령은 합성 시험 결과입니다. After(`CPU_MAX_OCCUPY=30`)는 아래로 봅니다.

```bash
sed -n '/run 20261204T121118-m13-cpu-occ30/,/run 20261204T121350/p' docs/evidence/m1.2-m1.4/cpu-threshold.txt | grep -E 'Peak reached|Cooldown complete|^(stop_reason|duration_ms|wrapper_sent)='
```

**5. 미션 스토리 연결** · [5-1 사용률 100의 기준][s5-1] · [5-2 앱의 부하와 OS CPU][s5-2] · [5-3 한도를 낮추면][s5-3]

**대표 기록** · [통합 보고서 3절](../MISSION_REPORT.md#3-bug-cpu-latency--cpu-threshold): `m13-cpu-occ100`(앱의 자체 종료로 추론)과 `m13-cpu-occ30`(래퍼가 150초 제한으로 종료)의 비교. 둘 다 `signal=TERM`이므로 `wrapper_sent`를 함께 봅니다.

**예방 제안** · 작업량 제어, 작업 분할과 대기, 불필요한 반복 제거([7-2](../MISSION_REPORT.md#7-2-cpu--한-번에-하는-일을-제한한다)).

**6. 관련 증적 및 리포트** · [CPU 리포트](reports/issue-2-cpu-threshold.md) · [cpu-threshold.txt](evidence/m1.2-m1.4/cpu-threshold.txt) · [live-samples.txt](evidence/m1.2-m1.4/live-samples.txt) · [명령어 해설](peer-review-command-guide.md#step-4-cpu-장애-분석)

## STEP 5. Deadlock 분석 (3분)

**1. 설명할 내용**

죽지 않았는데 아무 일도 하지 않는 장애입니다. CPU와 메모리 경보에 걸리지 않으므로 **여러 증거를 겹쳐서** 판단해야 합니다.

**2. 직접 실행할 명령어**

A (게스트). 스스로 끝나지 않으므로 60초 제한이 꼭 필요합니다.

```bash
sudo /opt/agent-app/bin/run-agent.sh --approved-app-run --name peer-lock --interval 1 --max-runtime 60 \
  --set MEMORY_LIMIT=512 --set CPU_MAX_OCCUPY=30 --set MULTI_THREAD_ENABLE=true \
  -- /opt/agent-app/agent-leak-app
```

B (게스트). A에 `worker child pid=…`가 나오고 약 15초 뒤(기존 실측에서는 시작 약 9초 뒤 멈춤) 실행합니다.

```bash
pick peer-lock && {
  L=/var/log/agent-app/agent_app.log
  runlog "$D" | grep -E 'LOCK ACQUIRED|WAITING'
  ps -o pid,stat,pcpu,rss,etimes -p "$P"; wc -l < "$L"; sleep 5; ps -o pid,stat,pcpu,rss,etimes -p "$P"; wc -l < "$L"
  ps -L -o pid,tid,stat,pcpu -p "$P"
  top -H -b -n 1 -p "$P" | tail -n 4
  for t in /proc/"$P"/task/*; do printf '%s ' "${t##*/}"; sudo cat "$t/wchan"; echo; done
}
```

B (게스트). After는 STEP 1의 `MULTI_THREAD_ENABLE=false` 실행입니다.

```bash
runlog "$R" | grep -E 'MemoryWorker|CpuWorker' | tail -n 3
awk -F, 'NR>1 {print $4, $8}' "$R/worker/threads.csv" | sort | uniq -c
```

둘째 명령은 스레드(TID)마다 어디서 기다렸는지 센 것입니다.

**A에 `ended`와 `records:`가 나올 때까지 기다린 뒤** 다음 STEP으로 갑니다.

**3. 확인할 핵심 출력**

| 증거 | 교착상태 (`true`) | 정상 (`false`) |
| --- | --- | --- |
| PID | 살아 있음, `etimes`만 늘어남 | 살아 있음 |
| 로그 줄 수 | 5초 동안 그대로 | 계속 늘어남 |
| CPU / RSS | 0 / 거의 고정 | 오르내림 |
| 스레드 | 3개(주 스레드 + 작업 스레드 2) 모두 대기 | 대기하다가 다시 실행 |
| **작업 스레드**의 `wchan` (기존 실측) | 2개 모두 `futex_wait` | `do_select` |

`ps`의 `pcpu`는 시작부터의 평균이라 정확히 0.0이 아닐 수 있습니다. 주 스레드는 정상 실행에서도 `futex_wait`로 보이므로(기존 실측 147표본) 비교 대상은 **작업 스레드**입니다.

**4. 결과 해석**

```text
Worker-Thread-1 : Shared_Memory_A 보유 → Socket_Pool_B 대기
Worker-Thread-2 : Socket_Pool_B 보유 → Shared_Memory_A 대기   ⇒ 서로를 기다리는 원
```

- **관측:** PID 유지, 로그 정지, CPU 0, RSS 정체, 두 스레드의 `WAITING … BLOCKED`, 커널 대기 지점 `futex_wait`
- **추론:** 두 스레드가 락을 서로 반대 순서로 잡아 순환 대기에 빠졌습니다. 락 관계는 로그에서 읽은 것이며 바이너리 내부를 확인한 것은 아닙니다.
- **주의:** CPU·메모리가 멈췄다는 것만으로 교착상태라고 단정하지 않습니다. 할 일이 없어 쉬는 프로세스도 똑같이 보입니다. 로그의 락 관계와 스레드의 대기 지점까지 맞아야 합니다.

| 교착상태의 4대 조건 | 이 로그에서 대응하는 것 |
| --- | --- |
| 상호 배제 | 한 자원은 한 스레드만 가짐 (`LOCK ACQUIRED … Holding`) |
| 점유 대기 | 하나를 쥔 채 다른 하나를 기다림 (`WAITING for`) |
| 비선점 | 남의 자원을 빼앗지 못함 (`BLOCKED`가 풀리지 않음, 추론) |
| 순환 대기 | 1번은 2번을, 2번은 1번을 기다림 |

- **임시 회피:** `MULTI_THREAD_ENABLE=false`로 동시 실행을 끕니다. 교착상태를 고친 것이 아니라 피한 것이며, 동시에 일하는 이점을 잃습니다.
- **근본 해결:** 모든 스레드가 같은 순서로 락을 잡게 하거나, 시간 제한을 두고 실패하면 쥔 락을 놓게 합니다.

**기록 경로** · Mac:

```bash
grep -E 'LOCK ACQUIRED|WAITING' docs/evidence/m1.2-m1.4/deadlock.txt | head -n 4
sed -n '/=== Deadlock sample 1/,/=== Deadlock sample 2/p' docs/evidence/m1.2-m1.4/live-samples.txt
grep -E 'futex_wait|do_select|^(duration_ms|stop_reason|wrapper_sent)=' docs/evidence/m1.2-m1.4/deadlock.txt
sed -n '/run 20261204T121118-m13-cpu-occ30/,/run 20261204T121350/p' docs/evidence/m1.2-m1.4/cpu-threshold.txt | grep -E 'All tasks completed|,S,do_select|,S,futex_wait'
```

마지막 명령이 정상 실행(After)입니다.

**5. 미션 스토리 연결** · [6-1 왜 락을 잡을까][s6-1] · [6-2 왜 서로를 기다릴까][s6-2] · [6-3 PID가 살아 있는데 왜][s6-3] · [6-4 설정을 바꾸면 피할까][s6-4]

**대표 기록** · [통합 보고서 4절](../MISSION_REPORT.md#4-bug-deadlock): `m14-deadlock-mt-true`(worker 48536)의 락 순서, 4대 조건 대응표, true/false 비교표. 스택 추적은 확보하지 않았습니다.

**예방 제안** · 락 순서 통일, 타임아웃과 해제, 임계 구역 최소화([7-3](../MISSION_REPORT.md#7-3-deadlock--원이-만들어지지-않게-한다)).

**6. 관련 증적 및 리포트** · [Deadlock 리포트](reports/issue-3-deadlock.md) · [deadlock.txt](evidence/m1.2-m1.4/deadlock.txt) · [live-samples.txt](evidence/m1.2-m1.4/live-samples.txt) · [명령어 해설](peer-review-command-guide.md#step-5-deadlock-분석)

## STEP 6. 장애 분석 리포트와 종합 비교 (2분)

**1. 설명할 내용**

세 장애는 겉모습이 다르므로 먼저 봐야 할 값도 다릅니다. 분석 결과는 다른 사람이 같은 증거로 다시 확인할 수 있게 GitHub Issue 형식 리포트로 남겼습니다.

**2. 직접 실행할 명령어** · Mac:

```bash
ls docs/reports
grep -n '^## ' docs/reports/issue-*.md
```

세 리포트 중 하나를 열어 아래 순서로 짚습니다.

```text
현상(Description) → 증거(Evidence & Logs) → 원인(Root Cause Analysis) → 조치·검증(Workaround & Verification)
```

**3. 확인할 핵심 출력** · 리포트 3건 모두 위 네 제목과 `재현` 절이 있습니다.

| | Memory Leak / OOM | CPU Threshold | Deadlock |
| --- | --- | --- | --- |
| 증상 | 점점 커지다 갑자기 종료 | 앱 부하 경고 뒤 종료 | 살아 있지만 멈춤 |
| 결정적 증거 | RSS 증가 + `MemoryGuard` 로그 | `Threshold Violated` 로그 (OS CPU는 오르지 않음) | 로그 정지 + `BLOCKED` + `futex_wait` |
| 어떻게 끝났나 | SIGKILL, 앱 스스로 종료 | SIGTERM, 래퍼가 보내지 않음 | 스스로 끝나지 않음. 시간 제한으로 래퍼가 SIGTERM을 보냄 |
| 바꾼 환경변수 | `MEMORY_LIMIT` 128 → 200 → 256 | `CPU_MAX_OCCUPY` 80·100 → 30·10 | `MULTI_THREAD_ENABLE` true → false |
| 달라진 것 | 생존 17.5 → 23.5 → 32.7초 | 24.0–36.5초에 종료 → 150초 제한까지 생존 | 멈춤 → 계속 진행 |
| 근본 해결 | 메모리 해제 | 작업량을 스스로 조절 | 락 순서 통일 |

**4. 결과 해석**

- 세 경우 모두 환경변수 변경은 **원인을 확인하는 수단이자 임시 조치**이고, 근본 해결은 코드 수정입니다.
- 리포트에서 `관측 사실`과 `추론`을 나눠 적은 부분을 보여 줍니다. 관측은 다시 실행해 확인할 수 있고, 추론은 새 증거가 나오면 바뀔 수 있습니다.
- **대응 우선순위:** 장애 종류만으로 심각도를 정하지 않고 ① 사용자가 서비스를 쓸 수 있는가 ② 다른 곳으로 번지는가 ③ 데이터를 잃는가로 판단합니다([영향 비교표](../MISSION_REPORT.md#6-1-세-장애의-영향-비교)).
- **동시에 일어나면:** 상황 확인 → 확산 방지 → 증거 확보 → 위험이 큰 것부터 임시 조치 → 정상 확인 → 재발 방지([절차와 예시](../MISSION_REPORT.md#6-2-장애가-동시에-일어났을-때)). 피해와 복구 시간은 실측한 값이 없습니다.
- **회고 한 가지:** 처음에는 부모 PID만 관제해 누수가 보이지 않았고, worker를 따로 기록하도록 고쳤습니다([회고와 자동화 계획](../MISSION_REPORT.md#8-회고-및-자동화-계획)).
- 리포트는 저장소에 작성한 상태이며 실제 GitHub Issue로는 아직 등록하지 않았습니다.

**5. 미션 스토리 연결** · [7-1 세 장애 구별하기][s7-1] · [7-2 다시 확인할 수 있는 리포트][s7-2] · [7-3 무엇부터 관찰할까][s7-3]

**6. 관련 증적 및 리포트** · [OOM](reports/issue-1-oom-memoryguard.md) · [CPU](reports/issue-2-cpu-threshold.md) · [Deadlock](reports/issue-3-deadlock.md) · [명령어 해설](peer-review-command-guide.md#step-6-장애-분석-리포트와-종합-비교)

## STEP 7. 스케줄링 알고리즘 추론 (1분)

**1. 설명할 내용** · 보너스 과제입니다. 로그의 시각과 실행 순서만으로 앱 안의 작업 스케줄러가 어떤 방식인지 추론합니다.

**2. 직접 실행할 명령어**

B (게스트). STEP 1 실행의 로그를 다시 씁니다.

```bash
runlog "$R" | grep -E '\[Scheduler\]|\[Thread-[ABC]\]' | cut -d' ' -f2-
```

**기록 경로** · Mac:

```bash
sed -n '/=== m13-cpu-occ30/,/All tasks completed/p' docs/evidence/m1.2-m1.4/scheduler-bonus.txt | cut -d' ' -f2-
```

**3. 확인할 핵심 출력**

```text
A 20→40% Preempted → B 20→40% Preempted → C 20→40% Preempted
A 60→80% Preempted → B 60→80% Preempted → C 60→80% Preempted → A·B·C 100%
```

**4. 결과 해석**

| 방식 | 이 방식이라면 보일 모습 | 로그와 비교 |
| --- | --- | --- |
| **Round-Robin** | 같은 시간만큼 돌아가며 실행 | 약 100 ms씩 A→B→C 반복. **가장 잘 맞음** |
| FCFS | A가 100%가 된 뒤 B 시작 | A가 40%일 때 B가 시작되어 맞지 않음 |
| Priority | 중요한 작업이 먼저, 더 많이 실행 | 세 작업의 몫이 같아 근거가 없음 |

로그로 추론한 것은 **앱 안의 작업 스케줄러**입니다. CPU를 스레드에 나눠 주는 Linux 커널 스케줄러를 확인한 것이 아닙니다. 우선순위가 모두 같은 Priority 방식일 가능성은 배제하지 못합니다.

**5. 미션 스토리 연결** · [SQ-1 실행 순서 읽기][sq-1] · [SQ-2 세 방식의 시간축][sq-2] · [SQ-3 어울리는 서비스][sq-3]

**6. 관련 증적 및 리포트** · [bonus-scheduling.md](reports/bonus-scheduling.md)(장단점과 적합한 서비스) · [scheduler-bonus.txt](evidence/m1.2-m1.4/scheduler-bonus.txt) · [명령어 해설](peer-review-command-guide.md#step-7-스케줄링-알고리즘-추론)

## 마지막 정리

실시간 경로로 진행했다면 반드시 실행합니다.

B (게스트):

```bash
pgrep -af '^/opt/agent-app/agent-leak-app'; echo "pgrep 종료 코드=$?"
ss -H -ltn 'sport = :15034'; echo "ss 종료 코드=$?"
for d in "${RUNS[@]}"; do echo "$d: $(val worker_left_running "$d")"; done
```

Mac:

```bash
lsof -nP -iTCP:15034 -sTCP:LISTEN; echo "lsof 종료 코드=$?"
git status --short docs/evidence docs/reports
```

| 확인 | 기대 결과 |
| --- | --- |
| 실험·worker 프로세스 | 앱 목록이 비고 `pgrep 종료 코드=1`(찾은 것 없음), 목록이 **네 줄**이고 모두 `no`. 네 줄보다 적으면 빠진 실험은 A의 `records:` 경로에 있는 `run.txt`로 확인 |
| 포트 15034 | 목록이 비고 `ss 종료 코드=0`, `lsof 종료 코드=1`(찾은 것 없음). 다른 코드나 오류 문구가 나오면 확인하지 못한 것 |
| 증적 보존 | 게스트에 이번 `peer-*` 기록 디렉터리 4개가 있고, 저장소의 증적·리포트는 변경 없음(빈 출력) |

프로세스가 남아 있으면 임의로 종료하지 말고 PID와 `run.txt`를 먼저 확인합니다. 시연 기록은 새 실험 결과이므로 기존 증적 파일에 섞지 않습니다. 이번 시연의 임시 파일만 지우려면 B에서 `echo "$W"`가 `/tmp/b42-peer.…`인지 확인한 뒤 `sudo rm -r "$W"`를 실행합니다.

## 막혔을 때

| 증상 | 할 일 |
| --- | --- |
| `preflight failed`(65) | 바로 위의 `[ERROR]` 줄을 읽습니다. 포트 사용 중이면 이전 실행이 끝났는지 확인합니다 |
| `refusing to start …`(66) | 승인 옵션이나 바이너리 해시를 확인합니다. 우회하지 않습니다 |
| `pick`이 `중단`을 출력함 | A에 `worker child pid=…`가 나온 뒤 `pick 이름`을 다시 실행합니다. 앱이 이미 끝났거나 시작하지 못한 것이면 그 STEP은 기록 경로로 바꿉니다 |
| `pick: command not found`, `R`이 비어 있음 | STEP 0의 함수를 다시 입력합니다. `R`에는 STEP 1에서 A가 출력한 `records:` 경로를 넣습니다(`R=/var/lib/…`) |
| 예상과 다른 결과 | 나온 값을 그대로 말하고 기록 경로의 기존 실측과 비교합니다 |
| Mac에 `*:15034`가 보임 | A에서 즉시 `Ctrl-C`, 기록 경로로 전환, Owner에게 알림 |

[s1-1]: https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=1-1
[s1-2]: https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=1-2
[s2-1]: https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=2-1
[s2-2]: https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=2-2
[s3-1]: https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=3-1
[s3-2]: https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=3-2
[s3-3]: https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=3-3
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
[s7-3]: https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=7-3
[sq-1]: https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=SQ-1
[sq-2]: https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=SQ-2
[sq-3]: https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=SQ-3
