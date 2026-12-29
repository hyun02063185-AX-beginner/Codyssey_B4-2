# B4-2 상세 실습 문서 — 명령어로 직접 관찰하기

> 명령어를 직접 입력하며 학습하는 상세 실습 문서입니다. 시연은 [동료평가 시연 안내서](peer-review.md)를 따라 주세요.

Linux에서 프로그램이 느려지거나 멈췄을 때 운영체제의 자원 사용 기록과 프로그램의 로그를 비교하여 원인을 찾아내는 미션입니다.

## 공통 소개

제공 프로그램 Agent를 격리된 Linux에서 실행합니다. Wrapper(실행을 보조하는 도구)가 Agent의 실행 조건과 종료를 관리하고, Watch(연속 관제 도구)가 Linux의 `/proc`(프로세스 상태를 제공하는 가상 파일 시스템)을 읽어서 메모리·CPU·스레드 사용을 기록합니다.

```mermaid
flowchart TD
    M["Mac<br/>환경 준비 · 포트 노출 확인"]
    subgraph Linux["Linux 격리 환경 (b4-2-lab)"]
        A["터미널 A<br/>Wrapper로 Agent 실행"]
        WR["Wrapper<br/>Agent 실행 · Watch 연결<br/>시간 제한 · 종료 기록"]
        AG["Agent<br/>제공 프로그램 · 장애 재현"]
        WA["Watch<br/>/proc을 읽어 자원 사용 기록"]
        L[("agent_app.log")]
        C[("proc.csv<br/>threads.csv")]
        R[("run.txt")]
        B["터미널 B<br/>실행 상태 · 측정 결과 관찰"]
        A -->|"명령"| WR
        WR -->|"실행"| AG
        WR -->|"자동 시작"| WA
        WA -.->|"관찰"| AG
        AG -->|"기록"| L
        WA -->|"기록"| C
        WR -->|"기록"| R
        L -->|"읽기"| B
        C -->|"읽기"| B
        R -->|"읽기"| B
    end
    M -.->|"포트 확인"| AG
```

**터미널 A에서 Agent를 실행하면 Watch도 자동으로 시작되므로 B에서 Watch를 따로 켤 필요가 없습니다.**

| 기록을 남기는 주체 | 기록 | 무엇을 알려 주나 |
| --- | --- | --- |
| Agent | `agent_app.log` | 프로그램이 스스로 말한 상황 |
| Watch | `proc.csv` · `threads.csv` | 운영체제가 잰 자원 사용과 작업 흐름(스레드)의 상태 |
| Wrapper | `run.txt` | 실행 조건, 생존 시간, 종료 원인 분석 근거 |

앱 로그는 앱이 보고한 정보이므로 운영체제의 관제 수치와 종료 기록으로 다시 확인합니다. 예를 들어 앱이 메모리 한도 초과를 보고하면 Watch에서 실제 메모리가 증가했는지, Wrapper가 종료 신호를 보냈는지 함께 봅니다.

## 시연 구성 고르기

