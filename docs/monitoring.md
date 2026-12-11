# B4-2 관제 설계 — `monitor.sh` · `run-agent.sh` · `supervise.py` · `check-env.sh`

M1.1에서 만든 관제 도구의 동작, 기록 형식, 계산 기준을 정리한다. 이 문서의 수치 예시는 **합성 테스트 프로세스**(`tests/fake-agent.py`)로 얻은 것이다. 제공 `agent-leak-app`의 장애 실험 증거가 아니다.

## 1. 구성과 역할

| 파일 (게스트 배치 경로) | 역할 | 실행 계정 |
| --- | --- | --- |
| `bin/monitor.sh` (`/opt/agent-app/bin/monitor.sh`) | `health`(기본): B4-1 시스템 Health Check 그대로. `watch`: 프로세스 하나를 연속 관측해 CSV로 기록 | 누구나 (`watch`는 root일 때 정보가 가장 많음, `health`는 아래 주의) |
| `bin/run-agent.sh` (`/opt/agent-app/bin/run-agent.sh`) | 실험 1회 = 디렉터리 1개. 인자·허용 명령 검사 → 사전 검증 → 실험 디렉터리 → `supervise.py`로 넘김 | root (`sudo`) |
| `bin/supervise.py` (`/opt/agent-app/bin/supervise.py`) | 대상 실행(`agent-runner`), `watch` 동시 시작, 중지 요청 전달, `wait4`로 종료 방식 정확히 기록. `run-agent.sh`만 호출한다 | root → 대상은 `agent-runner` |
| `bin/check-env.sh` (`/opt/agent-app/bin/check-env.sh`) | 환경변수 누락·범위·공식값·경로·권한·실행 계정·포트 사전 검증. 키 내용은 출력하지 않음 | 누구나 (`--as USER`는 root) |
| `config/agent-app.env.example` (`/etc/default/agent-app`) | 경로 5개 + Health Check 식별 패턴. 실험값 3개는 넣지 않음(넣으면 오류) | — |
| `scripts/setup-lab.sh`, `scripts/guest-setup.sh` | `b4-2-lab` 재구성. 정해진 충돌(심볼릭 링크, 다른 바이너리·키, 조건에 안 맞는 실행 계정 등)은 바꾸기 전에 검사하고, 여러 번 실행해도 데이터를 지우지 않음. 키 누락·수정된 env 파일은 설치 뒤 마지막 사전 검증에서 보고 | Mac 사용자 / 게스트 root |
| `tests/fake-agent.py`, `tests/exec-fail-fixture`, `tests/monitor-selftest.sh` | 안전한 합성 부하, exec 실패 시험용 파일, 도구 자체 시험 | 게스트 root |

B4-1 `monitor.sh`(`Codyssey_B4-1@7657111`, blob `cacec63`)를 그대로 가져온 커밋 위에 B4-2 변경을 얹었다. `health` 모드의 판정·로그 형식·종료 코드는 B4-1과 같다. B4-1 저장소는 바꾸지 않았다.

**`health`를 일반 사용자로 실행할 때:** B4-2 배치에서 `/var/log/agent-app`은 `agent-runner` 소유 0755다. 그래서 일반 사용자는 `monitor.log`에 기록을 덧붙일 수 없다(`ERROR LOG`, 다른 문제가 없으면 종료 코드 2). `sudo`로 실행하거나 `MONITOR_LOG_FILE=<쓸 수 있는 파일>`을 지정한다.

### 1-1. 상세 구조도

README의 간단한 구조도를 파일·경로 단위로 펼친 그림이다(2026-12-11 README에서 옮김). 실선은 실행·기록, 점선은 `/proc` 읽기(관측)다.

