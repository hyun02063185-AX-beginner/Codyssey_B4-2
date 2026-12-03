# B4-2 관제 설계 — `monitor.sh` · `run-agent.sh` · `check-env.sh`

M1.1에서 만든 관제 도구의 동작, 기록 형식, 계산 기준을 정리한다. 이 문서의 수치 예시는 **합성 테스트 프로세스**(`tests/fake-agent.py`)로 얻은 것이다. 제공 `agent-leak-app`의 장애 실험 증거가 아니다.

## 1. 구성과 역할

| 파일 (게스트 배치 경로) | 역할 | 실행 계정 |
| --- | --- | --- |
| `bin/monitor.sh` (`/opt/agent-app/bin/monitor.sh`) | `health`(기본): B4-1 시스템 Health Check 그대로. `watch`: 프로세스 하나를 연속 관측해 CSV로 기록 | 누구나 (`watch`는 root일 때 정보가 가장 많음) |
| `bin/run-agent.sh` (`/opt/agent-app/bin/run-agent.sh`) | 실험 1회 = 디렉터리 1개. 사전 검증 → 실행 → `watch` 동시 시작 → 종료 코드·시각 기록 | root (`sudo`), 대상은 `agent-runner`로 실행 |
| `bin/check-env.sh` (`/opt/agent-app/bin/check-env.sh`) | 환경변수 누락·범위·공식값·경로·권한·포트 사전 검증. 키 내용은 출력하지 않음 | 누구나 (`--as USER`는 root) |
| `config/agent-app.env.example` (`/etc/default/agent-app`) | 경로 5개 + Health Check 식별 패턴. 실험값 3개는 넣지 않음 | — |
| `scripts/setup-lab.sh`, `scripts/guest-setup.sh` | 새 Mac에서 재구성. 여러 번 실행해도 데이터를 지우지 않음 | Mac 사용자 / 게스트 root |
| `tests/fake-agent.py`, `tests/monitor-selftest.sh` | 안전한 합성 부하와 도구 자체 시험 | 게스트 root |

B4-1 `monitor.sh`(`Codyssey_B4-1@7657111`, blob `cacec63`)를 그대로 가져온 커밋 위에 B4-2 변경을 얹었다. `health` 모드의 판정·로그 형식·종료 코드는 B4-1과 같다. B4-1 저장소는 바꾸지 않았다.

## 2. 게스트 배치 구조

| 경로 | 소유자:그룹 | mode | 비고 |
| --- | --- | --- | --- |
| `/opt/agent-app` (`AGENT_HOME`) | root:root | 0755 | 실행 계정은 쓰기 불가 |
| `/opt/agent-app/agent-leak-app` | root:agent-runner | 0750 | 제공 x86-64 바이너리. SHA-256 대조 후 설치, 다르면 덮어쓰지 않음 |
| `/opt/agent-app/bin/` | root:root | 0755 | `monitor.sh`, `run-agent.sh`, `check-env.sh` |
| `/opt/agent-app/upload_files` (`AGENT_UPLOAD_DIR`) | agent-runner:agent-runner | 0750 | 실행 계정 읽기·쓰기 |
| `/opt/agent-app/api_keys` (`AGENT_KEY_PATH`) | root:agent-runner | 0750 | 실행 계정은 들어가기·읽기만 |
| `/opt/agent-app/api_keys/secret.key` | root:agent-runner | 0640 | 저장소 밖 파일에서 전달. 내용은 어디에도 출력·기록하지 않음 |
| `/var/log/agent-app` (`AGENT_LOG_DIR`) | agent-runner:agent-runner | 0755 | 앱이 쓰고, 학습자는 sudo 없이 읽음 |
| `/var/lib/agent-lab/experiments` | root:root | 0755 | `run-agent.sh` 실험 기록 |
| `/opt/agent-lab/tests` | root:root | 0755 | 합성 테스트 도구 |

실행 계정 `agent-runner`는 B4-2 전용 시스템 계정이다(로그인 셸 `nologin`, sudo 그룹 아님). B4-1의 `agent-admin`/`agent-dev`/`agent-test`, `agent-common`/`agent-core`, ACL, SSH, UFW 구성은 만들지 않았다.

## 3. 환경변수