공통 소개 → STEP 0 준비 → STEP 1·2 공통 설명 → **실시간 경로 하나 선택** → 나머지 두 장애는 기존 실측과 연결된 스토리로 설명 → [STEP 6 종합 분석](#step-6) → [질의응답](#qna) → [STEP 7 선택 학습(보너스)](#step-7) 순으로 진행합니다.

| 경로 | 무엇을 보여 주나 | 기존 실측에서 걸린 시간 | 설명 난이도 |
| --- | --- | --- | --- |
| [A 메모리 누수(추천)](#step-3) | 메모리 증가와 보호 종료 | 256 조건에서 32.7초 | 낮음 · 증가 추세와 종료 로그가 함께 보임 |
| [B CPU](#step-4) | 앱 내부 부하와 OS CPU의 차이 | 80 조건 24.1~36.5초 | 중간 · 두 값의 정의를 구별해야 함 |
| [C 교착상태](#step-5) | 살아 있지만 작업이 멈춘 상태와 대기 관계 | true 조건 60초·90초 제한까지 | 높음 · PID, 로그, 자원, 스레드 상태를 순서대로 확인 |

메모리 누수는 숫자의 증가와 보호 종료 로그가 이어져 관찰에서 원인 추론까지 설명하기 쉽기 때문에 추천합니다. 시간은 [기존 실측 통합 보고서](../MISSION_REPORT.md)의 2~4절 기준이며 실시간 시연 전체 및 소요 시간은 미확인입니다(목표 약 15분).

**나머지 두 장애를 설명하는 방법:** 해당 STEP의 "7. 비교 및 검증" 표를 보여 주고 "한 문장으로 말하기"를 자기 말로 바꿔 설명합니다. 증거를 보여 달라고 하면 "앱을 켜지 않고 설명할 때"의 기록 명령을 실행합니다. 개념은 STEP 끝의 스토리 링크에서 복습합니다.

세 장애를 모두 실시간으로 보여 주어야 하면 STEP 3 → 4 → 5를 이어서 하거나 [재실습 가이드](hands-on-guide.md)를 따릅니다. 각 경로는 STEP 0만 마치면 다른 실행 없이 독립적으로 시작할 수 있습니다. 앱을 실행하지 않는 기록 학습도 가능합니다. Windows에서는 Git Bash, Mac에서는 일반 터미널로 저장소 루트에서 **기록(앱 실행 없음)** 명령만 실행합니다. Mac/게스트 전용 명령은 기록 경로에서 실행하지 않습니다.

실측과 추론, 미확인 사항, 개선 제안을 구별하세요. 공식 동료평가 문항은 미확보입니다. 요구사항과 판정은 [평가 체크리스트](peer-review-checklist.md)를 참고합니다.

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

### 실행 중 안전 확인

매 실행 전에 이전 앱의 `ended` 종료 줄과 Owner의 이번 실행 승인을 확인합니다. B의 `pick` 경로는 A의 `started … ->` 뒤 경로와 같아야 합니다. 다르면 멈추고 확인합니다. 같은 실행에 `pick`이 한 번 성공했다면 반복하지 않습니다(정리 목록에 중복될 수 있습니다). `pick`이 중단을 출력하면 PID·실행 시각을 확인하고 이미 종료된 실행은 기록 경로로 전환합니다. 짧은 실행을 놓치지 않도록 각 창에서 실행할 명령을 미리 읽어 둡니다.

게스트 포트에서 LISTEN(연결을 기다리는 상태)을 확인한 즉시 Mac에서 `lsof`로 전달 주소를 확인합니다. B의 `ss`가 비어 있다면 1~2초 뒤 `ss`만 재확인합니다. Mac에서 `127.0.0.1:15034`·`[::1]:15034` 외 주소나 lsof 오류가 보이면 A에서 즉시 Ctrl-C로 종료하고 기록 경로로 전환하여 Owner에게 알립니다. 목록 없이 종료 코드 1이면 진행할 수 있습니다.

기존 [메모리 실측](evidence/m1.2-m1.4/oom-memoryguard.txt)의 worker 표본에서 `listen_15034`가 관찰 1초 시점에 이미 `yes`였습니다. B가 늦어도 Wrapper가 시작한 Watch의 `proc.csv`에는 처음부터 기록되므로 A 종료 뒤 근거를 읽을 수 있습니다.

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

**다음으로:** 실시간에서는 오류가 없고 세 안전 조건을 충족했을 때 STEP 1·2의 공통 설명을 읽고 선택한 경로로 넘어갑니다.

### 5. 결과가 의미하는 것

실행 조건을 충족한 것을 확인한 뒤 앱의 부팅 점검으로 키 유효성을 확인합니다. 포트 노출을 확인하지 못하거나 실행 승인이 없으면 기록으로 시연합니다.

### 6. 관련 미션 스토리

[1 시스템 장애 분석](https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=1) · [2 실습 환경과 프로그램](https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=2) · [3 환경변수를 이용한 장애 재현](https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=3)

<a id="step-1"></a>
<a id="step-1-애플리케이션과-프로세스-구조-1분"></a>
## STEP 1. 프로그램별 역할

STEP 1과 2는 앱을 켜지 않고 먼저 읽습니다. 공식 요구사항 1의 실행 조건 확인과 연계됩니다.

| 출력 | 뜻 |
| --- | --- |
| `started … ->` | 부모 프로세스(처음 시작한 프로그램)의 PID와 실행 기록 위치 |
| `worker child pid=… found` | 실제 작업을 하는 자식 프로세스의 PID. B에서 관찰을 시작할 신호 |
| `ended` | 종료 신호, 상태, 생존 시간과 Worker 종료 여부 |

PID는 운영체제가 프로세스에 붙이는 번호입니다. 아래는 메모리 한도 256 실행에서 터미널 A에 나온 기존 실측입니다([실측 출처](evidence/m1.2-m1.4/wrapper-and-kernel-checks.txt)).

**기록(앱 실행 없음)**

```bash
grep -A 3 '=== m12-oom-limit256' docs/evidence/m1.2-m1.4/wrapper-and-kernel-checks.txt
```

```text
[run-agent] 2026-12-04T12:05:49.014+0900 started pid=42483 as agent-runner -> /var/lib/agent-lab/experiments/20261204T120548-m12-oom-limit256
[run-agent] 2026-12-04T12:05:49.217+0900 worker child pid=42496 found; watching it too -> worker/
[run-agent] 2026-12-04T12:06:22.232+0900 ended pid=42483 signal=KILL status=137 stop=none duration_ms=32709 observation=complete worker=42496 worker_observation=complete
```

부모는 42483, Worker는 42496입니다. 실제 일은 Worker가 하므로 **자원 변화는 Worker의 PID로 봅니다.** 첫 실행에서 부모만 쟀을 때는 메모리 증가가 보이지 않았습니다. 마지막 줄의 `stop=none`은 Wrapper가 멈춘 것이 아니라는 뜻이고, 시간 제한으로 멈추면 `stop=max_runtime`이 나옵니다. 실제 시연에서는 PID와 시각이 달라집니다.

### 선택: 정상 실행도 직접 보기

정상 동작과 관제 도구를 직접 비교하고 싶을 때만 실행합니다. STEP 0 및 [실행 중 안전 확인](#실행-중-안전-확인)을 마친 뒤 Owner 승인을 받습니다. STEP 1과 2의 선택 실습은 같은 120초 실행 중에 마쳐야 하므로 B 명령을 미리 읽어 둡니다. 이 선택 실습에서만 정상 실행 기록 `R`을 만듭니다.

| 순서 | 내용 |
| --- | --- |
| 1 목적 | 장애가 없을 때의 모습을 먼저 봐 두면 이상한 모습을 구별하기 쉽습니다 |
| 2 조건 | 512 / 30 / false. 기존 실측에서 세 장애가 모두 나타나지 않고 제한 시간까지 진행된 조건 |
| 3 명령 | 아래 A → B → Mac → B, 이어서 STEP 2의 B 명령 |
| 4 관찰 | 부모와 Worker의 PID·PPID 관계, 부팅 점검 여섯 줄의 `[OK]` |
| 5 결과 | A의 `ended` 줄에 `stop=max_runtime` |
| 6 해석 | 스스로 끝난 것이 아니라 120초 제한으로 Wrapper가 멈춘 것 |
| 7 비교 | 경로 B·C의 7번과 STEP 7에서 `R`로 다시 봅니다 |

**터미널 A**

```bash
sudo /opt/agent-app/bin/run-agent.sh --approved-app-run --name peer-run --interval 1 --max-runtime 120 \
  --set MEMORY_LIMIT=512 --set CPU_MAX_OCCUPY=30 --set MULTI_THREAD_ENABLE=false \
  -- /opt/agent-app/agent-leak-app
```

A에 `worker child pid=`가 보이면 B에서 실행합니다. 경로가 A의 `started … ->`와 같은지 확인하고, pick이 중단되면 기록 경로로 전환합니다.

**터미널 B**

```bash
pick peer-run && R=$D
sudo ss -H -ltnp 'sport = :15034'
```

게스트 LISTEN 확인 직후 Mac에서 실행합니다. 빈 ss 출력은 1~2초 뒤 ss만 재확인합니다.

**Mac**

```bash
lsof -nP -iTCP:15034 -sTCP:LISTEN; echo "lsof 종료 코드=$?"
```

루프백 외 주소나 lsof 오류면 A에서 즉시 Ctrl-C 후 기록 경로로 전환하고 Owner에게 알립니다. 목록 없이 종료 코드 1이면 진행 가능합니다. 안전 확인 후 B에서 실행합니다.

**터미널 B**

```bash
PP=$(val pid "$D")
ps -o pid,ppid,user,ni,nlwp,rss,stat,args -p "$PP,$P"
sudo grep -E '^\[[1-6]/6\]' "$D/app.stdout.log"
```

정상 실행이 살아 있으면 STEP 2 선택 실습으로 이어 갑니다.

관련 스토리: [2 실습 환경과 프로그램](https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=2) · [3 환경변수를 이용한 장애 재현](https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=3) · [4 프로세스와 관찰 대상](https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=4)

[상세 명령](peer-review-command-guide.md#step-1)

<a id="step-2"></a>
<a id="step-2-시스템-관제-1분"></a>
## STEP 2. 관제 도구

Watch는 실행 중인 Worker의 지표를 1초 간격으로 저장합니다. `health`는 지금 서버 상태를 한 번 점검하고 `watch`는 한 프로세스의 변화를 계속 기록합니다. 요구사항 2·4·6의 공통 관제 방법입니다.

| `proc.csv`에서 볼 열 | 의미 |
| --- | --- |
| 1 `ts` | 측정 시각 |
| 6 `state` | R 실행, S 대기 |
| 7 `proc_cpu_pct` | 프로세스 CPU 사용률(코어 하나가 100%) |
| 8 `sys_cpu_pct` | 서버 전체 CPU 사용률 |
| 10 `rss_kib` | 실제 사용 중인 물리 메모리(KiB) |
| 12 `threads` | 스레드 수 |

기존 메모리 256 실행의 Watch 표본(증적은 열 일부를 옮긴 발췌)에서 RSS는 18,424 → 274,464 KiB로 늘었습니다. [실측 출처](evidence/m1.2-m1.4/oom-memoryguard.txt#L184-L291) · [열 설명](../MISSION_REPORT.md#5-2-csv-주요-열).

**기록(앱 실행 없음)**

```bash
sed -n '/run 20261204T120548-m12-oom-limit256/,/run 20261204T120952/p' docs/evidence/m1.2-m1.4/oom-memoryguard.txt | awk -F, '/worker proc.csv/{p=1;print;next} /^---/{p=0} p && NF>=10 && ($2+0<=1 || $2+0>=30){print}'
```

첫 줄이 열 이름입니다. `rss_kib` 열만 위에서 아래로 읽으면 처음과 끝의 차이가 보입니다. 나머지 열은 필요할 때 봅니다.

관제 도구 합성 시험은 145/145 통과(조건부 5개 제외)입니다. 제공 앱 실행 중 health 실제 판정은 미확인입니다.

### 선택: 정상 실행도 직접 보기

STEP 1의 선택 실행이 아직 진행 중이고 `P`·`R`이 확인되었을 때만 실행합니다. health는 한 시점에서 PROCESS·PORT 상태를 확인하고 watch는 5초 동안 Worker 기록을 따로 남깁니다. 임시 디렉터리 `W`는 이 선택 실습에서만 만듭니다.

**터미널 B**

```bash
W=$(mktemp -d /tmp/b42-peer.XXXXXX) &&
sudo env MONITOR_LOG_FILE="$W/health.log" /opt/agent-app/bin/monitor.sh health; echo "exit=$?"

sudo /opt/agent-app/bin/monitor.sh watch --pid "$P" --interval 1 --duration 5 --out "${W:?}/watch"
tail -n 5 "$R/worker/proc.csv" | cut -d, -f1,6,7,8,10,12
```

A의 `ended`를 기다리거나 Ctrl-C로 종료한 뒤 선택한 장애 경로를 시작합니다. UFW 미구성 경고가 종료 코드를 바꾸지 않는 조건에서 health의 `HEALTHY exit=0`은 기대값이며 제공 앱을 실제 실행한 판정은 미확인입니다.

관련 스토리: [2 실습 환경과 프로그램](https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=2) · [3 환경변수를 이용한 장애 재현](https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=3) · [4 프로세스와 관찰 대상](https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=4)

[상세 명령과 열 설명](peer-review-command-guide.md#step-2)

<a id="step-3"></a>
<a id="step-3-memory-leak-및-oom-분석-3분"></a>
## STEP 3. 경로 A — 메모리 누수 (추천)

### 1. 실험 목적

메모리를 사용한 뒤 돌려주지 않아 계속 늘어나는 현상(메모리 누수)을 관찰하고 한도에 도달하면 어떤 주체가 종료했는지 확인합니다.

- OOM 케이스에서 `monitor.sh`로 메모리 상승을 관찰하고 MemoryGuard 강제 종료 로그를 식별한다. (PASS)
- `MEMORY_LIMIT` 변경 전후를 최소 2회 실행해 생존 시간 차이를 기록한다. (PASS)

### 2. 실행 조건

| 환경변수 | 값 | 이유 |
| --- | --- | --- |
| MEMORY_LIMIT | 256 | 기존 128·200·256 메모리 시나리오 중 32.7초로 가장 길어 관찰·포트 확인 시간이 있음 |
| CPU_MAX_OCCUPY | 80 | 메모리 실측의 CPU 조건을 그대로 유지 |
| MULTI_THREAD_ENABLE | false | 교착상태 조건을 피하고 메모리 장애에 집중 |

기존 300·512(80/false)는 CPU 시나리오로 바뀌었습니다. 256~300 경계는 미확인입니다. 시간 제한은 90초입니다.

### 3. 실행 명령

앱을 켜기 전에 커널 OOM Killer(메모리 부족 시 운영체제가 프로세스를 종료하는 기능)의 누적 종료 횟수를 B에서 적어 둡니다. 종료 뒤 같은 숫자인지 비교해 "커널이 끝냈나?"를 확인하려는 것입니다.

**터미널 B**

```bash
grep oom_kill /proc/vmstat
```

이전 실행의 `ended`와 Owner의 이번 실행 승인을 확인합니다. [실행 중 안전 확인](#실행-중-안전-확인)을 읽고 A·B·Mac 창의 명령을 미리 준비합니다. Wrapper가 앱을 켜기 전에 실행 조건을 다시 검사하며, 맞지 않으면 앱을 켜지 않고 끝냅니다.

**터미널 A**

```bash
sudo /opt/agent-app/bin/run-agent.sh --approved-app-run --name peer-oom --interval 1 --max-runtime 90 \
  --set MEMORY_LIMIT=256 --set CPU_MAX_OCCUPY=80 --set MULTI_THREAD_ENABLE=false \
  -- /opt/agent-app/agent-leak-app
```

A에 `worker child pid=`가 나오면 B에서 다음 명령을 실행합니다. `pick` 결과가 A의 `started … ->` 경로와 같아야 합니다. 실패하거나 이미 종료되었으면 기록 경로로 전환합니다.

**터미널 B**

```bash
pick peer-oom &&
sudo ss -H -ltnp 'sport = :15034'
```

게스트 LISTEN이 확인되어야 관찰과 Mac 포트 확인을 진행합니다. 출력이 없으면 1~2초 뒤 `ss`만 다시 실행합니다.

### 4. 실시간 관찰

B에서 2초마다 Worker의 생존 시간과 RSS(실제 물리 메모리 사용량)를 표시합니다.

**터미널 B**

```bash
while ps -o etimes=,rss= -p "$P"; do sleep 2; done
```

관찰 중 즉시 Mac 창에서 포트 전달 주소를 확인합니다.

**Mac**

```bash
lsof -nP -iTCP:15034 -sTCP:LISTEN; echo "lsof 종료 코드=$?"
```

127.0.0.1:15034 또는 [::1]:15034 외 주소가 보이거나 lsof 오류가 나면 **A에서 즉시 Ctrl-C**, 기록 경로로 전환하고 Owner에게 알립니다. 목록 없이 종료 코드 1이면 진행할 수 있습니다.

**볼 값은 두 번째 숫자(RSS) 하나입니다.** 줄지 않고 계속 커지는지 봅니다. 앱이 약 3초마다 25MB씩 잡으므로 같은 값이 한두 줄 이어지다가 계단처럼 오릅니다. Worker가 끝나면 출력도 저절로 멈춥니다. 안정적인 프로그램은 사용량이 일정하거나 사용한 메모리를 돌려주며 줄 수 있습니다. 기존 실측에서 256 조건의 RSS는 시작 18,424 → 10초 95,236 → 20초 172,048 → 30초 274,464 KiB로 증가했습니다. [실측 출처](../MISSION_REPORT.md#2-bug-memory-leak--oom).

### 5. 결과 확인

A에 `ended`가 나오면 B에서 보호 종료 로그와 종료 기록을 확인합니다. B가 늦어도 Watch 기록을 확인할 수 있습니다.

**터미널 B**

```bash
runlog "$D" | grep -E 'Memory limit exceeded|Self-terminating process'
grep -E '^(worker_pid|duration_ms|signal|wrapper_sent)=' "$D/run.txt"
grep oom_kill /proc/vmstat
tail -n 5 "$D/worker/proc.csv" | cut -d, -f1,10
```

기존 실측의 핵심 출력 ([oom-memoryguard.txt](evidence/m1.2-m1.4/oom-memoryguard.txt#L184-L291))입니다. 이번 PID와 값은 다를 수 있습니다.

**기록(앱 실행 없음)**

```text
Memory limit exceeded (275MB >= 256MB)
Self-terminating process 42496 to prevent system instability.
signal=KILL
wrapper_sent=none
```

### 6. 결과 해석

**실측:** RSS가 계속 증가했고 Agent의 MemoryGuard(메모리 보호 기능)가 한도 초과와 Worker 자체 종료를 기록했습니다. 누가 끝냈는지는 다른 두 기록을 확인해야 알 수 있습니다.

| 후보 | 확인하는 근거 | 기존 실측과 판단 |
| --- | --- | --- |
| Wrapper | `wrapper_sent` | none → Wrapper가 보낸 종료 신호 없음 |
| Linux 커널 OOM Killer | `oom_kill` 전후, 커널 로그 | 0→0, OOM 로그 없음 → 커널 OOM 종료 근거 없음 |
| MemoryGuard | 종료 로그의 PID와 Worker PID | 42496 일치, 종료 직전 로그 → 앱 보호 종료로 추론 |

[커널·래퍼 실측](evidence/m1.2-m1.4/wrapper-and-kernel-checks.txt) · [통합 보고서](../MISSION_REPORT.md#2-bug-memory-leak--oom).

**추론:** 메모리 누수가 진행되어 앱 보호 정책이 작동했습니다. **미확인:** 어떤 자료구조가 메모리를 붙잡는지, Heap·MemoryGuard의 내부 계산 방식과 Worker 종료 신호는 소스를 확보하지 못해 알 수 없습니다.

### 7. 비교 및 검증

기존 실측에서 CPU 80·false를 유지하고 메모리 한도만 바꿨습니다.

| 한도 | 생존 시간 | RSS 처음 → 최대 (KiB) |
| --- | --- | --- |
| Before 128 | 17.5초 | 18,348 → 146,368 |
| After 200 | 23.5초 | 18,456 → 197,684 |
| After 256 | 32.7초 | 18,424 → 274,464 |

[기존 실측 비교](../MISSION_REPORT.md#2-bug-memory-leak--oom). 한도를 높이면 종료가 늦어지지만 모두 결국 종료했습니다. **개선 제안:** 사용한 메모리를 회수하도록 코드를 고치고 같은 한도에서 오래 실행해 검증합니다. 제공 앱에서 근본 해결은 미시험입니다.

**한 문장으로 말하기:** 메모리가 계속 늘고 MemoryGuard 로그와 PID가 일치했으며 커널·Wrapper의 종료 흔적은 없어서 앱의 메모리 보호 종료로 추론했습니다. 한도 조정으로 생존 시간을 늘렸지만 누수 해결은 확인하지 못했습니다.

### 앱을 켜지 않고 설명할 때

저장소 루트에서 다음 기록 명령을 한 줄씩 실행합니다.

**기록(앱 실행 없음)**

```bash
sed -n '/run 20261204T120548-m12-oom-limit256/,/run 20261204T120952/p' docs/evidence/m1.2-m1.4/oom-memoryguard.txt | grep -E 'MemoryWorker|MemoryGuard|^(worker_pid|signal|wrapper_sent|duration_ms)='
grep -A 8 '=== m12-oom-limit' docs/evidence/m1.2-m1.4/wrapper-and-kernel-checks.txt | grep -E '===|oom_kill|dmesg'
grep -E '^(env_MEMORY_LIMIT|duration_ms|signal|wrapper_sent)=' docs/evidence/m1.2-m1.4/oom-memoryguard.txt
```

관련 스토리: [5 메모리 누수](https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=5) · [6 메모리 보호와 종료](https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=6)

[상세 명령](peer-review-command-guide.md#step-3) · 선택한 실시간 경로와 나머지 두 장애의 기록 설명을 마치면 [STEP 6 종합 분석](#step-6)으로 갑니다. 세 경로를 모두 시연하기로 했다면 [경로 B](#step-4)의 실행 전 확인부터 시작합니다.

<a id="step-4"></a>
<a id="step-4-cpu-장애-분석-3분"></a>
## STEP 4. 경로 B — CPU 장애

### 1. 실험 목적

앱이 CPU 부하가 커졌다고 보고하는 상황에서 운영체제가 실제 사용률을 어떻게 측정하는지 비교하고 종료의 원인을 분석합니다.

- CPU 케이스에서 특정 프로세스 CPU 급상승을 관제 도구로 확인하고 Watchdog 종료 로그를 식별한다. (PARTIAL)
- `CPU_MAX_OCCUPY` 변경 전후를 비교한다. (PASS)

### 2. 실행 조건

| 환경변수 | 값 | 이유 |
| --- | --- | --- |
| MEMORY_LIMIT | 512 | 기존 CPU 시나리오가 확인된 메모리 조건 |
| CPU_MAX_OCCUPY | 80 | 기존 임계 초과 및 종료를 관찰한 조건 |
| MULTI_THREAD_ENABLE | false | 교착상태 조건을 피함 |

시간 제한은 90초입니다.

### 3. 실행 명령

이전 실행의 `ended`와 Owner의 이번 실행 승인을 확인합니다. [실행 중 안전 확인](#실행-중-안전-확인)을 읽고 A·B·Mac 창의 명령을 미리 준비합니다. Wrapper가 앱을 켜기 전에 실행 조건을 다시 검사하며, 맞지 않으면 앱을 켜지 않고 끝냅니다.

**터미널 A**

```bash
sudo /opt/agent-app/bin/run-agent.sh --approved-app-run --name peer-cpu --interval 1 --max-runtime 90 \
  --set MEMORY_LIMIT=512 --set CPU_MAX_OCCUPY=80 --set MULTI_THREAD_ENABLE=false \
  -- /opt/agent-app/agent-leak-app
```

A에 `worker child pid=`가 나오면 B에서 다음 명령을 실행합니다. `pick` 결과가 A의 `started … ->` 경로와 같아야 합니다. 실패하거나 이미 종료되었으면 기록 경로로 전환합니다.

**터미널 B**

```bash
pick peer-cpu &&
sudo ss -H -ltnp 'sport = :15034'
```

게스트 LISTEN이 확인되어야 관찰과 Mac 포트 확인을 진행합니다. 출력이 없으면 1~2초 뒤 `ss`만 다시 실행합니다.

### 4. 실시간 관찰

B의 top(현재 프로세스 자원 상태를 주기적으로 표시하는 도구)으로 운영체제가 잰 Worker의 CPU를 3초마다 봅니다. **볼 값은 `S` 바로 뒤의 숫자(%CPU) 하나이고, 둘째 줄부터 읽습니다.** 앱이 스스로 말하는 부하(Current Load)는 종료 뒤 5번에서 확인해 이 숫자와 비교합니다.

**터미널 B**

```bash
top -b -d 3 -n 8 -p "$P" | grep --line-buffered 'agent-l'
```

관찰 중 즉시 Mac 창에서 포트 전달 주소를 확인합니다.

**Mac**

```bash
lsof -nP -iTCP:15034 -sTCP:LISTEN; echo "lsof 종료 코드=$?"
```

127.0.0.1:15034 또는 [::1]:15034 외 주소가 보이거나 lsof 오류가 나면 **A에서 즉시 Ctrl-C**, 기록 경로로 전환하고 Owner에게 알립니다. 목록 없이 종료 코드 1이면 진행할 수 있습니다.

실제 CPU 과점유라면 %CPU가 큰 값으로 지속되고, 정상적으로 다른 작업에 실행 차례를 넘기면 높아진 값이 내려올 수 있습니다. 기존 실측에서는 앱이 보고한 Current Load(앱 자체 부하 지표)와 운영체제의 CPU 사용률이 다르게 움직였습니다.

기존 한도 100 실행의 앱 로그 시각과 직전 로그 이후의 OS 1초 표본 최대값 ([통합 보고서 3절](../MISSION_REPORT.md#3-bug-cpu-latency--cpu-threshold)).

| 앱 로그 시각 | Current Load | Worker proc_cpu_pct 최대 | 서버 sys_cpu_pct 최대 |
| --- | --- | --- | --- |
| 12:10:30.951 | 5.00% | 0.00 | 0.33 |
| 12:10:40.305 | 21.44% | 2.01 | 0.50 |
| 12:10:49.658 | 40.83% | 4.01 | 0.83 |
| 12:10:52.774 | 50.61% | 3.97 | 0.83 |

### 5. 결과 확인

A에 `ended`가 나오면 세 가지를 차례로 봅니다. 첫째 `Current Load`가 어디까지 올랐나, 둘째 `proc_cpu_pct max`는 얼마였나, 셋째 `wrapper_sent`가 `none`인가.

**터미널 B**

```bash
runlog "$D" | grep -E 'Current Load|CPU Threshold Violated'
awk -F, 'NR>1 && $7+0>p {p=$7+0} NR>1 && $8+0>s {s=$8+0} END {print "proc_cpu_pct max=" p+0, "sys_cpu_pct max=" s+0}' "$D/worker/proc.csv"
grep -E '^(duration_ms|signal|wrapper_sent|stop_reason)=' "$D/run.txt"
```

기존 한도 100 출력 예시 ([cpu-threshold.txt](evidence/m1.2-m1.4/cpu-threshold.txt#L113-L207)).

**기록(앱 실행 없음)**

```text
CPU Threshold Violated! (50.61000000000001%).
signal=TERM
wrapper_sent=none
duration_ms=24046
```

### 6. 결과 해석

**실측:** 앱의 부하 위반 직후 종료 신호 TERM이 기록됐고, Wrapper가 신호를 보낸 기록은 없었습니다. OS CPU는 최대 4.01%였습니다. 동일 관제 도구는 합성 부하에서 최대 100.61을 측정한 기록이 있습니다([통합 보고서 3절](../MISSION_REPORT.md#3-bug-cpu-latency--cpu-threshold)).

**추론:** 단순히 도구가 높은 CPU를 잴 수 없어서 낮게 보였다고 볼 근거가 없으며, 앱 Load가 OS CPU와 별개의 내부 지표인 것으로 보입니다. 앱 내부 임계 보호 종료로 추론합니다. **미확인:** 실제 OS CPU 급상승, Load 계산 방식과 정확한 신호 발신 주체는 확인하지 못했습니다. 로그에는 Watchdog이라는 명칭이 없습니다. 따라서 공식 요구사항 4는 PARTIAL입니다.

### 7. 비교 및 검증

기존 실측에서 메모리 512와 false를 유지하고 한도를 바꿨습니다.

| 조건 | 생존 시간 | 앱 로그·종료 기록 |
| --- | --- | --- |
| Before 100 | 24.0초 | 임계 위반, TERM / wrapper_sent=none / stop_reason=none |
| After 30 | 150초 제한까지 | Peak reached·Cooldown complete 반복, TERM / wrapper_sent=TERM / stop_reason=max_runtime |
| 참고 80 | 36,514 ms | 50.62% 위반, 앱 자체 종료 추론 |
| 참고 10 | 150,112 ms | 10%에서 낮추기 반복 |

[기존 실측 비교](../MISSION_REPORT.md#3-bug-cpu-latency--cpu-threshold). 같은 TERM 신호라도 보낸 쪽과 종료 이유가 다릅니다. 30·10은 임시 조치이고 OS CPU가 내려간 것은 확인하지 못했습니다. 150초 이후와 근본 해결은 미확인입니다. **개선 제안:** 작업량을 제한하고 같은 부하로 실제 CPU와 응답 시간을 비교합니다.

정상 실행도 했다면 선택적으로 B에서 `R`의 로그를 비교할 수 있습니다.

**터미널 B**

```bash
runlog "$R" | grep -E 'Peak reached|Cooldown complete|Threshold'
```

**한 문장으로 말하기:** 앱 내부 부하 임계 종료를 관찰했지만 OS CPU 급상승은 보지 못했습니다. 한도를 낮추면 제한 시간까지 동작하는 결과는 확인했으므로 그 범위까지만 설명합니다.

### 앱을 켜지 않고 설명할 때

저장소 루트에서 다음 기록 명령을 한 줄씩 실행합니다.

**기록(앱 실행 없음)**

```bash
sed -n '/run 20261204T121028-m13-cpu-occ100/,/worker threads.csv/p' docs/evidence/m1.2-m1.4/cpu-threshold.txt | grep -E 'CpuWorker|^(signal|wrapper_sent|duration_ms|ru_utime_s)='
sed -n '/run 20261204T121028-m13-cpu-occ100/,/worker threads.csv/p' docs/evidence/m1.2-m1.4/cpu-threshold.txt | grep -E '^12:10:[0-9.]+,' | cut -d, -f1,4,5
sed -n '/run 20261204T121118-m13-cpu-occ30/,/run 20261204T121350/p' docs/evidence/m1.2-m1.4/cpu-threshold.txt | grep -E 'Peak reached|Cooldown complete|^(stop_reason|duration_ms|wrapper_sent)='
```

관련 스토리: [7 CPU 사용률](https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=7) · [8 CPU 장애와 보호 기능](https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=8)

[상세 명령](peer-review-command-guide.md#step-4) · 선택한 실시간 경로와 나머지 두 장애의 기록 설명을 마치면 [STEP 6 종합 분석](#step-6)으로 갑니다. 세 경로를 모두 시연하기로 했다면 [경로 C](#step-5)의 실행 전 확인부터 시작합니다.

<a id="step-5"></a>
<a id="step-5-deadlock-분석-3분"></a>
## STEP 5. 경로 C — 교착상태(Deadlock)

### 1. 실험 목적

교착상태(서로 상대방이 가진 자원을 기다려 작업이 멈춘 상태)를 PID 생존, 로그 정지, 자원 사용, 스레드 대기 상태를 종합해 추론합니다.

- Deadlock 케이스에서 PID 존재, CPU/MEM 정체, 로그 멈춤을 증명하고 스레드/락 대기를 논리적으로 추론한다. (PASS)
- `MULTI_THREAD_ENABLE` 변경으로 deadlock 재현/회피 결과를 비교한다. (PASS)

### 2. 실행 조건

| 환경변수 | 값 | 이유 |
| --- | --- | --- |
| MEMORY_LIMIT | 512 | 메모리 부족 조건을 피하고 기존 교착 실측 유지 |
| CPU_MAX_OCCUPY | 30 | 기존 정상 비교 조건을 유지 |
| MULTI_THREAD_ENABLE | true | 기존 실측에서 교착상태가 나타난 조건 |

시간 제한은 60초입니다.

### 3. 실행 명령

이전 실행의 `ended`와 Owner의 이번 실행 승인을 확인합니다. [실행 중 안전 확인](#실행-중-안전-확인)을 읽고 A·B·Mac 창의 명령을 미리 준비합니다. Wrapper가 앱을 켜기 전에 실행 조건을 다시 검사하며, 맞지 않으면 앱을 켜지 않고 끝냅니다.

**터미널 A**

```bash
sudo /opt/agent-app/bin/run-agent.sh --approved-app-run --name peer-lock --interval 1 --max-runtime 60 \
  --set MEMORY_LIMIT=512 --set CPU_MAX_OCCUPY=30 --set MULTI_THREAD_ENABLE=true \
  -- /opt/agent-app/agent-leak-app
```

A에 `worker child pid=`가 나오면 B에서 다음 명령을 실행합니다. `pick` 결과가 A의 `started … ->` 경로와 같아야 합니다. 실패하거나 이미 종료되었으면 기록 경로로 전환합니다.

**터미널 B**

```bash
pick peer-lock &&
sudo ss -H -ltnp 'sport = :15034'
```

게스트 LISTEN이 확인되어야 관찰과 Mac 포트 확인을 진행합니다. 출력이 없으면 1~2초 뒤 `ss`만 다시 실행합니다.

### 4. 실시간 관찰

"살아 있나 → 일하나 → 자원을 쓰나 → 누가 기다리나 → 어디서 → 무엇을" 순서로 좁혀 갑니다. 하나의 증거만으로는 교착상태를 확정할 수 없습니다.

먼저 B에서 ① 살아 있는지 확인합니다.

**터미널 B**

```bash
ps -o pid,stat,etimes -p "$P"
```

관찰 중 즉시 Mac 창에서 포트 전달 주소를 확인합니다.

**Mac**

```bash
lsof -nP -iTCP:15034 -sTCP:LISTEN; echo "lsof 종료 코드=$?"
```

127.0.0.1:15034 또는 [::1]:15034 외 주소가 보이거나 lsof 오류가 나면 **A에서 즉시 Ctrl-C**, 기록 경로로 전환하고 Owner에게 알립니다. 목록 없이 종료 코드 1이면 진행할 수 있습니다.

A에 Worker PID가 나온 뒤 약 15초가 지나면 ②~⑥을 **한 번에** 붙여 넣습니다. 실행이 60초뿐이므로 출력은 나온 뒤에 천천히 읽습니다.

**터미널 B**

```bash
L=/var/log/agent-app/agent_app.log
echo "② 로그 줄 수"; wc -l < "$L"; sleep 5; wc -l < "$L"
echo "③ CPU·RSS"; ps -o pid,stat,pcpu,rss,etimes -p "$P"; tail -n 5 "$D/worker/proc.csv" | cut -d, -f1,7,10
echo "④ 스레드"; ps -L -o pid,tid,stat,pcpu -p "$P"; top -H -b -n 1 -p "$P" | tail -n 4
echo "⑤ 대기 지점"; for t in /proc/"$P"/task/*; do printf '%s ' "${t##*/}"; sudo cat "$t/wchan"; echo; done
echo "⑥ 락 로그"; runlog "$D" | grep -E 'LOCK ACQUIRED|WAITING' | tail -n 4
```

| 질문 | 볼 값 | 교착상태일 때 | 이것만으로 부족한 이유 |
| --- | --- | --- | --- |
| ① 살아 있나 | PID, `ELAPSED` | PID가 있고 시간이 늘어남 | 살아 있어도 일이 멈출 수 있음 |
| ② 일이 진행되나 | 5초 간격의 두 줄 수 | 두 숫자가 같음 | 기록할 일이 없을 수도 있음 |
| ③ 자원을 쓰나 | `%CPU`, `RSS`, CSV 다섯 줄 | CPU 0, RSS가 거의 그대로 | 쉬는 프로그램도 같은 모습 |
| ④ 어느 스레드가 기다리나 | 스레드 번호(TID)와 상태 | 모두 `S`(대기) | `S`는 정상 대기에도 나옴 |
| ⑤ 어디서 기다리나 | TID 옆의 이름(wchan, 커널 안의 대기 지점) | 작업 스레드 둘이 `futex_wait`로 시작하는 값 | 어떤 락인지는 알 수 없음 |
| ⑥ 무엇을 서로 기다리나 | `LOCK ACQUIRED`·`WAITING` 네 줄 | 상대가 가진 락을 서로 기다림 | 앱의 주장이므로 ①~⑤와 맞는지 확인 |

락은 공유 자원을 동시에 쓰지 못하게 잠그는 장치입니다. TID가 PID와 같은 줄은 주 스레드이며, 정상 실행에서도 `futex_wait`가 나오므로 판단에서 뺍니다.

기존 90초 실행에서는 PID 48536이 유지됐고 Worker CPU 0.00%, RSS 18,560 → 18,528 KiB로 정체됐으며 작업 스레드 48601·48602에서 `futex_wait`가 관측됐습니다. [실측 출처](../MISSION_REPORT.md#4-bug-deadlock).

### 5. 결과 확인

A에 `ended`가 나오면 누가 끝냈는지(`stop_reason`, `wrapper_sent`)와 스레드별 대기 지점을 봅니다. ④·⑤를 놓쳤어도 Watch가 남긴 `threads.csv`에서 확인할 수 있습니다. 둘째 명령은 "TID, 대기 지점"별 표본 수를 셉니다.

**터미널 B**

```bash
grep -E '^(worker_pid|duration_ms|stop_reason|wrapper_sent)=' "$D/run.txt"
awk -F, 'NR>1 {print $4, $8}' "$D/worker/threads.csv" | sort | uniq -c
```

기존 90초 실행의 출력 예시 ([deadlock.txt](evidence/m1.2-m1.4/deadlock.txt#L1-L170)).

**기록(앱 실행 없음)**

```text
worker_pid=48536
duration_ms=90026
stop_reason=max_runtime
wrapper_sent=TERM
```

앱은 스스로 끝나지 않았고 90초 제한이 되어 Wrapper가 멈췄습니다. 작업 스레드 두 개의 대기 지점 표본은 각각 `futex_wait` 81개, `do_select` 2개였습니다.

### 6. 결과 해석

**실측:** PID는 살아 있었고 로그·자원 변화가 정체됐습니다. 아래는 기존 90초 실행의 락 로그 시각입니다. T1·T2는 두 작업 스레드, A·B는 서로 다른 공유 자원의 락입니다.

| 시각 | T1 | T2 |
| --- | --- | --- |
| 12:16:43.865 | A 획득 | |
| 12:16:43.866 | A 보유 | B 획득 |
| 12:16:45.876 | B 대기 | B 보유 |
| 12:16:45.877 | B 대기 | A 대기 |
| 이후 80.8초 | 새 로그 없음 | 새 로그 없음 |

[기존 실측](evidence/m1.2-m1.4/deadlock.txt#L1-L170) · [상세 분석](../MISSION_REPORT.md#4-bug-deadlock).

**추론:** T1은 B를 기다리고 B는 T2가 보유했습니다. T2는 A를 기다리고 A는 T1이 보유했습니다. 따라서 T1 → B → T2 → A → T1의 순환 대기를 추론합니다. 상호 배제, 점유 대기, 비선점(강제로 빼앗지 못함), 순환 대기의 네 조건과 맞습니다. 비선점은 간접 근거입니다. 주 스레드의 futex_wait는 정상에도 있으므로 근거에서 제외합니다. 단순 휴식이라면 상호 락 대기와 오랜 로그 정지를 함께 설명하기 어렵습니다.

**미확인:** 스택 추적(실행 중 호출 경로)은 확보하지 못해 실제 코드의 어느 줄에서 멈췄는지는 모릅니다.

### 7. 비교 및 검증

기존 실측에서는 메모리 512·CPU 30을 유지하고 true/false를 바꿨습니다.

| 조건 | 생존 시간 | 로그 줄 수·작업 진행 |
| --- | --- | --- |
| Before true | 90,026 ms(시간 제한) | 15줄, 정지 / futex_wait |
| Before true 반복 | 60,064 ms(시간 제한) | 15줄, 정지 / futex_wait |
| After false | 150,023 ms(시간 제한) | 138줄, 작업 완료 로그와 진행 / do_select |

[기존 실측 비교](../MISSION_REPORT.md#4-bug-deadlock). false에서도 스레드가 3개였습니다. false 조건은 문제를 회피한 결과이며 처리 성능 및 150초 이후의 동작은 미확인입니다. **개선 제안:** 락 획득 순서를 통일하고 시간 제한·자원 해제를 적용한 뒤 true로 반복 검증합니다. 근본 해결은 제공 앱에서 시험하지 않았습니다.

정상 실행도 했다면 선택적으로 B의 `R` 로그를 확인합니다.

**터미널 B**

```bash
runlog "$R" | grep -E 'MemoryWorker|CpuWorker' | tail -n 3
```

**한 문장으로 말하기:** 살아 있는 Worker에서 로그와 자원 변화가 정체됐고 두 작업 스레드의 락 획득·대기 관계가 원을 이루므로 순환 대기를 추론했습니다. false는 임시 회피이고 스택 추적과 근본 해결은 미확인입니다.

### 앱을 켜지 않고 설명할 때

저장소 루트에서 다음 기록 명령을 한 줄씩 실행합니다.

**기록(앱 실행 없음)**

```bash
grep -E 'LOCK ACQUIRED|WAITING' docs/evidence/m1.2-m1.4/deadlock.txt | head -n 4
sed -n '/=== Deadlock sample 1/,/=== Deadlock sample 2/p' docs/evidence/m1.2-m1.4/live-samples.txt
grep -E 'futex_wait|do_select|^(duration_ms|stop_reason|wrapper_sent)=' docs/evidence/m1.2-m1.4/deadlock.txt
sed -n '/run 20261204T121118-m13-cpu-occ30/,/run 20261204T121350/p' docs/evidence/m1.2-m1.4/cpu-threshold.txt | grep -E 'All tasks completed|,S,do_select|,S,futex_wait'
```

관련 스토리: [9 스레드와 공유 자원](https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=9) · [10 교착상태의 발생 원리](https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=10) · [11 교착상태의 관찰과 진단](https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=11) · [12 교착상태의 조치와 예방](https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=12&v=2)

[상세 명령](peer-review-command-guide.md#step-5) · 선택한 실시간 경로와 나머지 두 장애의 기록 설명을 마치면 [STEP 6 종합 분석](#step-6)으로 갑니다. 세 경로를 모두 시연했다면 바로 STEP 6으로 갑니다.

<a id="step-6"></a>
<a id="step-6-장애-분석-리포트와-종합-비교-2분"></a>
## STEP 6. 종합 분석과 기술 보고서

- 각 케이스 리포트에 Description, Evidence & Logs, Root Cause Analysis, Workaround & Verification을 포함한다. (작성·검토 대기)
- OOM/CPU/Deadlock 각각의 필수 증거 자료를 첨부한다. (작성·검토 대기)

| 장애 | 증상 | 결정적 증거 | 끝낸 쪽 | 임시 조치 | 근본 해결 제안 |
| --- | --- | --- | --- | --- | --- |
| 메모리 누수 | 메모리가 계속 늘다가 종료 | RSS 증가 + MemoryGuard 로그 + oom_kill 0→0 | 앱 자체 보호 종료로 추론 | 한도 상향 | 쓴 메모리를 반납하고 장시간 검증 |
| CPU | 내부 부하 증가, 임계 종료 | 임계 로그 + 낮은 OS CPU + wrapper_sent=none | 앱 자체 종료로 추론 | CPU 한도 낮춤 | 작업량 제한과 실제 CPU·응답 비교 |
| 교착상태 | PID는 생존, 작업은 정지 | 로그 정지 + 락 대기 관계 + wchan | 시간 제한으로 Wrapper 종료 | false 조건으로 회피 | 락 순서 통일, 시간 제한·해제 |

세 장애의 증거를 비교해 임시 조치와 근본 해결 방향을 설명합니다. 제공 앱에서 근본 해결을 시험하지 않았고, 실제 Issue 등록과 제출도 아직 진행하지 않았습니다. 공식 요구사항 4 PARTIAL, 8·9 작성(검토 대기), 스택 추적 미확보 상태를 유지합니다.

**기록(앱 실행 없음)**

```bash
grep -n '^## ' docs/reports/issue-*.md
```

각 리포트에서 현상·증거·원인·조치와 검증을 확인합니다. [OOM](reports/issue-1-oom-memoryguard.md) · [CPU](reports/issue-2-cpu-threshold.md) · [Deadlock](reports/issue-3-deadlock.md) · [통합 보고서](../MISSION_REPORT.md).

관련 스토리: [13 세 가지 장애 종합 정리](https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=13)

<a id="qna"></a>
## 질의응답

답을 외우기보다 자신의 실행 또는 기존 기록에서 근거를 짚어 말해 보세요. 다음은 공식 문항이 아닌 참고 질문입니다.

| 질문 | 핵심 답변과 근거 |
| --- | --- |
| 왜 세 기록을 함께 보나요? | 앱 로그의 주장을 OS 수치와 종료 기록으로 점검합니다. [STEP 1](#step-1)·[STEP 2](#step-2) |
| 137로 종료되면 항상 커널이 죽인 건가요? | 앱 자체 SIGKILL도 137입니다. oom_kill, Wrapper, MemoryGuard 기록을 비교합니다. [STEP 3](#step-3) |
| 한도를 올리면 누수가 해결되나요? | 기존 128→256에서 17.5→32.7초로 늦어졌지만 결국 모두 종료했습니다. [STEP 3](#step-3) |
| CPU가 안 올랐는데 왜 CPU 장애인가요? | 내부 Load의 임계 종료만 관측했습니다. OS CPU 급상승 미관측으로 PARTIAL입니다. [STEP 4](#step-4) |
| CPU 0이면 교착상태인가요? | 쉬는 프로세스도 0이 될 수 있습니다. 로그와 대기 지점, 서로 기다리는 락을 함께 봅니다. [STEP 5](#step-5) |
| 응답이 없는 프로그램은 어떤 순서로 살펴보나요? | PID 생존(`ps`) → 로그 진행(`wc -l`) → CPU·RSS → 스레드 상태(`ps -L`, `top -H`) → 대기 지점(`wchan`) → 락 로그 순서로 좁힙니다. [STEP 5](#step-5) |
| 왜 스택 추적이 필요한가요? | 현재 증거는 순환 관계에 맞지만 코드에서 실제 멈춘 호출 경로는 알 수 없습니다. [STEP 5](#step-5) |
| 세 장애 중 무엇이 가장 위험한가요? | 종류만으로 정하지 않습니다. 메모리는 서버 전체로 번질 위험이 크고, 교착상태는 가장 늦게 발견되기 쉽습니다. 사용자 영향·확산·데이터 손실로 판단합니다(일반 원리, 피해 실측 아님). [통합 보고서 6-1절](../MISSION_REPORT.md#6-1-세-장애의-영향-비교) |
| 여러 장애가 함께 생기면 무엇부터 처리하나요? | 사용자 응답과 확산 위험을 확인하고 증거를 보존한 후 피해가 큰 쪽을 먼저 조치합니다. [통합 보고서 6절](../MISSION_REPORT.md#6-장애-대응-우선순위와-예방) |
| 어떻게 재발을 예방하나요? | RSS 증가율·지속 CPU 초과·로그 정체·응답 확인을 제안합니다. 코드를 고친 실제 검증은 남아 있습니다. [통합 보고서 5-5절](../MISSION_REPORT.md#5-5-운영-환경-개선-제안-아직-구현하지-않음)·[7절](../MISSION_REPORT.md#7-코드-수준의-개선-제안) |

더 많은 질문과 근거는 [평가 체크리스트 참고 질문](peer-review-checklist.md#reference-questions)에 있습니다. AI 사전평가 #5·#15는 순환 대기 실행 경로 확인에 불충분하다는 평가로 미통과 상태입니다.

<a id="step-7"></a>
<a id="step-7-스케줄링-알고리즘-추론-1분"></a>
## STEP 7. 선택 학습 — 스케줄링 추론 (보너스)

로그 타임스탬프와 실행 순서를 분석해 Round-Robin/FCFS/Priority 중 스케줄링 알고리즘을 추론하고 장단점 및 적합 서비스 유형을 정리한다. (작성)

기록으로 앱 안 작업들이 어떤 순서로 교체되는지 살펴봅니다.

**기록(앱 실행 없음)**

```bash
sed -n '/=== m13-cpu-occ30/,/All tasks completed/p' docs/evidence/m1.2-m1.4/scheduler-bonus.txt | cut -d' ' -f2-
```

기존 실측에서 A→B→C가 약 100ms씩 번갈아 진행하고 40%·80%에서 Preempted(중단 뒤 차례 넘김), Resumed(재개) 후 100% 완료했습니다. [실측 출처](evidence/m1.2-m1.4/scheduler-bonus.txt).

교대 실행 순서로부터 Round-Robin(정해진 시간 몫씩 교대)이 가장 잘 맞는다고 추론했습니다. 응답성·공정성에 유리하지만 전환 비용이 있습니다. FCFS(먼저 온 작업부터 끝까지 처리)는 단순하지만 긴 작업 뒤의 대기가 늘 수 있고, Priority(우선순위에 맞춰 처리)는 중요한 작업에 유리하지만 낮은 우선순위의 대기가 길어질 수 있습니다. 동일 우선순위 Priority 방식일 가능성은 남아 있으며 Linux 커널의 스케줄링 방식은 확인하지 못했습니다. [장단점과 적합 서비스](reports/bonus-scheduling.md).

정상 실행도 했다면 선택적으로 B에서 이번 R의 로그를 읽습니다.

**터미널 B**

```bash
runlog "$R" | grep -E '\[Scheduler\]|\[Thread-[ABC]\]' | cut -d' ' -f2-
```

관련 스토리: [SQ-1 실행 순서 읽기](https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=SQ-1) · [SQ-2 세 방식의 시간축](https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=SQ-2) · [SQ-3 어울리는 서비스](https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=SQ-3)

<a id="마지막-정리"></a>
## 마지막 정리 (실시간 필수)

실시간 경로로 진행했다면 B(게스트)에서 반드시 실행합니다.
**터미널 B**
```bash
pgrep -af '^/opt/agent-app/agent-leak-app'; echo "pgrep 종료 코드=$?"
ss -H -ltn 'sport = :15034'; echo "ss 종료 코드=$?"
echo "이번 실행 수=${#RUNS[@]}"
for d in "${RUNS[@]}"; do echo "$d: $(val worker_left_running "$d")"; done
```

**Mac**
```bash
lsof -nP -iTCP:15034 -sTCP:LISTEN; echo "lsof 종료 코드=$?"
git status --short docs/evidence docs/reports
```

- 실험·Worker: 앱 목록이 비고 `pgrep 종료 코드=1`(찾은 것 없음), 출력 줄 수가 실제로 실행한 횟수와 같고 모두 `no`여야 합니다. `RUNS`에 누락된 실행은 A의 `records:` 경로의 `run.txt`로 따로 확인합니다.
- 포트: 목록이 비고 `ss 종료 코드=0`, `lsof 종료 코드=1`(찾은 것 없음)이어야 합니다. 다른 코드나 오류 문구가 나오면 확인하지 못한 것입니다.
- 증적: 게스트에 이번 실행 횟수만큼 새 `peer-*` 기록 디렉터리가 있고 저장소 증적·리포트 상태 출력은 비어 있어야 합니다.

프로세스가 남아 있으면 임의로 종료하지 말고 PID와 `run.txt`를 먼저 확인합니다. 시연 기록은 새 실험 결과이므로 기존 증적 파일에 섞지 않습니다. STEP 2 선택 실습을 했다면 그 임시 파일만 지우려면 B에서 `echo "$W"`가 `/tmp/b42-peer.…`인지 확인한 뒤 `sudo rm -r "$W"`를 실행합니다.

<a id="막혔을-때"></a>
## 문제 해결

오류가 나오면 [명령어 안내서의 막혔을 때](peer-review-command-guide.md#막혔을-때)를 확인합니다.