```mermaid
flowchart TB
    subgraph MAC["macOS 호스트 (교육장 Intel Mac)"]
        REPO["이 저장소<br/>bin/ · scripts/ · config/ · tests/"]
        DOCS["docs/evidence/ 발췌<br/>docs/reports/ 리포트"]
        subgraph ORB["OrbStack 2.2.1"]
            subgraph LAB["Ubuntu 24.04.5 · b4-2-lab · x86_64"]
                RA["run-agent.sh (root)<br/>인자·허용 명령 검사"]
                CE["check-env.sh<br/>실행 전 조건 검증"]
                SV["supervise.py (root)<br/>실행·중지·종료 방식 기록"]
                subgraph APP["제공 프로그램 agent-leak-app · 실행 계정 agent-runner"]
                    P["부모 프로세스<br/>nice 0 · RSS 약 2 MB"]
                    W["worker 자식 프로세스<br/>nice 10 · 0.0.0.0:15034 LISTEN"]
                end
                M1["monitor.sh watch<br/>(부모)"]
                M2["monitor.sh watch<br/>(worker)"]
                LOG[("앱 로그<br/>/var/log/agent-app/")]
                EXP[("실험 기록<br/>/var/lib/agent-lab/experiments/")]
            end
        end
    end
    REPO -- "setup-lab.sh로 배치" --> RA
    RA --> CE
    RA --> SV
    SV -- "agent-runner로 실행" --> P
    P -- "자식 생성" --> W
    SV -- "시작" --> M1
    SV -- "worker 발견 시 시작" --> M2
    M1 -. "/proc 읽기" .-> P
    M2 -. "/proc 읽기" .-> W
    APP -- "앱이 직접 기록" --> LOG
    M1 -- "proc.csv · threads.csv" --> EXP
    M2 -- "worker/proc.csv · threads.csv" --> EXP
    SV -- "run.txt · 표준 출력 · 로그 사본" --> EXP
    EXP -- "사람이 검토해 발췌만 복사" --> DOCS
```

## 2. 게스트 배치 구조

| 경로 | 소유자:그룹 | mode | 비고 |
| --- | --- | --- | --- |
| `/opt/agent-app` (`AGENT_HOME`) | root:root | 0755 | 실행 계정은 쓰기 불가 |
| `/opt/agent-app/agent-leak-app` | root:agent-runner | 0750 | 제공 x86-64 바이너리. SHA-256 대조 후 설치, 다르면 덮어쓰지 않음 |
| `/opt/agent-app/bin/` | root:root | 0755 | `monitor.sh`, `run-agent.sh`, `supervise.py`, `check-env.sh` |
| `/opt/agent-app/upload_files` (`AGENT_UPLOAD_DIR`) | agent-runner:agent-runner | 0750 | 실행 계정 읽기·쓰기 |
| `/opt/agent-app/api_keys` (`AGENT_KEY_PATH`) | root:agent-runner | 0750 | `secret.key`가 들어 있는 **디렉터리**. 실행 계정은 들어가기·읽기만 |
| `/opt/agent-app/api_keys/secret.key` | root:agent-runner | 0640 (강제) | 저장소 밖 파일에서 전달. 내용은 어디에도 출력·기록하지 않음 |
| `/var/log/agent-app` (`AGENT_LOG_DIR`) | agent-runner:agent-runner | 0755 | 앱이 쓰고, 학습자는 sudo 없이 읽음 |
| `/var/lib/agent-lab/experiments` | root:root | 0755 | `run-agent.sh` 실험 기록 |
| `/opt/agent-lab/tests` | root:root | 0755 | 합성 테스트 도구. 승인 없이 실행할 수 있는 유일한 위치 |

실행 계정 `agent-runner`는 B4-2 전용 시스템 계정이다(로그인 셸 `nologin`, 자기 그룹 외 보조 그룹 없음, sudo 아님). `guest-setup.sh`와 `check-env.sh --as`가 이 조건을 확인한다. 이미 있는 계정이 조건에 맞지 않으면 고치지 않고 멈춘다. B4-1의 `agent-admin`/`agent-dev`/`agent-test`, `agent-common`/`agent-core`, ACL, SSH, UFW 구성은 만들지 않았다.

## 3. 환경변수