`/etc/default/agent-app`에는 공식 경로 값만 둔다. `check-env.sh`는 이 파일을 **실행하지 않고 해석**한다. 허용 키만 읽고, 따옴표·`export`·`$` 확장은 지원하지 않는다.

| 변수 | 검증 규칙 |
| --- | --- |
| `AGENT_HOME` | `/opt/agent-app`과 정확히 일치 |
| `AGENT_PORT` | `15034`와 정확히 일치. 실행 전 해당 포트가 LISTEN 중이면 오류 |
| `AGENT_UPLOAD_DIR` | `$AGENT_HOME/upload_files`와 일치, 디렉터리 |
| `AGENT_KEY_PATH` | `$AGENT_HOME/api_keys`와 일치, 디렉터리. 안에 `secret.key` 존재·비어 있지 않음·다른 사용자 접근 불가 |
| `AGENT_LOG_DIR` | `/var/log/agent-app`와 일치, 디렉터리 |
| `MEMORY_LIMIT` | 0으로 시작하지 않는 정수 50–512 |
| `CPU_MAX_OCCUPY` | 0으로 시작하지 않는 정수 10–100 |
| `MULTI_THREAD_ENABLE` | 정확히 `true` 또는 `false` |

실험값 3개는 아직 정하지 않았으므로 파일에 넣지 않는다. 실행할 때마다 `run-agent.sh --set KEY=VALUE`로 준다. 세 값이 없으면 실행하지 않는다. `--as agent-runner`는 실행 계정이 실제로 바이너리 실행, 업로드·로그 디렉터리 읽기·쓰기, 키 읽기를 할 수 있는지 확인한다. 바이너리·`AGENT_HOME`·키를 고칠 수 없다는 것도 확인한다.

## 4. `monitor.sh watch` 기록 형식

실행 1회마다 새 디렉터리에 세 파일을 만든다. 이미 같은 파일이 있으면 덮어쓰지 않고 종료 코드 2로 멈춘다.

**proc.csv** (표본 1개 = 1행)

| 열 | 뜻 |
| --- | --- |
| `ts`, `epoch_ms`, `elapsed_s` | 측정 시각(로컬 ISO-8601, ms, UTC 오프셋), Unix ms, 관측 시작 후 경과 초 |
| `pid`, `start_time` | 대상 PID와 프로세스 시작 시각 |
| `state` | `/proc/PID/stat` 상태 (`R` 실행, `S` 대기, `D` 디스크 대기, `Z` 좀비 등) |
| `proc_cpu_pct` | 대상 프로세스 CPU 사용률. 기준은 아래 5절 |
| `sys_cpu_pct`, `ncpu` | 시스템 전체 CPU 사용률과 온라인 CPU 수 |
| `rss_kib`, `vmsize_kib` | `VmRSS`, `VmSize` (KiB) |
| `threads` | 스레드 수 (`Threads`) |
| `vol_ctxt`, `nonvol_ctxt` | 누적 자발적·비자발적 문맥 교환 횟수. 멈춤(대기) 구간에서 증가가 멈추는지 볼 때 쓴다 |
| `mem_total_kib`, `mem_avail_kib`, `swap_total_kib`, `swap_free_kib` | 시스템 메모리·Swap |
| `port`, `listen`, `listen_owner` | 확인 포트, LISTEN 여부(`yes`/`no`/`error`), 소유 PID가 대상인지(`yes`/`no`/`unknown`/`na`) |

**threads.csv**: `ts, epoch_ms, pid, tid, comm, state, cpu_pct, wchan`. 표본마다 스레드 하나가 한 행이다. `wchan`은 커널이 보여 주는 대기 지점 이름이다(예: `futex_wait`).

**events.log**: `WATCH_START`(PID, 시작 tick, 시작 시각, 식별 방법, 실행 파일, 간격, CLK_TCK, CPU 수), `TARGET_GONE`(마지막으로 본 시각, 처음 못 본 시각), `TARGET_EXITED`(좀비 상태로 관측), `PID_REUSED`, `WATCH_END`(사유, 표본 수).

## 5. CPU 사용률 기준 — 두 값을 섞지 않는다

