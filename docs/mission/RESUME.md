# RESUME — B4-2 / M1.1 앱 배치 및 프로세스 관제 구축 (WIP 체크포인트)

> **2026-12-03 21:40 KST WIP 중단.** Owner가 컴퓨터를 종료해야 해서 작업을 멈췄다. M1.1은 **미완료**다. Codex 검토 판정은 **REVISE 유지**이고, 아래 [체크포인트](#체크포인트-2026-12-03-wip-중단)부터 이어서 작업한다.

- 확인일 2026-12-03 · [Notion 미션 카드](https://app.notion.com/p/3d462d4e038081e4afddc74379e1602b) · [운영 표준 v1.3](https://app.notion.com/p/42962d4e03808166a75fd2f5383b0d9e)
- 작업 등급 L2 · **LEAD_AGENT Claude Code** · **REVIEW_AGENT Codex** (읽기 전용) · 대상 Machine `b4-2-lab`
- Repo / Branch / Base — `hyun02063185-AX-beginner/Codyssey_B4-2` / `feature/b42-app-monitoring` / `4e4895e` (M0.2 병합). HEAD·push는 아래 [커밋·push](#커밋push-및-다음-작업)
- 단계 M1.1 **(WIP, 미완료)** · **START_GATE = PARTIAL** (공식 원문 전문 보관 미해결, 변화 없음) · Mission Core **0/9 PASS** (항목 1 `미검증`) · 이후 게이트 미진행
- 실행 환경 macOS 15.7.7 x86_64 · OrbStack 2.2.1 · `b4-2-lab` Ubuntu 24.04.5 LTS x86_64 (bash 5.2.21, Python 3.12.3, CLK_TCK 100, CPU 6) · Herdr 0.9.5 · Claude Code 2.1.335 · Codex CLI 0.173.0. 사용 토큰 미측정.
- 이전 단계 기록: [M0.2 RESUME](https://github.com/hyun02063185-AX-beginner/Codyssey_B4-2/blob/4e4895ef9487a31ba238ed7dbb14caa1f46369d3/docs/mission/RESUME.md) (OrbStack 진단, 파일 전달, Owner·Agent 실측 비교)

## 체크포인트 (2026-12-03 WIP 중단)

### 커밋 구성 (`feature/b42-app-monitoring`)

| 커밋 | 내용 | 검증 상태 |
| --- | --- | --- |
| `4e2cc57` | B4-1 `monitor.sh` 원본 그대로 가져오기 | B4-1 blob `cacec63`과 동일 |
| `cd4518b` | M1.1 도구·스크립트·문서. **`b4-2-lab`에 배포되어 자체 시험 78/78을 통과한 버전** | 합성 프로세스 시험 통과. Codex 1차 검토 REVISE 미반영 |
| WIP 커밋 (이 RESUME를 포함한 커밋) | Codex 지적 5·6번을 `bin/monitor.sh`에 반영한 코드와 이 체크포인트 | **미시험·미배포**. `bash -n`만 통과. PASS 아님 |

### 완료

- `b4-2-lab` 앱 배치와 권한, `agent-runner` 계정, `/etc/default/agent-app`, 키(잠정값) 구성. 정적 사전 검증 OK. 제공 앱은 실행하지 않았다.
- 관제 도구 3종과 재구성 스크립트, 합성 시험 도구, 설계 문서, 실습 안내 작성. 배포본(`cd4518b`) 기준 자체 시험 78/78, 실습 안내 1–4절을 실제로 실행해 확인, 재구성 반복·충돌 거부 시험.

### 미완료

| Codex 지적 | 상태 | 남은 작업 |
| --- | --- | --- |
| 1 RESUME·Notion 상태 | 미반영 | Notion 카드에는 아직 "M0.2 병합 대기"로 표시되어 있다. **STOP/확인 필요**(Notion 수정은 이 작업 범위 밖). RESUME HEAD는 이 체크포인트로 갱신 |
| 2 승인 장치 우회 | 미반영 | 승인 없이 실행할 수 있는 명령을 `/opt/agent-lab/tests/` 합성 도구로 제한하고, 승인하면 제공 앱만 허용한다. `B42_*` 경로 재정의를 없앤다(검증기·관제기·env 경로 고정) |
| 3 종료 처리 | 미반영 | 계획: Python 감독기(`bin/supervise.py`)로 실행과 대기를 옮긴다. fork 전 신호 처리기 설치, 자식은 별도 프로세스 그룹, 직접 setgid/setuid/no_new_privs 후 exec, CLOEXEC 파이프로 exec 성공 확인, pidfd로 신호 전달(PID 재사용 방지), `wait4`로 exit/signal 정확 구분과 `ru_maxrss`. `exit(143)`과 SIGTERM, `exit(137)`과 OOM SIGKILL을 구분하는 것이 OOM 분석에 필요 |
| 4 관측 실패 처리 | 미반영 | 앱 시작 전에 `--interval`을 검증한다. 관측기 대기 시간을 간격+5초로 늘린다. 관측 실패와 앱 종료 상태를 따로 기록한다 |
| 5 표본 신원 재확인, 스레드 키 | **코드 반영, 미시험** | 값을 모두 읽은 뒤 시작 tick을 다시 확인하고 행을 쓴다. 스레드 CPU 이력 키는 TID+스레드 시작 tick |
| 6 시간·CSV | **코드 반영, 미시험** | `elapsed_s`·표본 일정·보조 CPU 분모에 `/proc/uptime`(단조) 사용, `CLOCK_ADJUST` 이벤트, comm·wchan 제어문자 정리, noclobber 배타 생성, 쓰기 오류 시 종료 코드 2. `--interval`은 소수 둘째 자리까지 |
| 7 배치 대상·재실행 | 미반영 | `b4-2-lab`만 허용하고 게스트 hostname을 확인한다. 바이너리·키·env 대상 링크와 충돌을 변경 전에 검사한다. 백업 이름에 PID를 넣는다. `apt-get update` 실패 시 중단한다 |
| 8 최소 권한·사전 검증 | 미반영 | 키 root:실행그룹 0640 강제, 기존 `agent-runner`의 셸·추가 그룹 확인, 실행마다 `--set` 3개 필수(env 파일 값으로 대체 금지), 오류 메시지의 값 정리 |
| 9 저장소·기록 보호 | 미반영 | ZIP·키의 실제 경로(`realpath`)로 저장소 밖인지 검사한다. `.gitignore`에 `proc.csv`·`threads.csv`·`events.log`·`run.txt`·`preflight.txt`·`experiments/`·`selftest/`·`watch-*/`를 추가하고 실습 안내 문구를 고친다. 앱 로그 사본의 `chmod a+rX`(권한 확대)를 없앤다 |
| 10 문서·시험 | 미반영 | `health`를 일반 사용자가 실행하면 로그를 쓸 수 없다(sudo 또는 `MONITOR_LOG_FILE`)는 점을 명시한다. PID 재사용 검증 범위를 "시작 시 tick 불일치 거부"로 좁힌다. 종료 시각 설명을 고친다. 시험의 `! grep` 계열은 종료 코드 1만 통과하게 한다 |

Codex 중단 시 요약(원문 취지): "REVISE 유지. 5·6번은 반영되었다고 보고됐으나 검토·시험 미완료. 재개 시 실제 HEAD·작업 트리와 WIP 기록을 대조한 뒤 5·6번 변경을 정적으로 확인하고, 승인 범위에서 합성 프로세스 회귀 시험을 할 것."

### 재개 순서 (다른 Mac 포함)

1. `git fetch && git switch feature/b42-app-monitoring && git log --oneline -4`로 HEAD가 이 WIP 커밋인지 확인한다.
2. 제공 ZIP을 다시 받고, 저장소 밖에 키 파일(한 줄, 0600)을 만든다. 값은 Owner 결정 1의 잠정값이고, 이 문서에는 적지 않는다.
3. `b4-2-lab` 상태를 확인한다(`orbctl list`). 새 Mac에서 Machine이 없으면 `scripts/setup-lab.sh --zip … --key-file … --create-machine`을 실행한다(이 경로는 아직 시험하지 않았다). 이 Mac의 기존 Machine이면 그대로 둔다.
4. **주의:** 지금 `scripts/setup-lab.sh`를 다시 실행하면 미시험 WIP `monitor.sh`가 게스트에 배포된다(기존 파일은 `/var/backups/agent-app/`에 백업된다). 시험된 버전이 필요하면 `git show cd4518b:bin/monitor.sh`를 쓴다.
5. 미완료 표 2→3→4→7→8→9→10 순서로 반영한다. 5·6번 코드를 정적으로 검토한다. `tests/monitor-selftest.sh`에 새 경우(자발적 `exit 143`과 SIGTERM 구분, SIGKILL 단계 상승, exec 실패, 허용 목록 밖 명령 거부)를 추가하고 전체 회귀 시험을 한다.
6. Codex 재검토 → PASS 후 커밋·push → GPT 검토 → Owner 승인. `main` 병합은 그 뒤에 한다.

### 중단 시점 상태 (실측)

- 게스트에 실행 중인 합성·관제·앱 프로세스 없음, tcp/15034 비어 있음, `/tmp/b42-*` 없음, `/var/lib/agent-lab/experiments` 비어 있음.
- 게스트 배포본: `check-env.sh`·`run-agent.sh`·`fake-agent.py`·`monitor-selftest.sh`는 `cd4518b`와 같다. `monitor.sh`는 `cd4518b` 버전(sha256 `1dc5fdf6…`)이고, WIP 버전(`22037928…`)은 배포하지 않았다.
- 시험 기록 `/var/lib/agent-lab/selftest/`(게스트 안, Git 밖)는 남겨 두었다. 도구 갱신 백업은 `/var/backups/agent-app/`에 있다.
- 호스트: 키 파일은 저장소 밖 0700 디렉터리에 있다. Herdr의 Codex 검토 pane은 검토를 중단한 idle 상태다.

## 범위

| 구분 | 내용 |
| --- | --- |
| 저장소 변경 | `bin/monitor.sh`(B4-1 원본 가져오기 커밋 + B4-2 `watch` 추가), `bin/run-agent.sh`, `bin/check-env.sh`, `config/agent-app.env.example`, `scripts/setup-lab.sh`, `scripts/guest-setup.sh`, `tests/fake-agent.py`, `tests/monitor-selftest.sh`, `docs/monitoring.md`, `docs/lab-guide.md`, `docs/evidence/m1.1-monitor-selftest.txt`, README, START, 이 파일, evidence |
| 게스트 변경 (`b4-2-lab`만) | 사용자·그룹 `agent-runner` 생성, `/opt/agent-app` 구조와 바이너리·키·도구 배치, `/etc/default/agent-app`, `/var/log/agent-app`, `/var/lib/agent-lab`, `/opt/agent-lab/tests`, 도구 갱신 시 백업 `/var/backups/agent-app/` |
| 보호 | B4-1 저장소·Machine 변경 없음(`--machine b4-lab` 거부 확인). 다른 Machine, 호스트 설정, OrbStack 버전, 포트 포워딩 변경 없음 |
| 저장소 밖 | 제공 ZIP(다운로드 폴더), 키 파일(호스트 사용자 홈 아래 저장소 밖 0700 디렉터리, 0600) |

## Linux 내부 변경 목록과 재구성 (`b4-2-lab`만)

| 변경 | 내용 | 다시 만드는 방법 |
| --- | --- | --- |
| 패키지 | `psmisc`, `file` (M0.2 설치, 재구성 스크립트가 없을 때만 설치) | `scripts/setup-lab.sh` |
| 계정 | 시스템 사용자·그룹 `agent-runner` (uid 999, 홈 `/var/lib/agent-runner`, 셸 `/usr/sbin/nologin`, sudo 그룹 아님) | 〃 (없을 때만 생성, 있으면 수정하지 않음) |
| 앱 디렉터리 | `/opt/agent-app`(root 0755), `bin/`(root 0755), `upload_files/`(agent-runner 0750), `api_keys/`(root:agent-runner 0750) | 〃 |
| 바이너리 | `/opt/agent-app/agent-leak-app` = 제공 `agent-leak-app-x86` (root:agent-runner 0750, sha256 `7e0a19cf…`) | 〃 (ZIP에서 다시 추출, 해시 대조) |
| 키 | `/opt/agent-app/api_keys/secret.key` (root:agent-runner 0640, 잠정값) | 〃 `--key-file` (저장소 밖 파일) |
| 환경 파일 | `/etc/default/agent-app` (root 0644) = `config/agent-app.env.example` | 〃 (다르면 유지하고 `.b42-new`로 저장) |
| 로그 | `/var/log/agent-app` (agent-runner 0755) | 〃 |
| 도구 | `/opt/agent-app/bin/{monitor,run-agent,check-env}.sh`, `/opt/agent-lab/tests/{fake-agent.py,monitor-selftest.sh}` (root 0755) | 〃 (다르면 백업 후 교체) |
| 기록 | `/var/lib/agent-lab/experiments`(비어 있음), `/var/lib/agent-lab/selftest/`(시험 기록), `/var/backups/agent-app/`(도구 백업) | 실험·시험 실행 시 생성 |
| 하지 않음 | B4-1 계정·그룹·ACL·SSH·UFW·cron·logrotate, 포트 포워딩, 다른 Machine 변경, 제공 앱 실행 | — |

## Owner 결정 (2026-12-03, M1.1 진행 중)

1. **`secret.key` 값:** B4-2 공식 테스트 지정 값은 Notion 카드와 저장소에서 찾지 못했다. B4-1 공개 문서에 공식 실습 문자열로 기록된 값을 **잠정 적용**한다. 값은 저장소와 문서에 적지 않는다. 앱 부팅 검사로 맞는지 확인하는 것은 다음 승인 단계다.
2. **실행 계정:** B4-2 전용 일반 사용자 `agent-runner`(sudo 없음, `nologin`)를 쓴다. 관제는 기본 게스트 사용자 또는 root(`sudo`)가 한다.

## 앱 배치와 권한 QA

[Agent 실측] `scripts/setup-lab.sh`로 배치했다. 마지막 단계의 `check-env.sh --paths-only --as agent-runner`가 `errors=0 warnings=0`이었다.

| 확인 | 결과 |
| --- | --- |
| 게스트 아키텍처 → 바이너리 | `x86_64` → `agent-leak-app-x86`. ZIP SHA-256, 스테이징 SHA-256, 설치본 SHA-256 모두 `7e0a19cf…` 일치 |
| 배치 경로·소유·권한 | [monitoring.md §2](../monitoring.md#2-게스트-배치-구조) 표대로 생성. `secret.key` root:agent-runner 0640, 19 bytes (내용 미출력) |
| 실행 계정 | `agent-runner` uid 999, 그룹 `agent-runner`만, sudo·admin·wheel 아님 |
| `agent-runner` 가능 | 바이너리 실행 권한, 업로드·로그 디렉터리 읽기·쓰기·진입, 키 디렉터리 진입, `secret.key` 읽기 |
| `agent-runner` 불가 (의도) | 바이너리·`AGENT_HOME`·키 디렉터리·`secret.key` 쓰기 |
| 다른 계정 | `nobody`는 키·업로드·로그 접근 불가(오류로 보고). 기본 사용자는 키 디렉터리에 들어갈 수 없어서 `check-env.sh`가 경고로 보고하고, `sudo`로 실행하면 확인한다 |
| 포트 | 확인 시점 tcp/15034 LISTEN 없음 |
| 실행 여부 | 제공 앱은 **실행하지 않았다**. 승인 장치 시험에서도 프로세스가 생기지 않았고 앱 로그 디렉터리가 바뀌지 않았다 |

## 환경변수

`/etc/default/agent-app`에는 공식 경로 5개와 Health Check 식별 패턴(`^/opt/agent-app/agent-leak-app`)만 있다. 실험값 3개는 **정하지 않았으므로 넣지 않았다**. 실행할 때마다 `run-agent.sh --set`으로 주며, 세 값이 없으면 실행을 거부한다. `check-env.sh`가 누락, 공식값 불일치, 범위, 형식(앞자리 0 포함), 경로, 권한, 포트 점유, env 파일 쓰기 권한을 검사한다. 규칙은 [monitoring.md §3](../monitoring.md#3-환경변수).

## monitor.sh 보강

- B4-1 `bin/monitor.sh`를 수정 없이 가져온 커밋(blob `cacec63`, B4-1 `7657111`과 동일)을 먼저 만들고, 그 위에 B4-2 변경을 얹었다. `git diff`로 차이를 볼 수 있다.
- `monitor.sh`(=`health`)는 B4-1 Health Check 그대로이고, `monitor.sh watch`는 프로세스 연속 관측이다. 두 모드는 출력과 종료 코드를 공유하지 않는다.
- 수집 항목: 측정 시각, PID와 시작 시각, 상태, 프로세스 CPU, 시스템 CPU, RSS·VmSize, 시스템 메모리·Swap, 스레드 수, 스레드별 TID·상태·CPU·wchan, 문맥 교환 횟수, TCP 15034 LISTEN과 소유자, 소멸 시각(시간 창). 형식은 CSV이고 실험마다 디렉터리를 분리한다.
- CPU 기준(프로세스: 코어 1개 = 100, 시스템: 전체 CPU = 100), RSS와 MemoryGuard 값의 관계, 종료 코드를 래퍼에서 수집하는 방식은 [monitoring.md](../monitoring.md) §5–§8.

## 관제 기능 검증 (합성 프로세스, 실험 증거 아님)

- `tests/monitor-selftest.sh` **78/78 통과** — [기록](../evidence/m1.1-monitor-selftest.txt). 정상 식별, PID 재사용 거부, CPU·RSS, 스레드, 종료 감지, 시간축, 잘못된 인자와 없는 PID, 사전 검증 거부, 승인 장치, 테스트 프로세스 정리를 확인했다.
- 시험 중 고친 결함 2건:
  1. 일반 사용자로 `check-env.sh`를 실행하면, 접근할 수 없는 키 디렉터리 때문에 `secret.key missing`이 잘못 보고됐다. 경고로 바꾸고 회귀 시험을 추가했다.
  2. 시험 스크립트 자체의 오류(비root 출력 디렉터리, `pgrep` 자기 일치)를 고쳤다.
- [lab-guide.md](../lab-guide.md)의 1–4절 명령을 그대로 실행해 안내한 결과(종료 코드 3, 143/`max_runtime`, CSV 열)를 확인했다. 그 실습 기록은 실제 실험 디렉터리에 섞이지 않도록 삭제했다. 시험 기록은 `/var/lib/agent-lab/selftest/`에 남아 있다(게스트 안, Git 밖).

## 재구성 시험

| 시험 | 결과 |
| --- | --- |
| 처음 배치 (빈 `b4-2-lab`) | 사용자, 디렉터리 9개, 바이너리, 키, env 파일, 도구를 생성하고 사전 검증 OK |
| 같은 입력으로 재실행 | 모두 `ok`(변경 없음). 미리 둔 업로드·로그 표식 파일, 키, env 파일의 해시가 그대로 |
| 도구가 바뀐 뒤 재실행 | 바뀐 `check-env.sh`·`monitor-selftest.sh`만 `/var/backups/agent-app/`에 백업한 뒤 교체 |
| 다른 키 파일로 재실행 | `secret.key exists with different content; not replacing`, 종료 코드 1, 키 해시 불변 |
| 보호 Machine 지정 (`--machine b4-lab`) | 시작 전에 거부 |
| 게스트 스테이징 정리 | 실행 후 `/tmp/b42-stage.*` 없음 |
| **시험하지 않음** | `--create-machine`(새 Machine 생성), Apple Silicon(`arm64`) 경로, 실제 새 Mac. 작업 범위가 `b4-2-lab`에 한정되어 있어 새 Machine을 만들지 않았다 |

OrbStack 2.2.1 주의: `orbctl run`은 `--` 구분자를 받지 않는다. `orbctl push`·`pull`은 이 Mac에서 실패한다. 그래서 스크립트는 표준 입출력으로 파일을 전달한다([M0.2 기록](https://github.com/hyun02063185-AX-beginner/Codyssey_B4-2/blob/4e4895ef9487a31ba238ed7dbb14caa1f46369d3/docs/mission/RESUME.md#호스트게스트-파일-전달)).

## 미해결

1. **공식 요구사항 전문의 영구 보관 위치**: 미해결(START_GATE PARTIAL의 원인). Owner 결정 대기.
2. **`secret.key` 값**: 잠정값이다. B4-2 원문과 대조하지 못했다. 앱 첫 실행 때 키 검사 결과로 확인해야 한다.
3. 공식 실행 조건은 작업 지시에 옮겨 적힌 값으로 구성했다. 전문과의 글자 단위 대조는 미확인이다.
4. 앱이 Ctrl-C(SIGINT)·SIGTERM에 어떻게 반응하는지, Watchdog과 MemoryGuard가 어떤 CPU·메모리 기준을 쓰는지는 실행 전이라 미확인이다.
5. 실험값(`MEMORY_LIMIT` 등)과 Before/After 조건은 아직 정하지 않았다.

## 검토 기록

| 차수 | 검토자 | 판정 | 내용 |
| --- | --- | --- | --- |
| M1.1-1 | Codex `b42-m11-reviewer` (새 Herdr pane, `-s read-only -a never`) | **REVISE** | 10건(위 체크포인트 표). 정적 검토이며 게스트는 재측정하지 않았다 |
| M1.1-중단 | 같은 세션 | REVISE 유지 | Owner 종료 요청으로 검토를 중단하고 상태 요약을 받았다. 5·6번 반영분은 미검토 |

## 커밋·push 및 다음 작업

- 시작 시 `origin/main` = `4e4895e`(M0.2 PR #1 병합)를 확인하고 `feature/b42-app-monitoring`를 만들었다.
- 커밋: `4e2cc57`(B4-1 원본), `cd4518b`(시험된 상태), 그리고 이 문서를 포함한 WIP 커밋. WIP 커밋 SHA는 자기 자신 안에 적을 수 없으므로 push 후 `git ls-remote`로 확인한다. `main` 병합은 하지 않았다.
- 다음: GPT 검토 → Owner 승인 → **M1.2 제공 앱 첫 실행**. 키 검사, 15034 바인딩, 부팅 로그, 실행 계정을 확인한다(`run-agent.sh --approved-app-run`). 그다음 실험값 설계와 OOM/CPU/Deadlock Before/After 실험으로 넘어간다.
