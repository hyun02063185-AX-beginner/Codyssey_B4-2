# RESUME — B4-2 / M1.1 앱 배치 및 프로세스 관제 구축 (마감)

> **2026-12-04 M1.1 마감.** 2026-12-03 21:40 WIP 체크포인트(`39f1c21`)에서 재개했다. Codex 1차 검토 지적 10건과 2–5차 검토(REVISE) 지적을 반영하고, 최신 코드를 `b4-2-lab`에 배포해 합성 프로세스 자체 시험 **143/143**을 통과했다. 이 문서를 포함한 커밋에서 Codex 재검토 판정은 아래 [검토 기록](#검토-기록)에 있다. `main` 병합은 GPT 검토와 Owner 승인 뒤에 한다.

- 확인일 2026-12-04 · [Notion 미션 카드](https://app.notion.com/p/3d462d4e038081e4afddc74379e1602b) · [운영 표준 v1.3](https://app.notion.com/p/42962d4e03808166a75fd2f5383b0d9e)
- 작업 등급 L2 · **LEAD_AGENT Claude Code** · **REVIEW_AGENT Codex** (읽기 전용) · 대상 Machine `b4-2-lab`
- Repo / Branch / Base — `hyun02063185-AX-beginner/Codyssey_B4-2` / `feature/b42-app-monitoring` / `4e4895e` (M0.2 병합). 재개 기준 `39f1c21`(WIP)
- 단계 M1.1 **마감(검토·병합 대기)** · **START_GATE = PARTIAL** (공식 원문 전문 보관 미해결, 변화 없음) · Mission Core **0/9 PASS** (항목 1 `미검증`) · 이후 게이트 미진행
- 실행 환경 macOS 15.7.7 x86_64 · OrbStack 2.2.1 · `b4-2-lab` Ubuntu 24.04.5 LTS x86_64 (bash 5.2.21, Python 3.12.3, CLK_TCK 100, CPU 6) · Herdr 0.9.5 · Claude Code 2.1.336 · Codex CLI 0.173.0. 사용 토큰 미측정.
- 이전 단계 기록: [M0.2 RESUME](https://github.com/hyun02063185-AX-beginner/Codyssey_B4-2/blob/4e4895ef9487a31ba238ed7dbb14caa1f46369d3/docs/mission/RESUME.md) · [M1.1 WIP 체크포인트](https://github.com/hyun02063185-AX-beginner/Codyssey_B4-2/blob/39f1c21080f29036abd60ddcdc517f82719c559c/docs/mission/RESUME.md)

## 재개 확인 (2026-12-04 실측)

| 항목 | 결과 |
| --- | --- |
| 호스트·디렉터리 | 같은 교육장 Mac, 저장소 `~/Codyssey_B4-2` (다른 PC 아님 → 재구성 불필요) |
| Git | `git fetch` 후 로컬 HEAD = `origin/feature/b42-app-monitoring` = `39f1c21`, 작업 트리 깨끗함, 미커밋 변경 없음 |
| Notion | 카드 단계 "M1.1 앱 배치 및 관제 구축 — WIP 재개 승인 (2026-12-04)", 작업 브랜치 `39f1c21` 표기. RESUME와 충돌 없음 |
| OrbStack·`b4-2-lab` | 2.2.1, `Running`, `b4-2-lab` running. 게스트 hostname `b4-2-lab`, 도구 버전 위 표와 같음 |
| 게스트 상태 | 체크포인트 기록과 일치: 배포본 `monitor.sh`는 `cd4518b` 버전(`1dc5fdf6…`), 합성·관제·앱 프로세스 없음, tcp/15034 비어 있음, `/tmp/b42-*` 없음, 실험 디렉터리·앱 로그 디렉터리 비어 있음 |
| 제공 자료 | `~/Downloads/agent-app-leak.zip` SHA-256 `249c9c28…` 일치. 게스트 바이너리 `7e0a19cf…` 일치 |
| 키 파일 | 호스트(저장소 밖 0700 디렉터리, 0600)와 게스트(root:agent-runner 0640) 모두 존재, 19 bytes |
| Herdr | `HERDR_ENV=1`. 이전 Codex 검토 pane은 이어 쓰지 않고 새 세션에서 이 문서를 읽고 검토하게 했다 |

## 공식 키 조건 확인 (2026-12-04)

| 조건 (Owner가 2026-12-03 제공한 B4-2 공식 원문, 작업 지시에 옮김) | 확인 결과 |
| --- | --- |
| 파일 `$AGENT_HOME/api_keys/secret.key` | 게스트 `/opt/agent-app/api_keys/secret.key` 존재 (root:agent-runner 0640) |
| 내용 = 공식 테스트 지정 값 | **일치.** 호스트 키 파일과 게스트 파일의 SHA-256이 "지정 값 + 줄바꿈 1개"의 SHA-256과 같다. 값은 출력·기록하지 않았다. 일치하므로 파일을 바꾸지 않았다 |
| `AGENT_KEY_PATH`는 키 파일이 아닌 `api_keys` 디렉터리 | `/etc/default/agent-app`의 `AGENT_KEY_PATH=/opt/agent-app/api_keys`, `check-env.sh`가 디렉터리임을 검사 |
| **앱 부팅 검증** | **미검증.** 지정 값 확인과 별개다. 제공 앱 첫 실행(M1.2)에서 키 검사 로그로 확인한다 |

## Codex 지적 10건 반영

| # | 지적 | 반영 | 확인 |
| --- | --- | --- | --- |
| 1 | RESUME·Notion 상태 | Notion 카드가 2026-12-04에 동기화되어 있음을 확인. 이 문서를 마감 상태로 다시 썼다 | 위 재개 확인 표 |
| 2 | 승인 장치 우회 | 도구·env 경로 고정(`B42_*` 재정의 제거). 승인 없으면 배포된 합성 도구 2개(`/opt/agent-lab/tests/{fake-agent.py,exec-fail-fixture}`)만, 승인 있으면 SHA-256이 공개 값과 같은 제공 앱만 실행. 실제 경로(`readlink -e`)·inode·경로 요소 소유권으로 판단 | 시험: 앱 직접·심볼릭 링크·`/usr/bin/env` 경유·테스트 위치 밖 명령·승인 후 다른 명령 모두 66, `B42_*` 무시 |
| 3 | 종료 처리 | `bin/supervise.py` 신설(계획대로). fork 전 신호 처리기, 별도 프로세스 그룹, no_new_privs, Popen의 CLOEXEC 오류 파이프로 exec 실패 판별, pidfd로 신호 전달·종료 감지, `wait4`로 exit/signal 구분과 `ru_maxrss` | 시험: `exit(143)`↔SIGTERM, `exit(137)`↔외부 SIGKILL, SIGTERM 무시 시 11.0초에 SIGKILL, exec 실패 70, SIGINT·SIGTERM 중지 사유 |
| 4 | 관측 실패 처리 | `--interval`을 시작 전 검증, `watch` 대기 간격+5초(이후 TERM→KILL), `observation`·`watch_*`를 앱 종료 상태와 따로 기록, 불완전하면 경고 | 시험: `--interval 0.1` 시작 전 거부, `watch` 강제 종료 시 앱 0 + `incomplete`, 간격 12초도 `complete` |
| 5 | 표본 신원 재확인, 스레드 키 | WIP 코드 정적 검토 후 그대로 유지 | 시험: CSV PID 일치, 스레드 첫 행 `cpu_pct` 빈 값. 관측 도중 PID 재사용은 재현 불가 → 코드 검토만 |
| 6 | 시간·CSV | WIP 코드 정적 검토 중 결함 1건 발견·수정: `CLOCK_ADJUST` 이벤트를 쓸 때 현재 표본의 시각 변수가 덮어써졌다 | 시험: 벽시계·단조 시계 차이 0.006초, `elapsed_s` 감소 없음, 이름에 `,` `"` TAB 있어도 열 8개, 가득 찬 tmpfs에서 `WRITE_ERROR`·종료 코드 2 |
| 7 | 배치 대상·재실행 | `b4-2-lab`만 허용 + 게스트 hostname 확인(호스트·게스트 양쪽). `guest-setup.sh`를 "검사 단계 → 적용 단계"로 나눠 충돌이 있으면 아무것도 바꾸지 않음. 백업 이름에 PID. `apt-get update` 실패 시 중단 | 재구성 시험 표 |
| 8 | 최소 권한·사전 검증 | 키 root:실행그룹 0640 강제, 실행 계정의 셸(nologin)·보조 그룹 검사(기존 계정은 고치지 않고 중단), 실행마다 `--set` 3개 필수·중복 거부·env 파일의 실험값은 오류, 오류 메시지 값 정리 | 시험: 실행 중 대상 uid·gid·그룹·NoNewPrivs·capability·환경변수 13개 확인, 로그인 계정·키 그룹 불일치·제어 문자 |
| 9 | 저장소·기록 보호 | ZIP·키를 실제 경로(`realpath`)로 저장소 밖인지 검사. `.gitignore`에 실험·시험 기록 이름 추가. 앱 로그 사본은 원본 권한 유지(권한 확대 제거), 심볼릭 링크·특수 파일 미복사 | 시험: 사본 agent-runner 640 유지, `/etc/shadow` 링크 미복사. 재구성 시험 R4 |
| 10 | 문서·시험 | `health` 일반 사용자 실행 시 로그 제약 명시, PID 재사용 시험 범위를 "시작 시 tick 불일치 거부"로 좁힘, 종료 시각 설명 수정, 부정 검사는 종료 코드 1만 통과(`absent`/`no_rows`/`no_glob`) | 보조 함수가 오류(2)·파일 없음을 실패로 보는지 별도 확인 |

설계 복잡도: 3번은 bash `wait`로는 `exit(143)`과 SIGTERM을 구분할 수 없어서 Python 감독기가 필요했다(체크포인트의 계획과 같음). 대신 `subprocess.Popen`의 기존 기능(uid/gid/그룹 전환, 프로세스 그룹, exec 실패 보고)을 써서 직접 구현을 줄였다. 그 밖의 기능은 추가하지 않았다.

## 시험 중 발견해 고친 결함 (최신 코드 기준)

1. `CLOCK_ADJUST` 이벤트가 현재 표본 시각을 덮어씀 (WIP 정적 검토, 위 6번).
2. `run-agent.sh`가 `--set` 누락(65)을 사용법 오류(64)보다 먼저 판정 — 1차 시험 135개 중 1개 실패로 발견, 순서 수정.
3. `run.txt`의 `command`·`tools_sha256` 값이 80자로 잘림(메시지용 정리 함수를 기록에 씀) — 기록 확인 중 발견, 잘림 없는 정리로 수정하고 회귀 시험 추가.

4. (Codex 2차 지적 대응 중) 실험 디렉터리가 가득 찬 시험에서 합성 도구 자신이 표준 출력 쓰기 실패로 바로 끝나 중지 경로를 시험하지 못함 — `fake-agent.py`가 쓰기 실패 시 기록만 멈추고 계속 돌게 고침.

각 수정 뒤 게스트에 다시 배포하고 **전체** 시험을 다시 실행했다. 이전 실행 결과를 최신 결과로 쓰지 않았다.

## Codex 2차 검토(M1.1-2) 지적 반영

| 지적 | 반영 |
| --- | --- |
| 차단 1: 공개 문서가 키 값의 출처를 통해 값을 알려 줌 | 현재 문서에서 키 값의 출처와 관련된 설명을 모두 지우고 "설치된 키 파일이 공식 지정 값과 일치"라는 확인 결과만 남겼다. 남은 판단은 Owner에게 따로 보고했다 |
| 차단 2: 승인 장치가 뚫리면 시험이 실제 앱을 띄울 수 있음 | 앱 경로를 넘기는 시험에 `--user nobody --max-runtime 1`을 더했다. 승인 장치가 뚫려도 사전 검증(`nobody`는 키를 못 읽음)에서 65로 멈춘다 |
| 차단 3: 기록 실패 시 대상을 멈추지 못할 수 있음 | `run.txt` 쓰기 실패는 세고 경고만 한다(예외 없음). 신호를 먼저 보내고 기록한다. 예기치 않은 오류로 감독기가 끝나면 회수 전의 대상을 SIGKILL하고 회수한다. 시험: 4 KiB tmpfs 실험 디렉터리에서 1초에 SIGTERM, 143 |
| 1: 허용 경로 검사와 실행 사이 교체 | (3차 보강 포함) 승인 없이는 배포된 합성 도구 2개의 정확한 경로만 허용 — 같은 위치의 다른 사본(예: 앱 사본)도 거부. `/opt`부터 모든 경로 요소가 root 소유·쓰기 불가. 승인 실행은 `/opt`·`/opt/agent-app`·앱이 root 소유·쓰기 불가이고 앱 SHA-256이 공개된 두 값 중 하나여야 함(실행 없이 끝까지 시험 불가 → 코드 검토) |
| 2: 설치기가 변경 뒤에 충돌을 발견 | 기존 계정의 기본 그룹, 백업 디렉터리 심볼릭 링크를 검사 단계로 옮김. 키 누락·수정된 env 파일은 마지막 사전 검증에서만 잡힌다는 점을 문서에 범위로 적음 |
| 3: 살아 있는 표본 없이 `complete` | `watch_live_samples`(상태가 Z가 아닌 행 수)가 1 이상이어야 `complete`. `watch` 시작 실패는 `incomplete` |
| 4: 중지 사유 귀속, 로그 복사 실패 | 이미 끝난 대상은 타이머·신호보다 먼저 처리. 로그 복사 실패는 `app_logs_error`로 따로 기록. `wrapper_sent`는 "보낸 신호의 기록"으로 문서 수정 |
| 5: 로그 사본 권한 | 연 뒤 `fstat`으로 일반 파일인지 다시 확인. ACL이 있거나 ACL 확인이 실패한 원본, 실험 디렉터리에서 물려받은 ACL을 지울 수 없는 사본은 root 0600 (3차 보강). 비 UTF-8 파일 이름도 목록에 안전하게 쓰고, 로그 단계의 어떤 오류도 대상의 종료 상태를 바꾸지 않음 |
| 6: 실제 경로 확인 실패 시 통과 | 확인에 실패하면 중단 |
| 7: 공허하게 통과하는 시험 | 포트 확인은 `ss` 성공 필수, 비root CSV는 표본 행 필수, 남은 `! grep`을 `grep -c … = 0`으로 바꿈. 종료 시각 비교는 래퍼(pidfd)와 관측기(표본)가 따로 본 값이므로 "마지막 살아 있는 표본 ≤ 래퍼 종료 ≤ 처음 못 본(또는 좀비) 표본 + 간격 1개"로 고침(3차). 자체 시험의 임시 사본은 `mktemp`로 만들고 그 경로만 지움 |
| (4·5차) 로그 사본 디렉터리 권한, 짧은 쓰기 | `app-logs/`는 복사하는 동안 root 0700. 끝나면 물려받은 ACL을 지우고 원본 로그 디렉터리의 소유자·권한을 따른다(원본 디렉터리에 ACL이 있거나 지우기 실패 시 root 0700 유지). 쓰기는 끝까지 반복하고, 이번 실행이 만든 사본만 실패 시 지우고 `app_logs_failed`로 기록. 시간 비교 여유를 문서에 명시 |
| 사소: 수치·표기 | ZIP 해시 표기, `ru_maxrss_kib` 설명, 시험 출력의 줄 끝 공백 수정. 벽시계·단조 시계 차이는 최종 실행 값(0.006초)으로 적음 |

## 회귀 시험 (합성 프로세스, 실험 증거 아님)

- `tests/monitor-selftest.sh` **143/143 통과** (2026-12-04 10:58, 기록 `/var/lib/agent-lab/selftest/20261204T105808`, 게스트 안·Git 밖) — [원문 출력](../evidence/m1.1-monitor-selftest.txt). 기존 78개 항목을 모두 포함하고 새 경우를 더했다. 영역별 내용은 [monitoring.md §9](../monitoring.md#9-도구-자체-시험-결과-합성-프로세스-실험-증거-아님).
- 시험한 도구 = 저장소 파일 = 게스트 배포본 (SHA-256 앞 12자리): `monitor.sh 0954a8d6b36f`, `run-agent.sh bb13e0afae48`, `check-env.sh fba6feafbd5d`, `supervise.py 56f0c39f104d`, `fake-agent.py f0cc1986e97f`, `monitor-selftest.sh 998830d3662f`, `exec-fail-fixture 9ce0a57553a3`.
- [lab-guide.md](../lab-guide.md) 1–4절과 6절(정리) 명령을 그대로 실행했다(2–5차 수정 뒤 3·4·6절 재실행). 결과(경고 1개, `TARGET_GONE` 창, 종료 코드 3, `futex_wait`, 143/TERM과 자발적 143 구분)가 안내와 같았다. 2절의 `~` 경로가 호스트에서 풀리는 문제를 발견해 안내를 고쳤다. 실습 기록은 삭제했다.

## 재구성·재실행 시험 (`b4-2-lab`, 2026-12-04)

배포 전 보호 데이터(경로·소유·권한, 바이너리·키·env 파일 해시, 업로드·로그·실험 디렉터리 항목 수, 실행 계정)를 기록했다. 아래 각 시험 뒤 같은 스냅숏과 비교했다. R1–R5는 2차 수정 뒤의 `setup-lab.sh`·`guest-setup.sh`(3–5차에서 바뀌지 않음)로 다시 실행했고 결과가 같았다.

| 시험 | 결과 |
| --- | --- |
| 새 도구 배포 (기존 도구 교체) | 바뀐 도구만 `/var/backups/agent-app/<이름>.<시각>.<PID>`에 백업 후 교체, `supervise.py`·`exec-fail-fixture` 새로 설치. 보호 데이터 스냅숏 불변 |
| R1 같은 입력으로 재실행 | `changed=0`, 백업 없음, 도구 해시·백업 개수까지 동일 |
| R2 다른 키 + 대기 중인 도구 변경 | `secret.key exists with different content; … nothing changed`, 종료 1. 대기 중이던 도구도 설치되지 않음(검사 단계에서 멈춤) |
| R3 `--machine b4-lab` | `only b4-2-lab is allowed`, 종료 1 |
| R4 저장소 안 실제 파일을 가리키는 심볼릭 링크(키·ZIP) | 실제 경로로 판정해 둘 다 거부, 종료 1 (이전 구현은 마지막 링크를 따라가지 않아 통과했을 경우) |
| R5 대상 경로가 심볼릭 링크 (`exec-fail-fixture` → `/dev/null`, 시험 후 복원) | `refusing symlink …; nothing changed`, 종료 1. 복원 후 상태 동일 |
| **시험하지 않음** | `--create-machine`(새 Machine 생성)·새 Mac·Apple Silicon 경로: 기존 Machine이 정상이라 재구성하지 않음. hostname 불일치·기존 계정의 로그인 셸·`apt-get update` 실패 경로: 실제 환경을 바꿔야 해서 코드 검토만 |

OrbStack 2.2.1 주의: `orbctl run`은 `--` 구분자를 받지 않는다. `orbctl push`·`pull`은 이 Mac에서 실패한다. 그래서 스크립트는 표준 입출력으로 파일을 전달한다([M0.2 기록](https://github.com/hyun02063185-AX-beginner/Codyssey_B4-2/blob/4e4895ef9487a31ba238ed7dbb14caa1f46369d3/docs/mission/RESUME.md#호스트게스트-파일-전달)).

## 범위

| 구분 | 내용 |
| --- | --- |
| 저장소 변경 (이번 재개) | `bin/{monitor,run-agent,check-env}.sh`, `bin/supervise.py`(신규), `scripts/{setup-lab,guest-setup}.sh`, `tests/{fake-agent.py,monitor-selftest.sh}`, `tests/exec-fail-fixture`(신규), `.gitignore`, `docs/monitoring.md`, `docs/lab-guide.md`, `docs/evidence/m1.1-monitor-selftest.txt`, README, START, 이 파일, evidence |
| 게스트 변경 (`b4-2-lab`만) | 도구 교체·추가(`/opt/agent-app/bin/`, `/opt/agent-lab/tests/`), 교체 전 백업(`/var/backups/agent-app/`), 시험 기록(`/var/lib/agent-lab/selftest/`). 계정·키·바이너리·env 파일·권한 변경 없음 |
| 보호 | B4-1 저장소·Machine 변경 없음. 다른 Machine, 호스트 설정, OrbStack 버전, 포트 포워딩 변경 없음. 제공 앱 실행 없음(승인 장치 시험에서도 프로세스 생성·앱 로그 변화 없음) |
| 저장소 밖 | 제공 ZIP(다운로드 폴더), 키 파일(호스트 사용자 홈 아래 저장소 밖 0700 디렉터리, 0600) |

## Linux 내부 변경 목록과 재구성 (`b4-2-lab`만)

| 변경 | 내용 | 다시 만드는 방법 |
| --- | --- | --- |
| 패키지 | `psmisc`, `file` (M0.2 설치, 재구성 스크립트가 없을 때만 설치) | `scripts/setup-lab.sh` |
| 계정 | 시스템 사용자·그룹 `agent-runner` (uid 999, 홈 `/var/lib/agent-runner`, 셸 `/usr/sbin/nologin`, 보조 그룹 없음, sudo 아님) | 〃 (없을 때만 생성, 있으면 검사만 하고 조건에 안 맞으면 중단) |
| 앱 디렉터리 | `/opt/agent-app`(root 0755), `bin/`(root 0755), `upload_files/`(agent-runner 0750), `api_keys/`(root:agent-runner 0750) | 〃 |
| 바이너리 | `/opt/agent-app/agent-leak-app` = 제공 `agent-leak-app-x86` (root:agent-runner 0750, sha256 `7e0a19cf…`) | 〃 (ZIP에서 다시 추출, 해시 대조) |
| 키 | `/opt/agent-app/api_keys/secret.key` (root:agent-runner 0640, 공식 지정 값) | 〃 `--key-file` (저장소 밖 파일) |
| 환경 파일 | `/etc/default/agent-app` (root 0644) = `config/agent-app.env.example` | 〃 (다르면 유지하고 `.b42-new`로 저장) |
| 로그 | `/var/log/agent-app` (agent-runner 0755) | 〃 |
| 도구 | `/opt/agent-app/bin/{monitor,run-agent,check-env}.sh`, `supervise.py`, `/opt/agent-lab/tests/{fake-agent.py,monitor-selftest.sh,exec-fail-fixture}` (root 0755) | 〃 (다르면 백업 후 교체) |
| 기록 | `/var/lib/agent-lab/experiments`(비어 있음), `/var/lib/agent-lab/selftest/`(시험 기록), `/var/backups/agent-app/`(도구 백업) | 실험·시험 실행 시 생성 |
| 하지 않음 | B4-1 계정·그룹·ACL·SSH·UFW·cron·logrotate, 포트 포워딩, 다른 Machine 변경, 제공 앱 실행 | — |

## Owner 결정

1. **`secret.key` 값 (2026-12-04 확인):** 2026-12-04 작업 지시로 Owner가 B4-2 공식 원문의 지정 값을 알려 주었고, 설치된 키 파일이 그 값과 일치함을 확인했다. 값과 값의 출처는 저장소와 문서에 적지 않는다.
2. **실행 계정 (2026-12-03):** B4-2 전용 일반 사용자 `agent-runner`(sudo 없음, `nologin`)를 쓴다. 관제는 기본 게스트 사용자 또는 root(`sudo`)가 한다.

## 앱 배치와 권한 QA

[Agent 실측 2026-12-04] 최신 `scripts/setup-lab.sh`의 마지막 단계 `check-env.sh --paths-only --as agent-runner`가 `errors=0 warnings=0`이었다.

| 확인 | 결과 |
| --- | --- |
| 게스트 아키텍처 → 바이너리 | `x86_64` → `agent-leak-app-x86`. ZIP SHA-256 `249c9c28…` 일치. ZIP에서 꺼낸 스테이징 파일과 설치본의 SHA-256 모두 `7e0a19cf…` 일치 |
| 배치 경로·소유·권한 | [monitoring.md §2](../monitoring.md#2-게스트-배치-구조) 표대로. `secret.key` root:agent-runner 0640, 19 bytes (내용 미출력, 공식 지정 값과 해시 일치) |
| 실행 계정 | `agent-runner` uid 999, 그룹 `agent-runner`만, 셸 `nologin`, sudo·admin·wheel 아님 |
| `agent-runner` 가능 | 바이너리 실행 권한, 업로드·로그 디렉터리 읽기·쓰기·진입, 키 디렉터리 진입, `secret.key` 읽기 |
| `agent-runner` 불가 (의도) | 바이너리·`AGENT_HOME`·키 디렉터리·`secret.key` 쓰기 |
| 다른 계정 | `nobody`는 키·업로드·로그 접근 불가, 키 그룹 불일치(오류로 보고). 기본 사용자는 키 디렉터리에 들어갈 수 없어 `check-env.sh`가 경고로 보고하고, `sudo`로 실행하면 확인한다 |
| 포트 | 확인 시점 tcp/15034 LISTEN 없음 |
| 실행 여부 | 제공 앱은 **실행하지 않았다** |

## 환경변수

`/etc/default/agent-app`에는 공식 경로 5개와 Health Check 식별 패턴(`^/opt/agent-app/agent-leak-app`)만 있다. 실험값 3개는 **정하지 않았으므로 넣지 않았다**(넣으면 `check-env.sh` 오류). 실행할 때마다 `run-agent.sh --set`으로 세 값을 각각 한 번씩 준다. 대상에게는 공식 변수 8개와 `PATH LANG HOME USER LOGNAME`만 전달한다. 규칙은 [monitoring.md §3](../monitoring.md#3-환경변수).

## 미해결

1. **공식 요구사항 전문의 영구 보관 위치**: 미해결(START_GATE PARTIAL의 원인). Owner 결정 대기. 이번 작업에서도 다루지 않았다.
2. **앱 부팅 검증**: 키 지정 값 일치는 확인했지만, 앱이 이 키·환경으로 부팅하는지는 M1.2 첫 실행에서 확인한다.
3. 공식 실행 조건은 작업 지시에 옮겨 적힌 값으로 구성했다. 전문과의 글자 단위 대조는 미확인이다.
4. 앱이 SIGTERM에 어떻게 반응하는지, Watchdog과 MemoryGuard가 어떤 CPU·메모리 기준을 쓰는지는 실행 전이라 미확인이다.
5. 실험값(`MEMORY_LIMIT` 등)과 Before/After 조건은 아직 정하지 않았다.
6. Notion 카드의 "마지막 검증"·"다음 액션"은 이 마감 결과로 갱신해야 한다(이 작업은 Notion을 수정하지 않았다).

## 검토 기록

| 차수 | 검토자 | 판정 | 내용 |
| --- | --- | --- | --- |
| M1.1-1 | Codex `b42-m11-reviewer` (Herdr pane, `-s read-only -a never`) | **REVISE** | 10건(위 반영 표). 정적 검토이며 게스트는 재측정하지 않았다 |
| M1.1-중단 | 같은 세션 | REVISE 유지 | Owner 종료 요청으로 검토를 중단하고 상태 요약을 받았다 |
| M1.1-2 | Codex `b42-m11-reviewer2` (새 Herdr 세션, `-s read-only -a never`, RESUME 검토 이력을 읽고 시작) | **REVISE** | 차단 3, 수정 권고 7, 사소 3. 위 "2차 검토 지적 반영" 표 |
| M1.1-3 | 같은 세션 | **REVISE** | 차단 1(키 출처 연결 문구), 수정 권고 5(앱 사본 허용, 시험 정리 범위, 로그 사본 ACL, 비 UTF-8 파일 이름, 종료 시각 비교 순서), 사소 2. 위 표의 (3차) 항목으로 반영 |
| M1.1-4 | 같은 세션 | **REVISE** | 차단 없음. 3차 지적 반영을 소스로 확인. 수정 권고 2(로그 사본 디렉터리가 원본 디렉터리의 제한을 잃음, 짧은 쓰기로 사본이 잘려도 성공 처리), 사소 1(시간 비교 여유 문구). 아래 표 반영 |
| M1.1-5 | 같은 세션 | **REVISE** | 차단 없음. 짧은 쓰기·시간 문구 해소 확인. 수정 권고 2(`app-logs/`가 물려받은 ACL이 권한 복원 때 살아날 수 있음, 소유권을 먼저 넘겨 다른 프로세스가 만든 파일을 정리 단계가 지울 수 있음). 아래 표 반영 |
| M1.1-6 | 같은 세션 | **PASS** | 차단·수정 권고·사소 없음. 물려받은 ACL·정리 범위 해소를 소스로 확인. 게스트 측정(143/143)은 Claude 측정으로 구분. Notion 카드가 아직 WIP라 단계 마감은 "확인 필요"로 남김 |

## 커밋·push 및 다음 작업

- 재개 시 `origin/feature/b42-app-monitoring` = `39f1c21` 확인. 이번 마감 커밋은 그 위에 쌓는다. 커밋 SHA는 자기 자신 안에 적을 수 없으므로 push 후 `git ls-remote`로 확인한다. `main` 병합은 하지 않았다.
- 다음: GPT 검토 → Owner 승인(병합) → **M1.2 제공 앱 첫 실행**(별도 승인). `run-agent.sh --approved-app-run`으로 키 검사, 15034 바인딩, 부팅 로그, 실행 계정, 종료 방식을 확인한다. 그다음 실험값 설계와 OOM/CPU/Deadlock Before/After 실험으로 넘어간다.