`/etc/default/agent-app`에는 공식 경로 값만 둔다. `check-env.sh`는 이 파일을 **실행하지 않고 해석**한다. 허용 키만 읽고, 따옴표·`export`·`$` 확장은 지원하지 않는다. 오류 메시지에 사용자 입력값을 넣을 때는 출력 가능한 문자만 남기고 80자로 자른다.

| 변수 | 검증 규칙 |
| --- | --- |
| `AGENT_HOME` | `/opt/agent-app`과 정확히 일치 |
| `AGENT_PORT` | `15034`와 정확히 일치. 실행 전 해당 포트가 LISTEN 중이면 오류 |
| `AGENT_UPLOAD_DIR` | `$AGENT_HOME/upload_files`와 일치, 디렉터리 |
| `AGENT_KEY_PATH` | `$AGENT_HOME/api_keys`와 일치, 디렉터리(키 파일 경로가 아님). 안의 `secret.key`는 비어 있지 않고 root:실행그룹 0640 |
| `AGENT_LOG_DIR` | `/var/log/agent-app`와 일치, 디렉터리 |
| `MEMORY_LIMIT` | 0으로 시작하지 않는 정수 50–512 |
| `CPU_MAX_OCCUPY` | 0으로 시작하지 않는 정수 10–100 |
| `MULTI_THREAD_ENABLE` | 정확히 `true` 또는 `false` |

실험값 3개는 실험마다 바뀐다. 그래서 env 파일에 두지 않는다(있으면 오류). `run-agent.sh`는 실행마다 `--set`으로 세 값을 **각각 한 번씩** 받는다. 하나라도 빠지면 65, 같은 키를 두 번 주면 64로 끝난다. `--as agent-runner`는 실행 계정이 실제로 바이너리 실행, 업로드·로그 디렉터리 읽기·쓰기, 키 읽기를 할 수 있는지 확인한다. 바이너리·`AGENT_HOME`·키를 고칠 수 없다는 것도 확인한다.

## 4. `monitor.sh watch` 기록 형식

실행 1회마다 새 디렉터리에 세 파일을 배타적으로 만든다(`noclobber`). 이미 같은 파일이 있으면 덮어쓰지 않고 종료 코드 2로 멈춘다. 쓰기에 실패하면(디스크 가득 참 등) `WRITE_ERROR`를 남기고 종료 코드 2로 끝난다. 기록이 불완전하다는 뜻이다.

**proc.csv** (표본 1개 = 1행)

| 열 | 뜻 |
| --- | --- |
| `ts`, `epoch_ms` | 측정 시각(벽시계, 로컬 ISO-8601, ms, UTC 오프셋)과 Unix ms. 앱 로그 줄과 맞출 때 쓴다 |
| `elapsed_s` | 관측 시작 후 경과 초. **단조 시계**(`/proc/uptime`, 10 ms 해상도)라 시계가 바뀌어도 거꾸로 가지 않는다 |
| `pid`, `start_time` | 대상 PID와 프로세스 시작 시각 |
| `state` | `/proc/PID/stat` 상태 (`R` 실행, `S` 대기, `D` 디스크 대기, `Z` 좀비 등) |
| `proc_cpu_pct` | 대상 프로세스 CPU 사용률. 기준은 아래 5절 |
| `sys_cpu_pct`, `ncpu` | 시스템 전체 CPU 사용률과 온라인 CPU 수 |
| `rss_kib`, `vmsize_kib` | `VmRSS`, `VmSize` (KiB) |
| `threads` | 스레드 수 (`Threads`) |
| `vol_ctxt`, `nonvol_ctxt` | 누적 자발적·비자발적 문맥 교환 횟수. 멈춤(대기) 구간에서 증가가 멈추는지 볼 때 쓴다 |
| `mem_total_kib`, `mem_avail_kib`, `swap_total_kib`, `swap_free_kib` | 시스템 메모리·Swap |
| `port`, `listen`, `listen_owner` | 확인 포트, LISTEN 여부(`yes`/`no`/`error`), 소유 PID가 대상인지(`yes`/`no`/`unknown`/`na`) |

