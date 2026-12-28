# B4-2 동료평가 시연 안내서

> 공식 동료평가 문항은 미확보입니다. 아래 요구사항과 상태는 [공식 요구사항 체크리스트](peer-review-checklist.md)를 따릅니다. 명령의 뜻과 상세 검증은 [명령어 학습 안내서](peer-review-command-guide.md), 전체 재실습은 [재실습 가이드](hands-on-guide.md), 비교와 예방 제안은 [통합 보고서](../MISSION_REPORT.md)를 참고합니다.

목표는 약 15분(설계 목표, 실측 시간 미확인)입니다. 실시간은 정상 1회·장애 3회만 실행하고 전후 비교는 기존 기록을 활용합니다. 기록 학습은 보존 증적을 읽으며 진행합니다. 실시간에서 나온 PID·수치·시각은 기존 실측과 별도로 설명합니다.

| 학습 경로 | 환경과 사용 조건 |
| --- | --- |
| 기록 학습 | Windows Git Bash 또는 Mac 터미널의 저장소 루트. 앱 실행 없이 `기록` 명령만 사용 |
| 실시간 시연 | Mac + OrbStack `b4-2-lab`. 아래 조건 세 가지 모두 충족 |

기록(앱 실행 없음) 명령은 저장소 루트에서 실행합니다. Windows에서는 PowerShell 대신 Git Bash를 사용합니다. `orbctl` · `lsof` · 게스트 명령은 Windows에서 실행하지 않습니다.

## 시연 준비 및 안전

실시간 경로를 선택했다면 Mac의 일반 터미널에서 이 저장소를 열고, 코디세이에서 받은 제공 ZIP을 `~/Downloads/`에 둡니다. 처음 준비할 때 필요한 키는 화면에서 값을 입력합니다. 저장소 루트에서 다음 한 명령을 실행합니다.

**Mac**

```bash
bash scripts/prepare-demo.sh --bootstrap
```

LAN 노출 설정 변경, OrbStack 재시작, 포트 전달 확인이 필요한 경우 각각 승인을 묻습니다. 이미 준비된 환경이라면 포트 확인만 묻습니다. `[STOP]`이면 출력된 해결 명령을 확인하고 재실행합니다.

실시간 경로는 다음 세 조건을 모두 충족한 경우에 사용합니다.