| 값 | 계산 | 100의 뜻 |
| --- | --- | --- |
| `proc_cpu_pct` | `100 × Δ(utime+stime, 모든 스레드) ÷ (CLK_TCK × Δ경과초)` | **CPU 코어 1개를 꽉 쓴 상태**. 여러 스레드가 동시에 돌면 100을 넘는다 (`top`의 `%CPU`와 같은 기준) |
| `sys_cpu_pct` | `100 × (Δtotal − Δidle) ÷ Δtotal` (`/proc/stat` 첫 줄, idle = idle+iowait) | **머신의 모든 CPU가 바쁜 상태**. 최대 100 (Health Check와 같은 식) |
| threads.csv `cpu_pct` | `proc_cpu_pct`와 같은 식을 TID 하나에 적용 | 코어 1개 |

합성 테스트에서 단일 스레드 바쁜 루프 구간의 값은 `proc_cpu_pct` 100.00, `sys_cpu_pct` 17.00이었다(CPU 6개 중 1개). 같은 부하를 두 기준으로 본 것이다. 다른 프로세스와 비교하거나 `CPU_MAX_OCCUPY`와 대조할 때는 어느 기준인지 먼저 적는다. 앱 내부 Watchdog이 어느 기준을 쓰는지는 관찰 전까지 **미확인**이다.

해상도 한계가 있다. 커널 CPU 시간은 `CLK_TCK`(100 Hz) 단위다. 0.5초 간격이면 표본당 50 tick이고, ±1 tick이 약 ±2%다. 그래서 단일 스레드가 101.33처럼 100을 조금 넘게 보일 수 있다. 대상과 TID의 첫 표본은 직전 값이 없어 비워 둔다.

## 6. 메모리 — RSS와 앱 내부 값은 같다고 가정하지 않는다

`rss_kib`는 커널이 본 상주 메모리(`VmRSS`)다. 앱의 MemoryGuard가 무엇을 재는지(RSS, 힙 할당량, 자체 카운터 등)는 공개되어 있지 않다. 디컴파일하지 않으므로 앱 로그에 찍힌 값과 RSS를 **같은 시간축에 나란히 놓고 비교**만 한다. 둘이 다르면 다른 대로 기록한다. 게스트에는 Swap 16 GiB가 있어서 커널 OOM 전에 Swap이 쓰일 수 있다. 그래서 `swap_free_kib`를 함께 남긴다. MemoryGuard 자체 종료와 커널 OOM killer는 종료 코드·시그널(`run.txt`)과 앱 로그로 구별한다.

## 7. 대상 식별·PID 재사용 방지·종료 감지

- `run-agent.sh`는 대상을 `setpriv … env -i … 명령` 실행 체인으로 띄운다. 중간 프로세스가 없으므로 `$!`가 대상 PID 자체다. 시작 직후 `/proc/PID/stat` 22번째 필드(시작 tick)를 읽어 `watch --start-ticks`로 넘긴다.
- `watch`는 표본마다 시작 tick을 다시 확인한다. 같은 PID 번호가 다른 프로세스에 재사용되면 `PID_REUSED`를 남기고 멈춘다. 그 새 프로세스는 기록하지 않는다.
- `--exe PATH`는 정규식이 아니라 실행 파일 경로가 **정확히 일치**하는 프로세스 하나만 받는다. 둘 이상이면 거부한다. root가 아니면 다른 사용자 프로세스의 `exe` 링크를 읽을 수 없어 `argv[0]`으로 비교하고, 식별 방법을 `events.log`에 남긴다.
- 소멸 시각은 표본 간격 해상도로 기록한다. 실제 종료는 `last_seen`과 `first_missing` 사이에 있다. 정확한 종료 시각과 종료 코드는 `run-agent.sh`가 `wait`로 받아 `run.txt`에 남긴다(`exit_kind=exit|signal`). 128을 넘는 값은 셸 관례에 따라 128+시그널로 해석하며, 앱이 그 값으로 직접 종료했을 가능성은 메모로 남긴다.
- `start_time`은 부팅 시각(`btime`, 1초 단위)에 시작 tick을 더한 값이라 최대 약 1초 오차가 있다. 식별용이며, 정밀 시각은 `run.txt`의 `start_epoch_ms`를 쓴다.
- root가 아닌 사용자가 `watch`를 쓰면 다른 사용자 소켓의 소유 PID를 볼 수 없다. 그래서 `listen_owner`가 `unknown`이 된다.