**threads.csv**: `ts, epoch_ms, pid, tid, comm, state, cpu_pct, wchan`. 표본마다 스레드 하나가 한 행이다. `wchan`은 커널이 보여 주는 대기 지점 이름이다(예: `futex_wait`). `comm`과 `wchan`의 쉼표·큰따옴표·제어 문자는 `_`로 바꾸어 열 수가 항상 8개다. 스레드별 CPU 이력은 TID와 스레드 시작 tick을 함께 키로 쓴다. 그래서 같은 TID 번호가 다른 스레드에 다시 쓰여도 이전 스레드 값과 섞이지 않는다. 스레드의 첫 행은 `cpu_pct`가 비어 있다.

**events.log**: `WATCH_START`(PID, 시작 tick, 시작 시각, 식별 방법, 실행 파일, 간격, CLK_TCK, CPU 수), `TARGET_GONE`(마지막으로 본 시각, 처음 못 본 시각), `TARGET_EXITED`(좀비 상태로 관측), `PID_REUSED`, `CLOCK_ADJUST`(벽시계 변화가 단조 시계와 50 ms 넘게 다름), `WRITE_ERROR`, `WATCH_END`(사유, 표본 수, 쓰기 오류 여부).

## 5. CPU 사용률 기준 — 두 값을 섞지 않는다

| 값 | 계산 | 100의 뜻 |
| --- | --- | --- |
| `proc_cpu_pct` | `100 × Δ(utime+stime, 모든 스레드) ÷ (CLK_TCK × Δ경과초)` | **CPU 코어 1개를 꽉 쓴 상태**. 여러 스레드가 동시에 돌면 100을 넘는다 (`top`의 `%CPU`와 같은 기준) |
| `sys_cpu_pct` | `100 × (Δtotal − Δidle) ÷ Δtotal` (`/proc/stat` 첫 줄, idle = idle+iowait) | **머신의 모든 CPU가 바쁜 상태**. 최대 100 (Health Check와 같은 식) |
| threads.csv `cpu_pct` | `proc_cpu_pct`와 같은 식을 TID 하나에 적용 | 코어 1개 |

Δ경과초는 벽시계 차이를 쓴다. 단, 단조 시계 차이와 50 ms 넘게 다르면(시계 조정) 단조 시계 차이를 쓰고 `CLOCK_ADJUST`를 남긴다.

합성 테스트에서 단일 스레드 바쁜 루프 구간의 값은 `proc_cpu_pct` 약 100, `sys_cpu_pct` 약 17이었다(CPU 6개 중 1개). 같은 부하를 두 기준으로 본 것이다. 다른 프로세스와 비교하거나 `CPU_MAX_OCCUPY`와 대조할 때는 어느 기준인지 먼저 적는다. 앱 내부 Watchdog이 어느 기준을 쓰는지는 관찰 전까지 **미확인**이다.

해상도 한계가 있다. 커널 CPU 시간은 `CLK_TCK`(100 Hz) 단위다. 0.5초 간격이면 표본당 50 tick이고, ±1 tick이 약 ±2%다. 그래서 단일 스레드가 100.43처럼 100을 조금 넘게 보일 수 있다. 대상과 TID의 첫 표본은 직전 값이 없어 비워 둔다.

## 6. 메모리 — RSS와 앱 내부 값은 같다고 가정하지 않는다

`rss_kib`는 커널이 본 상주 메모리(`VmRSS`)다. 앱의 MemoryGuard가 무엇을 재는지(RSS, 힙 할당량, 자체 카운터 등)는 공개되어 있지 않다. 디컴파일하지 않으므로 앱 로그에 찍힌 값과 RSS를 **같은 시간축에 나란히 놓고 비교**만 한다. 둘이 다르면 다른 대로 기록한다. `run.txt`의 `ru_maxrss_kib`는 커널이 종료 시 알려 준 최대 RSS다. 표본 사이의 짧은 최고점도 잡힌다. 게스트에는 Swap 16 GiB가 있어서 커널 OOM 전에 Swap이 쓰일 수 있다. 그래서 `swap_free_kib`를 함께 남긴다.