1. [README Quick Start](../README.md#0-quick-start--환경-준비-및-시연-시작)의 `--bootstrap`이 `[DONE] 시연 준비 완료`로 종료됩니다.
2. [재실습 가이드 §0-1](hands-on-guide.md#0-1-앱을-띄우기-전에-가짜-리스너로-전달-경로-확인-필수)의 포트 전달 확인과 정리를 통과합니다. bootstrap은 Owner 승인 후 이 절차를 자동으로 수행합니다. 앱은 게스트 `0.0.0.0:15034`에 바인딩하므로 OrbStack의 LAN 노출을 막습니다([실측 기록](evidence/m1.2-m1.4/port-exposure.txt)).
3. Owner가 이번 제공 앱 실행을 승인해야 합니다. `[DONE]`은 환경 점검 결과이며 별도의 실행 승인이 필요합니다. 하나라도 충족하지 않으면 기록 경로로 진행합니다.

### 세 터미널 열기

Mac의 터미널 앱에서 창 또는 탭을 세 개 엽니다(새 창 ⌘N, 새 탭 ⌘T). 첫 창은 저장소 루트에 둡니다. bootstrap이 마지막에 PATH export 명령을 출력했다면 현재 Mac 창과 새 Mac 터미널 두 곳에 각각 먼저 입력합니다. 두 번째 창에서 다음 명령을 실행하면 터미널 A가 됩니다.

**Mac**

```bash
orbctl run -m b4-2-lab bash
```

세 번째 창에서도 다음 명령을 실행하여 터미널 B를 만듭니다.

**Mac**

```bash
orbctl run -m b4-2-lab bash
```

| 터미널 | 프롬프트와 확인 방법 | 역할 |
| --- | --- | --- |
| Mac | Mac 호스트 이름과 보통 `%` 프롬프트. 저장소 루트 | 설정·Mac 포트 확인, 기록 읽기 |
| 터미널 A | 게스트 프롬프트(보통 `사용자@b4-2-lab:~$`), `hostname`은 `b4-2-lab` | 앱 실행과 종료 |
| 터미널 B | A와 같은 게스트 프롬프트, `hostname`은 `b4-2-lab` | 관제·로그·프로세스 확인 |

창 A와 B는 프롬프트가 같으므로 창 제목이나 탭 순서로 구별합니다. `exit`으로 게스트를 나오면 다시 Mac 프롬프트입니다. 기록 경로에서는 저장소 루트의 **기록(앱 실행 없음)** 명령만 사용하며 세 터미널을 열 필요가 없습니다.

| 구성 요소 | 역할 |
| --- | --- |
| Agent | 제공 프로그램 `agent-leak-app`. 장애 관찰 대상 |
| Watch | 직접 개발한 관제 도구 `monitor.sh watch`. Linux에서 자원 사용을 연속 관측 |
| Wrapper | 실험 보조 도구 `run-agent.sh`·`supervise.py`. 실행 조건·기록·시간 제한 관리 |
| Linux | 운영체제. 격리된 `b4-2-lab`에서 프로세스와 스레드 실행·관리 |

### 진행 순서

| STEP | 실행 위치 | 할 일 |
| --- | --- | --- |
| 0 | Mac, B | 실행 환경 확인, 공통 함수 입력 |
| 1 | A → B → Mac → B | 정상 실행, Worker PID 확인, 포트 재확인, 프로세스 구조 관찰 |
| 2 | B, A | 정상 실행 중 관제, A의 종료 확인 |
| 3 | B → A → B | 메모리 누수 실행·종료, 기존 한도별 기록 비교 |
| 4 | A → B | CPU 장애 실행·종료, 정상 실행 기록과 비교 |
| 5 | A → B | Deadlock 실행·관찰, 정상 실행 기록과 비교 |
| 6 | 기록 | 기술 보고서와 기존 증거 비교 |
| 7 | B 또는 기록 | 보너스 스케줄링 로그 확인 |
| 마지막 정리 | B, Mac | 앱·Worker·포트·기록 상태 확인 |

B에 STEP 0의 공통 셸 함수를 복사합니다. B를 새로 열면 다시 입력합니다. `pick`이 중단을 출력하면 PID·실행 시각을 확인하고 재시도하며 이미 종료된 실행은 기록 경로로 전환합니다. `R`은 정상 비교 실행의 기록 위치입니다. 각 실행의 A 출력에서 records 경로를 보존합니다. `pick`이 출력한 경로가 A의 `started … ->` 뒤 경로와 일치하는지 확인합니다.

실행 중 포트의 외부 노출이나 lsof 오류가 확인되면 A에서 즉시 Ctrl-C로 종료하고 기록 경로로 전환하여 Owner에게 알립니다. `--max-runtime`은 정상 120초·메모리/CPU 90초·교착 60초를 유지합니다. 기존 실측의 150초 제한과 이번 시연의 120초 제한을 구별합니다.

<a id="step-0"></a>
<a id="step-0-linux-실습-환경-준비-1분"></a>
## STEP 0. Linux 실행 환경

### 1. 미션 요구사항

제공 `agent-leak-app` 실행에 필요한 일반 사용자·환경변수·키·포트·로그 조건을 충족한다. (PASS)

### 2. 이번 단계의 실험 목적

격리된 Linux 게스트를 사용하는 이유는 장애의 영향을 실습 환경에 한정하기 위해서입니다. 앱을 실행하기 전에 필요한 계정과 파일, 포트가 준비됐는지 확인하겠습니다.

### 3. 실행할 명령어

Mac에서 Machine과 LAN 설정을 먼저 확인하고, B에서 환경 확인 명령을 실행합니다.

**Mac**
```bash
orbctl list
orbctl config show | grep -E 'machines\.(expose_ports_to_lan|forward_ports)'
```
Machine이 running이고 LAN 노출이 false이면 다음으로 넘어갑니다.

**터미널 B**
```bash
hostname; . /etc/os-release; echo "$PRETTY_NAME"; uname -m
id agent-runner
sudo /opt/agent-app/bin/check-env.sh --as agent-runner \
  --set MEMORY_LIMIT=512 --set CPU_MAX_OCCUPY=30 --set MULTI_THREAD_ENABLE=false
```

실시간인 경우 B에 아래 공통 셸 함수 블록을 한 번 그대로 붙여 넣습니다. 함수는 이번 실행의 PID와 기록을 선택하는 데 사용합니다. 기록 경로에서는 입력할 필요가 없습니다.

**터미널 B**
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
```

**기록 경로로 진행할 때**

**기록(앱 실행 없음)**
```bash
grep -E 'RESULT|KEY|PORT|Checking|Verifying' docs/evidence/m1.2-m1.4/first-run.txt
```

### 4. 확인할 결과

기존 Ubuntu 24.04 실측에서 보존된 실행 14회가 부팅 점검을 통과했습니다. 실시간에서는 `b4-2-lab` running, LAN 노출 false, agent-runner에 sudo 그룹 없음, 키 존재, 포트 비어 있음, `[RESULT] OK errors=0`을 확인합니다.

기존 출력 예시 ([first-run.txt](evidence/m1.2-m1.4/first-run.txt))

**기록(앱 실행 없음)**

```text
[RESULT] OK errors=0 warnings=0
```

**다음으로:** 실시간에서는 오류가 없을 때만 STEP 1로 넘어갑니다.

### 5. 결과가 의미하는 것

실행 조건을 충족한 것을 확인한 뒤 앱의 부팅 점검으로 키 유효성을 확인합니다. 포트 노출을 확인하지 못하거나 실행 승인이 없으면 기록으로 시연합니다.

### 6. 관련 미션 스토리

[1 시스템 장애 분석](https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=1) · [2 실습 환경과 프로그램](https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=2) · [3 환경변수를 이용한 장애 재현](https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=3)

<a id="step-1"></a>
<a id="step-1-애플리케이션과-프로세스-구조-1분"></a>
## STEP 1. 프로그램별 역할

### 1. 미션 요구사항

실행 조건 확인(요구사항 1 연계).

### 2. 이번 단계의 실험 목적

제공 Agent를 실행하는 도구는 직접 만든 Wrapper입니다. 실제 일을 하는 Worker의 자원 사용은 Watch가 Linux의 /proc에서 읽어 남깁니다. 부모와 자식의 PID를 구별해 관찰하겠습니다.

### 3. 실행할 명령어

Owner 실행 승인과 STEP 0 확인 뒤 시작합니다. STEP 1과 STEP 2의 실시간 관찰은 한 번 실행한 앱의 120초 안에 끝내야 합니다. A에서 실행하기 전에 B에 붙여 넣을 STEP 1·2의 명령을 미리 확인합니다.

**터미널 A**
```bash
sudo /opt/agent-app/bin/run-agent.sh --approved-app-run --name peer-run --interval 1 --max-runtime 120 \
  --set MEMORY_LIMIT=512 --set CPU_MAX_OCCUPY=30 --set MULTI_THREAD_ENABLE=false \
  -- /opt/agent-app/agent-leak-app
```
A에 `worker child pid=`가 나오면 B에서 실행합니다. `pick`이 실패하면 이후 명령은 실행하지 말고 위 준비 안내대로 재시도합니다.

**터미널 B**
```bash
pick peer-run && R=$D
sudo ss -H -ltnp 'sport = :15034'
```
B의 `ss` 출력이 비어 있다면 앱이 아직 포트를 여는 중일 수 있습니다. 1~2초 뒤 `ss` 명령만 다시 실행합니다. 게스트 LISTEN을 확인하면 Mac에서 즉시 실행합니다.

**Mac**
```bash
lsof -nP -iTCP:15034 -sTCP:LISTEN; echo "lsof 종료 코드=$?"
```
127.0.0.1:15034 또는 [::1]:15034 외 주소가 보이거나 lsof 오류가 나면 A에서 즉시 Ctrl-C로 중단하고 기록으로 전환합니다. 목록 없이 종료 코드 1이면 진행할 수 있습니다.
`pick`으로 나온 경로가 A의 기록 경로와 일치하고 Mac 포트 판정이 통과하면 진행합니다.

**터미널 B**
```bash
PP=$(val pid "$D")
ps -o pid,ppid,user,ni,nlwp,rss,stat,args -p "$PP,$P"
sudo grep -E '^\[[1-6]/6\]' "$D/app.stdout.log"
```

**기록 경로로 진행할 때**

**기록(앱 실행 없음)**
```bash
grep -E '^(run_user|approved_app_run|pid|worker_pid)=' docs/evidence/m1.2-m1.4/first-run.txt
```

### 4. 확인할 결과

부모와 Worker의 PID·PPID 관계, 실행 사용자, 부팅 점검 여섯 단계 `[OK]`를 확인합니다.

터미널 A의 기존 정상 실행 출력 예시 ([재실습 가이드 §2-2](hands-on-guide.md#2-2-실행-정상-조건-40초-뒤-자동-종료), `m12-port-check`, 512/30/false, 20초 상한). 가운데 Worker 발견 줄은 가이드에 기록된 출력 모양입니다.

**터미널 A**

```text
[run-agent] 2026-12-04T12:19:36.112+0900 started pid=50063 as agent-runner -> /var/lib/agent-lab/experiments/20261204T121936-m12-port-check
worker child pid=… found; watching it too -> worker/
[run-agent] 2026-12-04T12:19:57.132+0900 ended pid=50063 signal=TERM status=143 stop=max_runtime duration_ms=20024 observation=complete worker=50076 worker_observation=complete
```

이번 시연은 120초 제한입니다. PID와 시각은 실행마다 다릅니다. `started` 뒤 경로는 이번 실험 기록, `worker child pid=… found`는 B의 관찰 시작 신호, `ended`는 종료 확인 신호입니다. 이후 STEP에서 A의 `ended`가 나오면 위와 같은 종료 줄을 확인합니다.

기존 누수 실행 출력 예시 ([first-run.txt](evidence/m1.2-m1.4/first-run.txt)). 이번 정상 실행의 PID와 구별해 읽습니다.

**기록(앱 실행 없음)**

```text
run_user=agent-runner
pid=42483
worker_pid=42496
```

**다음으로:** 부팅 점검이 통과하고 Worker가 살아 있으면 A가 종료되기 전에 바로 STEP 2로 이동합니다.

### 5. 결과가 의미하는 것

첫 누수 실행에서 부모만 관찰했을 때는 메모리 증가가 보이지 않았습니다. Worker PID를 기록해 실제 작업을 관찰하며, 정상 실행 경로 R은 이후 비교에서 재사용합니다. [상세 명령과 검증](peer-review-command-guide.md#step-1)

### 6. 관련 미션 스토리

[2 실습 환경과 프로그램](https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=2) · [3 환경변수를 이용한 장애 재현](https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=3) · [4 프로세스와 관찰 대상](https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=4)

<a id="step-2"></a>
<a id="step-2-시스템-관제-1분"></a>
## STEP 2. 관제 도구

### 1. 미션 요구사항

관제 증거 수집(요구사항 2·4·6 연계).

### 2. 이번 단계의 실험 목적

B4-1의 health는 한 시점에서 서버 상태를 판정합니다. B4-2의 watch는 Worker의 자원 사용을 1초마다 기록하므로 짧은 변화도 살필 수 있습니다.

### 3. 실행할 명령어

STEP 1 앱이 실행 중이고 Worker PID가 확인되면 B에서 실행합니다.

**터미널 B**
```bash
W=$(mktemp -d /tmp/b42-peer.XXXXXX) &&
sudo env MONITOR_LOG_FILE="$W/health.log" /opt/agent-app/bin/monitor.sh health; echo "exit=$?"

sudo /opt/agent-app/bin/monitor.sh watch --pid "$P" --interval 1 --duration 5 --out "${W:?}/watch"
tail -n 5 "$R/worker/proc.csv" | cut -d, -f1,6,7,8,10,12
```

**기록 경로로 진행할 때**

**기록(앱 실행 없음)**
```bash
grep -n -A 12 'worker proc.csv' docs/evidence/m1.2-m1.4/oom-memoryguard.txt | head -n 14
```

### 4. 확인할 결과

health에서 `OK PROCESS`, `OK PORT`, `HEALTHY exit=0`을 예상하며 UFW 미구성 경고는 종료 코드를 바꾸지 않습니다. Watch는 1초 CSV 표본을 남깁니다.

기존 128 실측의 Watch 표본 예시 ([oom-memoryguard.txt](evidence/m1.2-m1.4/oom-memoryguard.txt))

**기록(앱 실행 없음)**

```text
12:09:10.868,1.00,S,0.00,0.33,18348,28676,1,1,0,yes
12:09:11.867,2.00,S,4.00,0.84,43952,54280,1,2,0,yes
```

해당 기록에서 RSS는 18,348 → 43,952 KiB로 증가했습니다. health의 실제 제공 앱 판정은 미확인입니다.

**다음으로:** watch 기록을 확인하고 A의 종료 줄까지 기다린 뒤 STEP 3으로 넘어갑니다.

### 5. 결과가 의미하는 것

합성 시험에서 관제 도구의 동작을 확인했습니다(145/145, 조건부 5개 제외). 제공 앱 실행 중 health 판정은 아직 확인하지 못했습니다. A에서 ended를 기다리거나 Ctrl-C로 종료한 뒤 다음 실험을 진행합니다. [상세 명령과 검증](peer-review-command-guide.md#step-2)

### 6. 관련 미션 스토리

[2 실습 환경과 프로그램](https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=2) · [3 환경변수를 이용한 장애 재현](https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=3) · [4 프로세스와 관찰 대상](https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=4)

<a id="step-3"></a>
<a id="step-3-memory-leak-및-oom-분석-3분"></a>
## STEP 3. 메모리 장애

### 1. 미션 요구사항

- OOM 케이스에서 `monitor.sh`로 메모리 상승을 관찰하고 MemoryGuard 강제 종료 로그를 식별한다. (PASS)
- `MEMORY_LIMIT` 변경 전후를 최소 2회 실행해 생존 시간 차이를 기록한다. (PASS)

### 2. 이번 단계의 실험 목적

메모리가 해제되지 않고 누적되면 다른 프로그램이 사용할 수 있는 공간이 줄어듭니다. Worker의 메모리 기록이 증가한 뒤 앱 보호 로그가 남는지 보겠습니다. 한도를 바꿔 종료 시간도 비교합니다. 실시간에서 커널 로그 전후 비교는 [상세 검증 명령](peer-review-command-guide.md#step-3)을 참고합니다.

### 3. 실행할 명령어

STEP 2의 A 종료를 확인한 다음, 새 앱 실행 전에 B에서 기록합니다.

**터미널 B**
```bash
grep oom_kill /proc/vmstat
```
앞 단계 종료와 이번 실험의 실행 승인을 확인합니다. 90초 제한입니다.

**터미널 A**
```bash
sudo /opt/agent-app/bin/run-agent.sh --approved-app-run --name peer-oom --interval 1 --max-runtime 90 \
  --set MEMORY_LIMIT=128 --set CPU_MAX_OCCUPY=80 --set MULTI_THREAD_ENABLE=false \
  -- /opt/agent-app/agent-leak-app
```
A에 `worker child pid=`가 나오면 B에서 실행합니다.

**터미널 B**
```bash
pick peer-oom &&
while ps -o etimes=,rss= -p "$P"; do sleep 2; done
```
A에 `ended`가 나오고 관측이 끝나면 B에서 실행합니다.

**터미널 B**
```bash
runlog "$D" | grep -E 'MemoryWorker|MemoryGuard'
grep -E '^(worker_pid|duration_ms|exit_kind|signal|wrapper_sent|stop_reason)=' "$D/run.txt"
grep oom_kill /proc/vmstat
```

**기록 경로로 진행할 때**

**기록(앱 실행 없음)**
```bash
sed -n '/run 20261204T120548-m12-oom-limit256/,/run 20261204T120952/p' docs/evidence/m1.2-m1.4/oom-memoryguard.txt | grep -E 'MemoryWorker|MemoryGuard|^(worker_pid|signal|wrapper_sent|duration_ms)='
grep -A 8 '=== m12-oom-limit' docs/evidence/m1.2-m1.4/wrapper-and-kernel-checks.txt | grep -E '===|oom_kill|dmesg'
grep -E '^(env_MEMORY_LIMIT|duration_ms|signal|wrapper_sent)=' docs/evidence/m1.2-m1.4/oom-memoryguard.txt
```

### 4. 확인할 결과

한도 128·200·256에서 생존 시간 17,467·23,480·32,709ms, Worker RSS 표본 최대 146,368·197,684·274,464 KiB였습니다. MemoryGuard 자체 종료 메시지, 부모 signal=KILL, wrapper_sent=none, oom_kill 0→0을 관찰했습니다.

기존 128 실측 출력 예시 ([oom-memoryguard.txt](evidence/m1.2-m1.4/oom-memoryguard.txt))

**기록(앱 실행 없음)**

```text
duration_ms=17467
Self-terminating process 44521 to prevent system instability.
```

**다음으로:** A 종료 후 커널 횟수까지 비교한 다음 STEP 4로 넘어갑니다.

### 5. 결과가 의미하는 것

커널 OOM 종료 횟수가 그대로이고 앱 로그가 Worker의 자체 종료를 알렸으므로 앱의 보호 종료로 판단합니다. Heap·MemoryGuard의 계산 방식과 Worker 종료 신호는 모릅니다. 128·200·256에서는 한도가 늘수록 종료가 늦어졌지만 300·512(80/false)는 CPU 시나리오로 바뀌었습니다. 256~300 사이는 시험하지 않았고 메모리 해제라는 근본 해결도 제공 앱에서 시험하지 않았습니다. [상세 명령과 검증](peer-review-command-guide.md#step-3)

### 6. 관련 미션 스토리

[5 메모리 누수](https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=5) · [6 메모리 보호와 종료](https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=6)

<a id="step-4"></a>
<a id="step-4-cpu-장애-분석-3분"></a>
## STEP 4. CPU 장애

### 1. 미션 요구사항

- CPU 케이스에서 특정 프로세스 CPU 급상승을 관제 도구로 확인하고 Watchdog 종료 로그를 식별한다. (PARTIAL)
- `CPU_MAX_OCCUPY` 변경 전후를 비교한다. (PASS)

### 2. 이번 단계의 실험 목적

CPU를 오래 사용하는 작업이 있으면 다른 작업은 차례를 기다릴 수 있습니다. 이 실습에서는 앱이 기록한 내부 부하와 OS가 측정한 Worker CPU를 비교합니다. 한도를 낮춘 실행에서는 앱 부하가 어떻게 변했는지 확인하겠습니다.

### 3. 실행할 명령어

앞 단계 종료와 이번 실험의 실행 승인을 확인합니다. 90초 제한입니다.

**터미널 A**
```bash
sudo /opt/agent-app/bin/run-agent.sh --approved-app-run --name peer-cpu --interval 1 --max-runtime 90 \
  --set MEMORY_LIMIT=512 --set CPU_MAX_OCCUPY=80 --set MULTI_THREAD_ENABLE=false \
  -- /opt/agent-app/agent-leak-app
```
A에 `worker child pid=`가 나오면 B에서 실행합니다.

**터미널 B**
```bash
pick peer-cpu &&
top -b -d 3 -n 8 -p "$P" | grep --line-buffered 'agent-l'
```
A에 `ended`가 나오고 관측이 끝나면 B에서 실행합니다.

**터미널 B**
```bash
runlog "$D" | grep CpuWorker
awk -F, 'NR>1 && $7+0>p {p=$7+0} NR>1 && $8+0>s {s=$8+0} END {print "proc_cpu_pct max=" p+0, "sys_cpu_pct max=" s+0}' "$D/worker/proc.csv"
grep -E '^(duration_ms|signal|wrapper_sent|stop_reason|ru_utime_s)=' "$D/run.txt"
```
STEP 1에서 보존한 정상 기록 R을 사용해 한도 30과 비교합니다.

**터미널 B**
```bash
runlog "$R" | grep -E 'Peak reached|Cooldown complete|Threshold'
```
기존 기록에서 한도 100과 30을 비교합니다.

**기록 경로로 진행할 때**

**기록(앱 실행 없음)**
```bash
sed -n '/run 20261204T121028-m13-cpu-occ100/,/worker threads.csv/p' docs/evidence/m1.2-m1.4/cpu-threshold.txt | grep -E 'CpuWorker|^(signal|wrapper_sent|duration_ms|ru_utime_s)='
sed -n '/run 20261204T121028-m13-cpu-occ100/,/worker threads.csv/p' docs/evidence/m1.2-m1.4/cpu-threshold.txt | grep -E '^12:10:[0-9.]+,' | cut -d, -f1,4,5
sed -n '/run 20261204T121118-m13-cpu-occ30/,/run 20261204T121350/p' docs/evidence/m1.2-m1.4/cpu-threshold.txt | grep -E 'Peak reached|Cooldown complete|^(stop_reason|duration_ms|wrapper_sent)='
```

### 4. 확인할 결과

한도 100에서 앱 Load 50.61% 위반, 부모 24.046초 종료(signal=TERM, wrapper_sent=none), Worker CPU 최대 4.01%를 기록했습니다. 80·100에서 모두 50% 근처에 위반했고 30·10에서는 150초 제한까지 끝나지 않았습니다.

기존 한도 100 출력 예시 ([cpu-threshold.txt](evidence/m1.2-m1.4/cpu-threshold.txt))

**기록(앱 실행 없음)**

```text
CPU Threshold Violated! (50.61000000000001%).
duration_ms=24046
```

**다음으로:** 이번 OS CPU 표본과 별도로 읽고 A 종료 후 STEP 5로 넘어갑니다.

### 5. 결과가 의미하는 것

앱의 부하 위반 직후 종료한 기록으로 자체 보호 동작을 추론했습니다. 위반 기준은 설정 한도와 따로 있는 것으로 보입니다. OS CPU 급상승은 관측하지 못했고 Watchdog이라는 이름과 앱 지표 계산 방식, 정확한 종료 주체는 확인하지 못했습니다. 한도를 낮춘 것은 임시 조치이며 150초 이후 동작과 근본 해결은 확인하지 못했습니다. [상세 명령과 검증](peer-review-command-guide.md#step-4)

### 6. 관련 미션 스토리

[7 CPU 사용률](https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=7) · [8 CPU 장애와 보호 기능](https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=8)

<a id="step-5"></a>
<a id="step-5-deadlock-분석-3분"></a>
## STEP 5. Deadlock

### 1. 미션 요구사항

- Deadlock 케이스에서 PID 존재, CPU/MEM 정체, 로그 멈춤을 증명하고 스레드/락 대기를 논리적으로 추론한다. (PASS)
- `MULTI_THREAD_ENABLE` 변경으로 deadlock 재현/회피 결과를 비교한다. (PASS)

### 2. 이번 단계의 실험 목적

공유 자원을 하나씩 쥔 작업들이 상대 자원을 기다리면 순환 대기가 생길 수 있습니다. 로그의 락 관계와 실제 작업 스레드가 기다리는 지점을 함께 확인하겠습니다. 설정을 바꾼 기록과 비교해 교착을 피할 수 있었는지 살펴봅니다.

### 3. 실행할 명령어

이전 실행 종료와 이번 실험의 실행 승인을 확인합니다. 60초 제한입니다.

**터미널 A**
```bash
sudo /opt/agent-app/bin/run-agent.sh --approved-app-run --name peer-lock --interval 1 --max-runtime 60 \
  --set MEMORY_LIMIT=512 --set CPU_MAX_OCCUPY=30 --set MULTI_THREAD_ENABLE=true \
  -- /opt/agent-app/agent-leak-app
```
A에 `worker child pid=`가 나온 뒤 약 15초 기다리고 B에서 실행합니다.

**터미널 B**
```bash
pick peer-lock && {
  L=/var/log/agent-app/agent_app.log
  runlog "$D" | grep -E 'LOCK ACQUIRED|WAITING'
  ps -o pid,stat,pcpu,rss,etimes -p "$P"; wc -l < "$L"; sleep 5; ps -o pid,stat,pcpu,rss,etimes -p "$P"; wc -l < "$L"
  ps -L -o pid,tid,stat,pcpu -p "$P"
  for t in /proc/"$P"/task/*; do printf '%s ' "${t##*/}"; sudo cat "$t/wchan"; echo; done
}
```
STEP 1에서 보존한 false 설정 기록을 비교합니다.

**터미널 B**
```bash
runlog "$R" | grep -E 'MemoryWorker|CpuWorker' | tail -n 3
```
기존 true/false 기록을 비교합니다.

**기록 경로로 진행할 때**

**기록(앱 실행 없음)**
```bash
grep -E 'LOCK ACQUIRED|WAITING' docs/evidence/m1.2-m1.4/deadlock.txt | head -n 4
sed -n '/=== Deadlock sample 1/,/=== Deadlock sample 2/p' docs/evidence/m1.2-m1.4/live-samples.txt
grep -E 'futex_wait|do_select|^(duration_ms|stop_reason|wrapper_sent)=' docs/evidence/m1.2-m1.4/deadlock.txt
sed -n '/run 20261204T121118-m13-cpu-occ30/,/run 20261204T121350/p' docs/evidence/m1.2-m1.4/cpu-threshold.txt | grep -E 'All tasks completed|,S,do_select|,S,futex_wait'
```

### 4. 확인할 결과

기존 true 90초 제한 실행에서 락 보유 및 대기 로그, 마지막 로그 9.192초, Worker 관찰 89.220초, CPU 0·RSS 정체, 두 작업 TID futex_wait를 관찰했습니다. false에도 스레드 3개가 있고 작업 로그가 진행되며 do_select가 나타났습니다.

기존 출력 예시 ([deadlock.txt](evidence/m1.2-m1.4/deadlock.txt))

**기록(앱 실행 없음)**

```text
LOCK ACQUIRED: [Shared_Memory_A]. (Holding...)
WAITING for [Socket_Pool_B]... (Status: BLOCKED)
```

**다음으로:** A 종료 후 기록을 재확인하고 STEP 6으로 넘어갑니다.

### 5. 결과가 의미하는 것

락 순서와 작업 스레드의 대기 및 로그 정지를 함께 보고 순환 대기를 추론했습니다. 주 스레드 futex_wait는 정상에도 있으므로 근거에서 제외하며 스택 추적은 확보하지 못했습니다. false는 임시 회피이고 같은 순서의 락 획득·타임아웃과 해제는 근본 해결 제안입니다. A의 ended 및 records를 확인하고 진행합니다. [상세 명령과 검증](peer-review-command-guide.md#step-5)

### 6. 관련 미션 스토리

[9 스레드와 공유 자원](https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=9) · [10 교착상태의 발생](https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=10) · [11 교착상태 진단과 회피](https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=11)

<a id="step-6"></a>
<a id="step-6-장애-분석-리포트와-종합-비교-2분"></a>
## STEP 6. 기술 보고서

### 1. 미션 요구사항

- 각 케이스 리포트에 Description, Evidence & Logs, Root Cause Analysis, Workaround & Verification을 포함한다. (작성·검토 대기)
- OOM/CPU/Deadlock 각각의 필수 증거 자료를 첨부한다. (작성·검토 대기)

### 2. 이번 단계의 실험 목적

세 장애에서 무엇을 관찰했고 무엇을 추론했는지 증거를 들어 설명하겠습니다. 육하원칙으로 리포트 전체를 점검하고 실행 조건과 재현 경로, 조치 전후를 기록합니다. 동료가 같은 기록으로 판단할 수 있어야 합니다.

### 3. 실행할 명령어

두 학습 경로 모두 저장소 루트에서 기존 보고서의 절을 확인합니다.

**기록 경로로 진행할 때**

**기록(앱 실행 없음)**
```bash
grep -n '^## ' docs/reports/issue-*.md
```

### 4. 확인할 결과

[OOM](reports/issue-1-oom-memoryguard.md), [CPU](reports/issue-2-cpu-threshold.md), [Deadlock](reports/issue-3-deadlock.md)의 현상·증거·원인·조치 및 검증 절과 STEP 3~5의 증거를 확인합니다.

기존 문서에서 확인할 절의 예시 ([OOM 리포트](reports/issue-1-oom-memoryguard.md))

**기록(앱 실행 없음)**

```text
8:## Description
21:## Evidence & Logs
```

**다음으로:** 세 문서와 증적을 비교한 다음 STEP 7로 넘어갑니다.

### 5. 결과가 의미하는 것

각 장애의 증거를 비교해 임시 조치의 결과를 설명하고 근본 해결 방향을 제안합니다. 제공 앱에서 근본 해결을 시험하지 않았고, 실제 Issue 등록과 제출도 아직 진행하지 않았습니다.

### 6. 관련 미션 스토리

[12 세 가지 장애 종합 정리](https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=12)

<a id="step-7"></a>
<a id="step-7-스케줄링-알고리즘-추론-1분"></a>
## STEP 7. 스케줄링 추론

### 1. 미션 요구사항

보너스 요구사항(필수와 별개)

로그 타임스탬프와 실행 순서를 분석해 Round-Robin/FCFS/Priority 중 스케줄링 알고리즘을 추론하고 장단점 및 적합 서비스 유형을 정리한다. (작성)

### 2. 이번 단계의 실험 목적

앱 안의 작업들이 어떤 순서로 실행되고 언제 교체되는지 읽습니다. 그 순서를 세 가지 스케줄링 방식과 비교해 어떤 방식과 맞는지 설명하겠습니다.

### 3. 실행할 명령어

STEP 1에서 보존한 R 기록을 사용합니다.

**터미널 B**
```bash
runlog "$R" | grep -E '\[Scheduler\]|\[Thread-[ABC]\]' | cut -d' ' -f2-
```

**기록 경로로 진행할 때**

**기록(앱 실행 없음)**
```bash
sed -n '/=== m13-cpu-occ30/,/All tasks completed/p' docs/evidence/m1.2-m1.4/scheduler-bonus.txt | cut -d' ' -f2-
```

### 4. 확인할 결과

A→B→C가 약 100ms씩 번갈아 진행하고 40%·80%에서 Preempted, Resumed 후 100% 완료했습니다.

기존 출력 예시 ([scheduler-bonus.txt](evidence/m1.2-m1.4/scheduler-bonus.txt))

**기록(앱 실행 없음)**

```text
12:11:21,206 [INFO] [Thread-A] Preempted. Progress saved at (40%)
```

**다음으로:** 이후 B와 C가 실행되고 정상 작업이 끝난 기록을 확인한 뒤 마지막 정리로 넘어갑니다.

### 5. 결과가 의미하는 것

교대 실행 순서로부터 Round-Robin이 가장 잘 맞는다고 추론했습니다. 동일 우선순위 Priority 방식일 가능성은 남아 있으며 Linux 커널의 스케줄링 방식은 확인하지 못했습니다. [장단점과 적합 서비스](reports/bonus-scheduling.md)를 설명합니다.

### 6. 관련 미션 스토리

[SQ-1 실행 순서 읽기](https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=SQ-1) · [SQ-2 세 방식의 시간축](https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=SQ-2) · [SQ-3 어울리는 서비스](https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=SQ-3)

<a id="마지막-정리"></a>
## 마지막 정리 (실시간 필수)

실시간 경로로 진행했다면 B(게스트)에서 반드시 실행합니다.
**터미널 B**
```bash
pgrep -af '^/opt/agent-app/agent-leak-app'; echo "pgrep 종료 코드=$?"
ss -H -ltn 'sport = :15034'; echo "ss 종료 코드=$?"
for d in "${RUNS[@]}"; do echo "$d: $(val worker_left_running "$d")"; done
```

**Mac**
```bash
lsof -nP -iTCP:15034 -sTCP:LISTEN; echo "lsof 종료 코드=$?"
git status --short docs/evidence docs/reports
```

- 실험·Worker: 앱 목록이 비고 `pgrep 종료 코드=1`(찾은 것 없음), 결과가 **네 줄**이고 모두 `no`여야 합니다. 네 줄보다 적으면 빠진 실험은 A의 `records:` 경로의 `run.txt`로 확인합니다.
- 포트: 목록이 비고 `ss 종료 코드=0`, `lsof 종료 코드=1`(찾은 것 없음)이어야 합니다. 다른 코드나 오류 문구가 나오면 확인하지 못한 것입니다.
- 증적: 게스트에 이번 `peer-*` 디렉터리 4개가 있고 저장소 증적·리포트 상태 출력은 비어 있어야 합니다.

프로세스가 남아 있으면 임의로 종료하지 말고 PID와 `run.txt`를 먼저 확인합니다. 시연 기록은 새 실험 결과이므로 기존 증적 파일에 섞지 않습니다. 이번 시연의 임시 파일만 지우려면 B에서 `echo "$W"`가 `/tmp/b42-peer.…`인지 확인한 뒤 `sudo rm -r "$W"`를 실행합니다.

<a id="막혔을-때"></a>
## 문제 해결

오류가 나오면 [명령어 안내서의 막혔을 때](peer-review-command-guide.md#막혔을-때)를 확인합니다.