## 8. 실행 래퍼 `run-agent.sh`

1. `check-env.sh --as agent-runner --emit`로 사전 검증한다. 실패하면 아무것도 시작하지 않고 종료 코드 65로 끝낸다.
2. 명령이 `$AGENT_HOME/agent-leak-app`이면 `--approved-app-run` 없이 거부한다(66). 단계 승인 장치다.
3. `/var/lib/agent-lab/experiments/<YYYYmmddTHHMMSS>-<이름>/`을 만든다. 이미 있으면 멈춘다. 여기에 `preflight.txt`, `run.txt`, `app.stdout.log`, `app.stderr.log`, `proc.csv`, `threads.csv`, `events.log`, 실행 전후 앱 로그 디렉터리 목록, 종료 후 앱 로그 사본(`app-logs/`)이 남는다.
4. 대상은 `agent-runner`로, 검증된 변수만 가진 깨끗한 환경에서, 작업 디렉터리 `AGENT_HOME`, 표준입력 `/dev/null`로 실행한다.
5. 터미널의 Ctrl-C는 래퍼만 받는다. 래퍼가 대상에게 SIGTERM을 보내고 10초 뒤에도 살아 있으면 SIGKILL을 보낸다. `--max-runtime`도 같은 방식이다. 멈춘 이유는 `stop_reason`(`self`/`operator_SIGINT`/`operator_SIGTERM`/`max_runtime`)으로 남는다. 비대화형 셸의 백그라운드 작업은 SIGINT를 무시한 채 시작한다. 그래서 대상이 Ctrl-C를 직접 받지 않는다는 점을 실험 해석에 반영한다.
6. 종료 코드: 대상이 실행됐으면 대상의 종료 상태를 그대로 돌려준다. 64 사용법 오류, 65 사전 검증 실패, 66 승인 없음, 70 래퍼 내부 오류.

## 9. 도구 자체 시험 결과 (합성 프로세스, 실험 증거 아님)

`tests/monitor-selftest.sh`를 `b4-2-lab`에서 root로 실행했다. 78개 항목이 모두 통과했다. 원문 출력은 [evidence/m1.1-monitor-selftest.txt](evidence/m1.1-monitor-selftest.txt)에 있다.

| 영역 | 확인한 내용 |
| --- | --- |
| 정상 식별 | `--exe` 단일 일치 PID 식별, 2개 일치 시 거부, root가 아닐 때 `argv[0]` 대체 식별 |
| PID 오인·재사용 | 시작 tick 불일치 시 거부(출력 디렉터리도 만들지 않음), 기록 PID와 CSV PID 일치 |
| CPU·RSS | CPU 구간 `proc_cpu_pct` 최대 약 100, 같은 구간 `sys_cpu_pct` 약 17, 96 MiB 할당 구간 RSS 약 100 MiB 증가 |
| 스레드 | 대기 스레드 3개 포함 TID 4개, 스레드별 상태·CPU·`wchan`(`futex_wait`) 기록 |
| 종료 감지 | `TARGET_GONE` 시간 창 안에 래퍼의 종료 시각, 종료 코드 3, 시간 초과·Ctrl-C 시 143/TERM과 중지 사유 |
| 로그·시간축 | `epoch_ms` 단조 증가, 0.5초 간격의 중앙값 500 ms |
| 잘못된 입력 | 대상 없음·잘못된 PID·옵션 충돌·간격 범위·알 수 없는 옵션·존재하지 않는 PID·기존 출력 디렉터리 |
| 사전 검증 | 범위 밖·형식 오류·누락·공식값 불일치·쓰기 가능한 env 파일·권한 없는 계정·승인 없는 앱 실행 거부(앱 미실행, 앱 로그 불변) |
| 정리 | 테스트 프로세스 잔존 없음, 임시 디렉터리 삭제, 15034 해제 |
| Health 모드 | 앱이 없을 때 B4-1과 같은 `UNHEALTHY`(1), 공식 한 줄 형식 유지, 운영 `monitor.log`를 건드리지 않음 |