MemoryGuard 자체 종료와 커널 OOM killer는 `run.txt`로 구별한다. 앱이 스스로 끝내면 `exit_kind=exit`와 `exit_code`가 남는다. SIGKILL로 죽으면 `exit_kind=signal signal=KILL`이 남는다. 래퍼가 보내지 않은 신호면 `wrapper_sent=none`이다. 커널 OOM killer라는 판단은 커널 로그(`dmesg`/`journalctl -k`)로 확인해야 한다. `run.txt`만으로 단정하지 않는다.

## 7. 대상 식별·PID 재사용 방지·종료 감지

- `supervise.py`는 대상의 부모다. 회수(`wait4`)하기 전까지는 PID가 다른 프로세스에 재사용될 수 없다. 시작 직후 pidfd를 열고 시작 tick(`/proc/PID/stat` 22번째 필드)을 읽어 `watch --start-ticks`로 넘긴다. 래퍼가 보내는 신호는 모두 pidfd로 보낸다.
- `watch`는 표본마다 시작 tick을 확인한다. 값을 모두 읽은 뒤 한 번 더 확인하고 나서 행을 쓴다. 그래서 다른 프로세스의 값이 행에 섞이지 않는다. 같은 PID 번호가 다른 프로세스에 재사용되면 `PID_REUSED`를 남기고 멈춘다.
- **시험 범위:** 자체 시험으로 확인한 것은 "시작 시 tick 불일치 거부"다. 관측 도중의 PID 재사용은 PID를 한 바퀴 돌려야 해서 안전하게 재현할 수 없다. 이 경로는 코드 검토로만 확인했다.
- `--exe PATH`는 정규식이 아니라 실행 파일 경로가 **정확히 일치**하는 프로세스 하나만 받는다. 둘 이상이면 거부한다. root가 아니면 다른 사용자 프로세스의 `exe` 링크를 읽을 수 없어 `argv[0]`으로 비교하고, 식별 방법을 `events.log`에 남긴다.
- **종료 시각:** `watch`의 소멸 시각은 표본 간격 해상도다. 실제 종료는 `last_seen`과 `first_missing` 사이에 있다. `run.txt`의 `end_ts`·`end_epoch_ms`는 `supervise.py`가 pidfd로 종료를 통지받은 시각이다. 커널이 종료를 표시한 직후이므로 실제 종료 시각에 가장 가까운 값이다(정확한 커널 시각 자체는 아니다). `watch`와 `supervise.py`는 종료를 따로 관측한다. 그래서 자체 시험은 "마지막 살아 있는 표본 ≤ 래퍼 종료 시각 ≤ 처음 못 본(또는 좀비) 표본 + 간격 1개(0.5초)"로 확인했다. 간격 1개의 여유는 두 관측의 순서가 보장되지 않기 때문이다. `duration_ms`는 단조 시계로 잰 실행 시간이다.
- `start_time`은 부팅 시각(`btime`, 1초 단위)에 시작 tick을 더한 값이라 최대 약 1초 오차가 있다. 식별용이며, 정밀 시각은 `run.txt`의 `start_epoch_ms`를 쓴다.
- root가 아닌 사용자가 `watch`를 쓰면 다른 사용자 소켓의 소유 PID를 볼 수 없다. 그래서 `listen_owner`가 `unknown`이 된다.

## 8. 실행 래퍼 `run-agent.sh` + `supervise.py`

1. **인자 검사:** 이름, `--interval`(0.2–60, 소수 둘째 자리까지 — `watch`와 같은 규칙을 시작 전에 확인), `--max-runtime`, 절대 경로. 실패하면 64.
2. **허용 명령(단계 승인 장치):** 명령 경로의 실제 위치(`readlink -e`)로 판단한다. `--approved-app-run`이 없으면 배포된 합성 도구 `/opt/agent-lab/tests/fake-agent.py`와 `exec-fail-fixture`만 실행한다(경로의 모든 요소가 root 소유, 그룹·기타 쓰기 불가). 제공 앱은 심볼릭 링크나 하드 링크로 불러도 거부한다. `--approved-app-run`이 있으면 제공 앱 `/opt/agent-app/agent-leak-app`만 허용한다. 그 밖의 명령은 66으로 거부한다(`/usr/bin/env 앱`처럼 감싼 실행 포함). 도구·env 파일 경로는 고정되어 있다. 환경변수(`B42_*` 등)로 바꿀 수 없다.
3. **사전 검증:** 실험값 3개 `--set` 확인, `check-env.sh --as agent-runner --emit`. 실패하면 아무것도 시작하지 않고 65로 끝낸다.
4. `/var/lib/agent-lab/experiments/<YYYYmmddTHHMMSS>-<이름>/`을 만든다. 이미 있으면 멈춘다(70). 여기에 `preflight.txt`, `run.txt`, `app.stdout.log`, `app.stderr.log`, `watch.stdout.log`, `proc.csv`, `threads.csv`, `events.log`, 실행 전후 앱 로그 디렉터리 목록, 종료 후 앱 로그 사본(`app-logs/`)이 남는다.
5. **실행(`supervise.py`):** 신호 처리기를 fork 전에 설치한다. no_new_privs를 켜고, 대상을 `agent-runner`의 uid·gid·그룹으로 실행한다. 대상은 **자기 프로세스 그룹**에서 돌고, 작업 디렉터리는 `AGENT_HOME`, 표준입력은 `/dev/null`이다. 환경은 깨끗하게 비우고 `PATH LANG HOME USER LOGNAME`과 공식 변수 8개만 넣는다. exec이 실패하면(인터프리터 없음, 권한 없음) 아무것도 실행되지 않은 것이다. 이때는 `exec_error`를 남기고 70으로 끝낸다. 대상의 종료 코드 126/127과 섞이지 않는다.
6. **중지:** 터미널의 Ctrl-C는 래퍼만 받는다(대상은 다른 프로세스 그룹). 래퍼가 받은 SIGINT·SIGTERM·SIGHUP과 `--max-runtime`은 모두 같은 방식으로 처리한다. 대상에게 SIGTERM을 보내고, 10초 뒤에도 살아 있으면 SIGKILL을 보낸다. SIGTERM은 대상에게만 보낸다. SIGKILL은 아래 8-1의 worker에게도 보낸다.
7. **종료 기록(`wait4`):** `exit_kind=exit` + `exit_code` 또는 `exit_kind=signal` + `signal`(+`core_dumped`). 그래서 스스로 `exit(143)`한 경우와 SIGTERM으로 죽은 경우가 구별된다. `exit(137)`과 SIGKILL도 구별된다. `wrapper_sent`(`none`/`TERM`/`TERM,KILL`: 래퍼가 보낸 신호의 기록. 대상을 실제로 끝낸 원인의 증명은 아니다), `stop_reason`(`none`/`operator_INT`/`operator_TERM`/`operator_HUP`/`max_runtime`), `kill_escalated_ts`, `ru_maxrss_kib`, `ru_utime_s`, `ru_stime_s`를 함께 남긴다.
8. **관측 결과는 따로:** 대상이 끝난 뒤 `watch`에 간격+5초를 준다. 그래도 끝나지 않으면 SIGTERM, 5초 뒤 SIGKILL을 보낸다. `watch_exit`, `watch_stopped_by_wrapper`, `watch_end_reason`, `watch_ended_early_ts`(대상보다 먼저 끝남), `observation=complete|incomplete`를 남긴다. 관측 실패는 대상의 종료 상태를 바꾸지 않는다. 대신 `WARNING observation is incomplete`를 출력한다.
9. **앱 로그 사본:** 로그 디렉터리는 실행 계정이 쓸 수 있다. 그래서 일반 파일만 복사하고 심볼릭 링크·특수 파일은 따라가지 않는다(`O_NOFOLLOW`, 연 뒤 다시 확인). `app-logs/` 디렉터리는 복사하는 동안 root 0700이고, 끝나면 원본 로그 디렉터리의 소유자·권한을 따른다(원본 디렉터리에 ACL이 있거나 물려받은 ACL을 지울 수 없으면 root 0700 유지). 사본은 원본의 소유자와 권한을 그대로 유지한다. 이번 실행이 만들다가 실패한 사본만 지우고 `app_logs_failed`로 센다. 원본에 ACL이 있거나 확인할 수 없으면, 또는 사본이 물려받은 ACL을 지울 수 없으면 root 0600으로 둔다. 권한을 넓히지 않는다. 이 단계의 오류는 `app_logs_error`로 남고 대상의 종료 상태를 바꾸지 않는다.
8-1. **worker 자식 프로세스 (M1.2 추가):** 제공 앱은 부모 프로세스가 자식 하나(worker, nice 10)를 만들고 실제 일(포트 LISTEN, 메모리·CPU·스레드)은 자식이 한다. 2026-12-04 첫 실행에서 `watch`가 부모(RSS 2 MB 고정)만 기록하는 것이 드러나 고쳤다. `supervise.py`는 시작 후 15초 동안 0.2초마다 대상의 첫 자식을 찾는다. 찾으면 pidfd를 열고 두 번째 `watch`를 `worker/`(`proc.csv`·`threads.csv`·`events.log`)에 남긴다. `run.txt`에는 `worker_pid`, `worker_start_ticks`, `worker_found_ts`, `worker_watch_*`, `worker_observation`을 기록한다. 후보는 pidfd를 연 상태에서 아직 살아 있고 부모가 대상일 때만 받아들인다(`/proc`에서 읽은 PID가 그 사이 재사용됐을 가능성 차단). 대상이 끝난 뒤 2초 안에 worker가 끝나지 않았으면 SIGKILL하고 종료를 5초까지 확인해 `worker_left_running=yes_killed`(확인)·`yes_already_gone`·`yes_kill_unconfirmed`로 남긴다(정상은 `no`). 래퍼에 예기치 않은 오류가 나도 worker를 SIGKILL한다. worker가 대상보다 먼저 끝나는 것은 정상이므로 `observation`은 바꾸지 않는다.
10. **종료 코드:** 대상이 실행됐으면 대상의 종료 코드를 돌려준다. 신호로 죽었으면 128+신호 번호다. 어느 쪽인지는 `run.txt`로 구별한다. 64 사용법 오류, 65 사전 검증 실패, 66 이 단계에서 허용되지 않은 명령, 70 래퍼 오류 또는 exec 실패.

## 9. 도구 자체 시험 결과 (합성 프로세스, 실험 증거 아님)

`tests/monitor-selftest.sh`를 `b4-2-lab`에서 root로 실행했다. 143개 항목이 모두 통과했다. 원문 출력은 [evidence/m1.1-monitor-selftest.txt](evidence/m1.1-monitor-selftest.txt)에 있다. M1.2에서 worker 감시를 추가한 뒤 다시 실행했다. 145/145 통과([evidence/m1.2-monitor-selftest.txt](evidence/m1.2-monitor-selftest.txt)). worker 시험 7개가 늘었고 5개가 빠졌다. 빠진 5개는 앱 로그 사본 시험이다. 이 시험은 `/var/log/agent-app`이 비어 있을 때만 돈다(기존 앱 데이터를 건드리지 않으려고). 첫 앱 실행 뒤 `agent_app.log`가 생겨 설계대로 건너뛰었다. worker 감시는 `fake-agent.py --child-sec`(자식 하나를 만드는 합성 도구)으로 시험했다: 자식 없음 → `worker_observation=none`, 자식 정상 종료 → 그 PID를 관측하고 `worker_left_running=no`, 자식이 남음 → `yes_killed`와 경고, 남은 프로세스 없음. 제공 앱 실행 14회(identity 검사 추가 전 코드)에서도 모두 `worker_observation=complete`, `worker_left_running=no`였다. `grep`·`pgrep`·`awk`로 하는 부정 검사(`없어야 한다`)는 보조 함수를 써서 종료 코드 1(일치 없음)이거나 파일을 읽고 빈 결과가 나왔을 때만 통과한다. 파일이 없거나 명령이 오류(2)를 내면 실패로 본다. 포트 확인은 `ss`가 성공해야 통과한다.

| 영역 | 확인한 내용 |
| --- | --- |
| 정상 식별 | `--exe` 단일 일치 PID 식별, 2개 일치 시 거부, root가 아닐 때 `argv[0]` 대체 식별 |
| PID·스레드 신원 | 시작 시 tick 불일치 거부(출력 디렉터리도 만들지 않음), 기록 PID와 CSV PID 일치, 스레드마다 첫 행 `cpu_pct` 비어 있음 |
| 승인·허용 명령 | 앱 직접·심볼릭 링크·`/usr/bin/env` 경유 거부, 테스트 위치 밖 명령과 같은 위치의 배포되지 않은 사본 거부, 승인 시 앱 외 명령 거부, `B42_*` 재정의 무시. 앱 미실행, 앱 로그 불변. 앱 경로를 넘기는 시험은 `--user nobody --max-runtime 1`도 함께 줘서, 승인 장치가 뚫려도 사전 검증(65)에서 멈추게 했다. 승인 시 앱 SHA-256 대조는 앱을 실행하지 않고는 끝까지 시험할 수 없어 코드 검토만 했다 |
| 종료 구분 | 자발적 `exit(143)` ↔ SIGTERM, 자발적 `exit(137)` ↔ SIGKILL(외부), SIGTERM 무시 시 10초 뒤 SIGKILL 단계 상승(11.0초), exec 실패 70, Ctrl-C·SIGTERM 중지 사유 |
| 관측·기록 실패 | 잘못된 `--interval`은 시작 전 거부, `watch` 강제 종료 시 앱 상태(0)와 `observation=incomplete`를 따로 기록, 간격 12초도 `watch`가 스스로 끝남, 가득 찬 파일 시스템에서 `WRITE_ERROR`·종료 코드 2, 실험 디렉터리가 가득 차 `run.txt`를 못 써도 SIGTERM 중지(143)와 경고, 남은 프로세스 없음 |
| CPU·RSS | CPU 구간 `proc_cpu_pct` 최대 약 100, 같은 구간 `sys_cpu_pct` 약 17, 96 MiB 구간 RSS 약 100 MiB 증가, `ru_maxrss_kib` 약 111,000 KiB |
| 스레드·CSV | 대기 스레드 3개 포함 TID 4개, 상태·CPU·`wchan`(`futex_wait`), 이름에 `,` `"` TAB이 있어도 열 8개 |
| 시간축 | `epoch_ms` 단조 증가, `elapsed_s` 감소 없음, 벽시계와 단조 시계 차이 0.1초 이하, 0.5초 간격 중앙값 약 500 ms, 래퍼 종료 시각이 마지막 살아 있는 표본 이후, 처음 못 본 표본 + 간격 1개 이내 |
| 최소 권한 | 실행 중 대상의 uid·gid `agent-runner`, 보조 그룹 없음, `NoNewPrivs 1`, 권한(capability) 0, 별도 프로세스 그룹, 환경변수 13개만 |
| 사전 검증 | 범위 밖·형식 오류·누락·중복 `--set`·env 파일의 실험값·공식값 불일치·쓰기 가능한 env 파일·권한 없는 계정·로그인 셸과 보조 그룹이 있는 계정·키 그룹 불일치, 오류 메시지의 제어 문자 제거 |
| 기록 보호 | 앱 로그 사본이 원본 소유자·권한(agent-runner 640) 유지, 로그 디렉터리의 심볼릭 링크 미복사, 비 UTF-8 파일 이름도 오류 없이 목록·복사, 어떤 기록에도 키 내용 없음, `run.txt` 값 잘림 없음 |
| 정리 | 테스트·관측 프로세스 잔존 없음, 임시 디렉터리 삭제, 15034 해제 |
| Health 모드 | 앱이 없을 때 B4-1과 같은 `UNHEALTHY`(1), 공식 한 줄 형식 유지, 운영 `monitor.log`를 건드리지 않음 |
