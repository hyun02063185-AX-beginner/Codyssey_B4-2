# RESUME — B4-2 / M0.2 실습 환경 구성 (재개·마감)

- 확인일 2026-12-03 · [Notion 미션 카드](https://app.notion.com/p/3d462d4e038081e4afddc74379e1602b) · [운영 표준 v1.3](https://app.notion.com/p/42962d4e03808166a75fd2f5383b0d9e)
- 작업 등급 L2 · **LEAD_AGENT Claude Code** (M0.2 재개 지시) · **REVIEW_AGENT Codex** (읽기 전용). 1차 M0.2 시도는 Codex가 Lead였고 그 미커밋 변경을 이어받아 갱신했다.
- Repo / Branch / Base — `hyun02063185-AX-beginner/Codyssey_B4-2` / `feature/b42-lab-environment` / `9ab2704c8c6d58bb1c1fb06986019e6fa0f1fa1e`. HEAD·push는 아래 [커밋·push](#커밋push-및-다음-작업)
- 단계 M0.2 · **START_GATE = PARTIAL** (실습 환경 PASS, 공식 원문 전문 보관 미해결) · Mission Core **0/9 PASS** · 이후 게이트 미진행
- 변경 범위 [START.md](START.md), 이 파일. 게스트 `b4-2-lab`에 `psmisc`·`file` 패키지 설치. B4-1 저장소와 `b4-lab`·`b4-recovery-test`는 보호 대상이다. 제공 ZIP·바이너리·키·원시 로그는 공개 저장소 밖에 둔다.
- 실행 환경 macOS 15.7.7 x86_64 · zsh 5.9 · Herdr 0.9.5 (client·server) · OrbStack 2.2.1 (`2020100`) · Claude Code CLI 2.1.335 (모델 Opus 5.5) · Codex CLI 0.173.0. pane PATH 조정 없음. 사용 토큰 미측정.

## 증빙 구분

- **[Owner 실측]** Owner가 교육장 Mac 일반 호스트 터미널에서 직접 실행하고 결과를 작업 지시로 전달한 값.
- **[Agent 실측]** Claude Code가 이 세션(Herdr pane)에서 직접 명령을 실행해 얻은 값.
- 둘 다 2026-12-03. 서로 일치하는지 아래 표에 함께 적는다.

## OrbStack·Linux 확인 결과

| 검사 | [Owner 실측] | [Agent 실측] |
| --- | --- | --- |
| OrbStack | 2.2.1 정상 작동 | `orbctl version` 2.2.1 (`2020100`), `orbctl status` → `Running` |
| Machine 목록 | 신규 `b4-2-lab` 생성 완료, `running` | `orbctl list` → `b4-2-lab running ubuntu noble amd64` 1행만 출력 |
| 이전 `ubuntu` Machine | 이전 `orb list`에 있었으나 이후 출력에 없음. 삭제 여부 미확인 | 목록에 없음. 삭제 여부는 **미확인**으로 둔다 (추정하지 않음) |
| B4-1 `b4-lab`·`b4-recovery-test` | 언급 없음 | 이 Mac의 목록에 없음. 다른 PC에 있을 수 있으므로 존재 여부는 판단하지 않는다. 접근·변경하지 않았다 |
| 게스트 연결 | 호스트 사용자 디렉터리에서 게스트 셸 진입 확인 | `orbctl info b4-2-lab`, `orbctl run -m b4-2-lab ...` 성공 (Machine 명시) |
| OS | Ubuntu 24.04.5 LTS (noble) | 동일 (`/etc/os-release`) |
| 아키텍처 | x86_64 | `uname -m` → `x86_64`, `orbctl info` → `amd64`. 커널 `7.0.11-orbstack` |
| IP | `<게스트 IP>` (공개 문서라 생략) | Owner 값과 일치 (`orbctl info`) |
| 사용자 | 일반 사용자 실행 | UID ≠ 0 확인. 게스트 HOME `/home/<사용자명>`, 시작 cwd는 호스트 경로(`/Users/...`) 그대로 |
| 게스트 sudo | passwordless sudo | `sudo -n true` 성공 |
| 메모리·스왑 | 15 GiB / 579 MiB 사용, Swap 16 GiB / 0B | 15 GiB / 597 MiB 사용, Swap 16 GiB / 0B |
| 루트 디스크 | 373 GiB / 743 MiB 사용 | 373G / 743M 사용 (1%) |
| `ps`·`top` | `/usr/bin/ps`, `/usr/bin/top` | 동일. `ps -p`·`top -b -n 1` 실행 성공 |
| `pstree` | `command -v` 출력 없음 | 없음 확인 → `psmisc` 23.7-1build1 설치 후 `/usr/bin/pstree`, `pstree -p` 실행 성공 |
| `file` | — | 없음 확인 → `file` 1:5.45-3build1 설치 (ELF 정적 점검용) |
| `ss` | `ss -lntp` LISTEN 소켓 없음 | `ss -H -lntp` 빈 출력, `sport = :15034` 빈 출력 → 확인 시점에 리스너 없음 |
| `/opt`·`/var/log` | 존재 | 존재 (`root:root`, `root:syslog`) |
| ELF 준비 | — | `/lib64/ld-linux-x86-64.so.2` 존재. 게스트 HOME 마운트 옵션에 `noexec` 없음 |

**도구 설치 범위:** `b4-2-lab` 안에서만 `sudo -n apt-get install psmisc file`을 실행했다. 호스트, 다른 Machine, OrbStack 설정은 바꾸지 않았다. OrbStack 업데이트는 하지 않았다.

**이전 진단 정리:** 1차 시도의 Codex 셸에서는 `orbctl status`가 `Stopped`, `orbctl list`가 VM 시작 시간 초과였고 관리 소켓 접근이 `Operation not permitted`였다. 이번 Claude Code 세션에서는 CLI가 정상 동작했다 (이 세션의 권한 설정을 바꾸지 않았다). M0.2 검토 중 같은 시각에 Codex 읽기 전용 셸에서 `orbctl status`는 `Stopped`였다. 같은 시각 이 세션에서는 `Running`이었다. 실행 환경에 따라 결과가 다르다는 점은 확인했다. 다만 원인(Codex 실행 제한 또는 OrbStack 2.2.1 문제 [#2531](https://github.com/orbstack/orbstack/issues/2531))은 분리 시험을 하지 않아 **미확인**이다. 이후 OrbStack 작업은 `orbctl list`가 정상으로 확인된 세션(Owner 일반 터미널 또는 이번 Claude Code 세션)에서 한다.

## 호스트↔게스트 파일 전달

비민감 테스트 파일(한 줄 텍스트)로 확인했고, 확인 후 호스트·게스트 양쪽에서 삭제했다.

| 방법 | 방향 | 결과 |
| --- | --- | --- |
| `orbctl push -m b4-2-lab` | 호스트→게스트 | **FAIL**: `mkdir all /containers/ro/b4-2-lab/home/...: read-only file system` (대상 디렉터리를 미리 만들어도 같음) |
| `orbctl pull -m b4-2-lab` | 게스트→호스트 | **FAIL**: `lstat /containers/ro/b4-2-lab/...: no such file or directory` |
| `orbctl run -m b4-2-lab bash -c 'cat > ...' < 파일` | 호스트→게스트 | **PASS**: SHA-256 일치 |
| `orbctl run -m b4-2-lab bash -c 'cat ...' > 파일` | 게스트→호스트 | **PASS**: SHA-256 일치 |
| 게스트에서 `/mnt/mac/<호스트 경로>` 복사 | 호스트→게스트 | **PASS**: SHA-256 일치 |
| `~/OrbStack/b4-2-lab/` | 게스트→호스트 | 호스트에 해당 경로가 없음 (미사용) |

`push`·`pull` 실패는 **이 Mac의 OrbStack 2.2.1에서 관측한 결과**다. 2.2.3 릴리스 노트의 Machine `push`·`pull` 수정과 관련 있을 수 있으나 확인하지 않았다. **결론:** 왕복 검증은 표준 입출력으로 했다. `/mnt/mac`은 호스트→게스트 단방향만 확인했다.

## 제공 바이너리 무결성 (호스트, 실행하지 않음)

[Agent 실측] 다운로드 폴더의 ZIP과 압축 해제본, ZIP 내부 엔트리(`unzip -p`)를 각각 계산했다. 모두 [START.md](START.md#제공-자료) 표와 크기·SHA-256이 일치한다. `file` 결과는 x86-64(`/lib64/ld-linux-x86-64.so.2`), aarch64(`/lib/ld-linux-aarch64.so.1`)이며 둘 다 stripped다. ZIP 엔트리는 루트에 있다(`agent-leak-app-x86`, `agent-leak-app-arm64`, `__MACOSX/._*`). `b4-2-lab` 대상은 `agent-leak-app-x86`이다. **게스트 배치는 이번 지시 범위가 아니어서 하지 않았다.**

## Herdr 협업

[Agent 실측] `HERDR_ENV=1`, `herdr status`에서 server running, client·server 0.9.5, protocol 호환이다. `herdr agent list`에 Claude(이 세션)와 Codex(idle)가 보였다. 1차 시도의 "소켓 접근 거부"는 이번 세션에서 재현되지 않았다. 독립 검토는 새 pane의 Codex를 `-s read-only`로 띄워 요청했다. 결과는 아래 [검토 기록](#검토-기록)에 있다.

## B4-1 부트스트랩 재사용

[bootstrap-orbstack.sh](https://github.com/hyun02063185-AX-beginner/Codyssey_B4-1/blob/76571114afaa03983cab33016fa9b5d047e1a6e2/scripts/bootstrap-orbstack.sh)와 [환경 인수인계](https://github.com/hyun02063185-AX-beginner/Codyssey_B4-1/blob/76571114afaa03983cab33016fa9b5d047e1a6e2/docs/b4-2-environment-handoff.md)를 `7657111`에서 읽었다. `create` 단계의 `ubuntu:noble`과 대상 명시 방식을 재사용할 수 있다. 스크립트 기본 대상은 `b4-lab`이다. 스크립트의 존재 검사에서 `orb list` 오류가 빈 목록처럼 처리될 수 있으므로 목록 성공을 별도로 확인한 후 직접 `orbctl create`를 사용한다.

`apply`와 `all`은 B4-1 계정·ACL·SSH·UFW·cron·logrotate 구성을 적용한다. `check`와 `verify`는 기본값으로 관제 스크립트를 실행할 수 있다. M0.2에서는 부트스트랩 자체를 실행하지 않았다. B4-2 계정·키·환경변수는 공식 자료와 대조한 뒤 이후 단계에서 검증한다.

## Rebuild on a fresh Mac

1. 저장소를 clone하고 Notion 표준·미션 카드, `AGENTS.md`, [START.md](START.md), 이 파일과 승인 범위를 확인한다. 코디세이에서 제공 ZIP을 다시 받아 저장소 밖에 두고 START의 크기·SHA-256을 대조한다 (`shasum -a 256`, ZIP 엔트리는 `unzip -p <zip> agent-leak-app-x86 | shasum -a 256`).
2. OrbStack을 실행하고 호스트 터미널에서 `orbctl version`, `orbctl status`, `orbctl list`를 실행한다. 목록에 무엇이 있는지 그대로 기록하고, 다른 미션의 Machine은 건드리지 않는다. 에이전트 셸에서만 실패하면 Owner의 일반 터미널 결과와 비교해 원인을 분리한다. 샌드박스를 무조건 해제하지 않는다.
3. 목록에 `b4-2-lab`이 없을 때만 생성한다. 이미 있으면 `orbctl info b4-2-lab`으로 확인한 뒤 점검한다. 예시는 Intel Mac 기준이며, Apple Silicon에서는 `orbctl create --help`와 `uname -m`으로 아키텍처를 다시 정한다. **OrbStack 2.2.1의 `orbctl run`은 `--` 구분자를 받지 않는다** (`Error: unknown flag --`). 아래처럼 명령을 바로 붙인다.

   ```bash
   orbctl create --arch amd64 ubuntu:noble b4-2-lab
   orbctl info b4-2-lab
   orbctl run -m b4-2-lab bash -s <<'LAB'
   set -eu
   . /etc/os-release; echo "$PRETTY_NAME"
   uname -m
   id
   test "$(id -u)" -ne 0
   if sudo -n true; then echo 'Guest sudo: OK'; else echo 'Guest sudo: unavailable'; fi
   free -h
   df -h /
   sudo -n apt-get update -qq
   sudo -n DEBIAN_FRONTEND=noninteractive apt-get install -y -qq psmisc file
   command -v ps top pstree ss file
   ps -p "$$" -o pid,ppid,stat,comm
   top -b -n 1 -p "$$" | head -8
   pstree -p "$$"
   ss -H -lntp
   ss -H -ltn 'sport = :15034'
   ls -ld /opt /var/log
   LAB
   ```

   Ubuntu 24.04 LTS (noble) 이미지에는 `pstree`(`psmisc`)와 `file`이 없어서 위에서 설치한다. `ss`의 출력이 비어 있으면 확인 시점에 리스너가 없다. 출력이 있으면 소유 프로세스를 확인하기 전까지 포트 사용을 보류한다.
4. 파일 전달은 비민감 테스트 파일로 SHA-256 왕복 비교를 한다. 이 Mac의 OrbStack 2.2.1에서는 `orbctl push`·`pull`이 실패했으므로 표준 입출력을 쓴다. 아래 예제는 호스트·게스트 모두 새 임시 디렉터리를 만들고 그 안의 테스트 파일만 지운다 (M0.2에서 실제 실행해 세 해시 일치 확인). M1의 바이너리 전송에는 `cat >`/`cat` 전송 줄만 참고한다.

   ```bash
   (
     set -eu                                                                          # 어느 단계든 실패하면 즉시 중단
     H=$(mktemp -d); test -d "$H"
     G=$(orbctl run -m b4-2-lab bash -c 'mktemp -d "$HOME/b42-xfer.XXXXXX"'); test -n "$G"
     printf 'b4-2 xfer test\n' > "$H/src.txt"
     shasum -a 256 "$H/src.txt"                                                       # 1) 원본
     orbctl run -m b4-2-lab bash -c "cat > '$G/x.txt' && sha256sum '$G/x.txt'" < "$H/src.txt"  # 2) 호스트→게스트
     orbctl run -m b4-2-lab cat "$G/x.txt" > "$H/back.txt"                            # 게스트→호스트
     shasum -a 256 "$H/back.txt"                                                      # 3) 회수본. 1)·2)·3) 일치 확인
     orbctl run -m b4-2-lab rm -f "$G/x.txt"; orbctl run -m b4-2-lab rmdir "$G"
     rm -f "$H/src.txt" "$H/back.txt"; rmdir "$H"
   )
   ```

   게스트에서 `/mnt/mac/<호스트 절대경로>`를 읽는 방법도 확인됐다. [OrbStack 명령 문서](https://docs.orbstack.dev/machines/commands), [릴리스 노트](https://docs.orbstack.dev/release-notes)
5. **(M1 전환 승인 후에만 수행. M0.2에서는 하지 않음)** `uname -m`이 `x86_64`이면 `agent-leak-app-x86`, `aarch64`이면 `agent-leak-app-arm64`를 선택한다. START와 해시가 일치하는 ZIP에서 해당 엔트리만 저장소 밖에 추출해 4번 방법으로 전용 게스트에 전송한다. 게스트의 일반 사용자 소유 작업 경로에 두고 `sha256sum`, `file`, `test -x`로 확인한다. 실행 비트가 없으면 `chmod u+x`를 적용한다. 마운트의 `noexec` 여부와 ELF 인터프리터(x86-64 `/lib64/ld-linux-x86-64.so.2`, AArch64 `/lib/ld-linux-aarch64.so.1`) 존재를 확인한다. 이것은 정적 준비 점검이며, 실행은 별도 승인 후에 한다.

## monitor.sh 재사용 검토

[B4-1 원본](https://github.com/hyun02063185-AX-beginner/Codyssey_B4-1/blob/76571114afaa03983cab33016fa9b5d047e1a6e2/bin/monitor.sh) `7657111`을 정적으로 분석했다. Codex의 1차 분석을 Claude Code가 원본과 다시 대조해 일치함을 확인하고 재사용 전제 조건을 추가했다.

| 항목 | 원본 동작 | B4-2에서 필요한 확인·개선 |
| --- | --- | --- |
| 설정 파일·조기 종료 | `MONITOR_ENV_FILE`(기본 `/etc/default/agent-app`)을 `source`한다. 읽을 수 없으면 ERROR로 바로 종료한다. 이때 로그 경로를 알 수 없어 `monitor.log`에 레코드가 남지 않는다. 필수 명령이 없을 때도 레코드 없이 종료한다. `monitor.log` 한 줄은 기록 단계에 도달하고 쓰기에 성공했을 때만 남는다. 쓰기에 실패하면 stdout에만 ERROR가 나온다. `AGENT_HOME`·`AGENT_PORT`·`AGENT_UPLOAD_DIR`·`AGENT_LOG_DIR`가 필요하다 | `b4-2-lab`에는 이 파일이 없다. B4-2 앱의 실제 환경변수를 공식 자료로 확인한 뒤 B4-2용 env 파일 경로를 따로 정한다 |
| 필수 명령 | `ss pgrep df awk date sleep` | `b4-2-lab`에 모두 있음 (procps·iproute2 기본 포함) |
| 방화벽 점검 | root이면 `ufw status`를 직접 실행한다. root가 아니면 `sudo -n`으로 실행한다(B4-1 sudoers 규칙 전제). 권한 거부는 UNKNOWN, `ufw`가 없거나 inactive이면 WARNING이다. 그 밖의 명령 오류는 ERROR이며, FAIL·PENDING이 없으면 종료 코드가 2가 된다 | `b4-2-lab`에는 `ufw`가 없어 WARNING이 나온다. B4-2 공식 요구에 없는 방화벽 구성과 B4-1 sudoers는 복제하지 않는다 |
| 프로세스 식별 | `pgrep -f`로 `AGENT_PROCESS_PATTERN` 정규식을 매칭하고 스크립트와 부모 PID는 제외한다. 표시 PID는 일치하는 리스너 소유 PID를 우선하며, 기본은 처음 일치한 PID다 | B4-2 실행 경로나 시작 시 확보한 PID로 범위를 좁힌다. PID 시작 시각을 함께 확인해 재사용과 다중 일치를 구분한다 |
| CPU | `/proc/stat`의 전체 CPU 카운터 두 번을 읽어 busy 비율 계산. `idle+iowait`을 유휴로 처리 | 대상 PID의 user/system CPU 증분과 실제 경과 시간, 코어 기준을 기록한다 |
| 메모리 | `/proc/meminfo`의 `MemTotal`과 `MemAvailable`로 시스템 사용률 계산. 프로세스 RSS 수집 없음 | 대상 PID의 RSS(KiB)를 같은 시간축으로 수집한다. 게스트 Swap 16 GiB가 켜져 있어 OOM 도달 시간이 길어질 수 있으므로 Swap 사용량도 함께 기록한다 |
| 관측 주기 | 한 번 호출하면 한 번 점검한다. 기록 단계에 도달해 쓰기에 성공한 경우에만 로그 한 줄을 추가한다. CPU 표본 간격 기본 1초(`MONITOR_CPU_INTERVAL`), B4-1 cron은 매분 호출 | 짧은 스파이크와 종료 시점을 포착할 반복 주기를 실험 설계에서 정하고 실제 표본 시각을 남긴다 |
| 종료 처리 | 처음부터 프로세스가 없으면 `PID:N/A`와 PROCESS FAIL을 남기며 전체 종료 코드 1. 조회 후 프로세스 종료를 다시 확인하거나 대상의 종료 코드를 수집하는 로직은 없음 | 마지막 생존 표본과 최초 미관측 시각, 실행 셸이 받은 종료 코드를 기록한다. 앱 로그 및 관찰 가능한 커널 증거와 대조한다 |
| 스레드 | TID·스레드 상태·대기 지점 수집 없음 | `ps -L` 또는 `top -H`로 TID·상태·CPU를 관측한다. 대기 지점은 접근 가능한 범위에서 관찰하고 로그 정체와 함께 해석한다 |

원본은 포트·소유 PID·환경 자원·로그 형식 점검용으로 유지할 수 있다. B4-2용 env 파일·대상 패턴과 연속 수집 추가는 이후 단계(M1 설계)에서 정한다. 이 단계에서는 원본을 검토만 했다.

## QA

- 제공 프로그램을 실행하지 않았다. 디컴파일·리버스 엔지니어링을 하지 않았다. 장애를 재현하지 않았다.
- Notion 미션 카드의 9항목·보너스·제출 기준은 1차 시도에서 확인했다. [evidence.md](evidence.md)의 항목은 모두 미착수다.
- 커밋 전 `git diff --check`, 상대 링크, 민감정보(`sk-`, `ghp_`, `github_pat_`, `AKIA`, 개인키 머리말, 로컬 사용자 경로) 검색, `git add -A -n`으로 문서 2개만 스테이징되는지 확인했다. 결과는 [검토 기록](#검토-기록)에 있다.
- [기존 M0 검토와 수정 이력](https://github.com/hyun02063185-AX-beginner/Codyssey_B4-2/blob/9ab2704c8c6d58bb1c1fb06986019e6fa0f1fa1e/docs/mission/RESUME.md#검토-기록)은 `9ab2704`에 그대로 남아 있다.

## 미해결

1. **공식 요구사항 전문의 영구 보관 위치**: 미해결. Notion 카드의 9항목은 Owner 요약이며 전문과 글자 단위로 대조하지 못했다. 보관 위치는 Owner 결정 대기다 (공개 저장소에 둘지 포함).
2. 이전 `ubuntu` Machine이 목록에서 사라진 이유: 미확인.
3. Codex 셸에서 OrbStack CLI가 `Stopped`·시간 초과를 보이는 원인 (실행 제한 또는 OrbStack 2.2.1): 미확인. 정상 세션에서 작업하므로 현재 작업에는 영향이 없다.
4. `orbctl push`·`pull` 실패: 이 Mac의 2.2.1에서만 관측했고 원인은 확인하지 않았다. 업데이트는 하지 않았다.
5. **Notion 미션 카드 불일치 (STOP/확인 필요)**: 카드에는 아직 VM 시작과 격리 환경 검증이 '대기'로 표시되어 있다. 이번 지시 범위에 Notion 수정이 없어 고치지 않았다. Owner가 확인한 뒤 카드를 이 기록에 맞춰야 한다.

## 검토 기록

| 차수 | 검토자 | 판정 | 내용 |
| --- | --- | --- | --- |
| M0.2-1 | Codex `b42-reviewer` (새 Herdr pane, `-s read-only -a never`, GPT-6.2-Sol high) | REVISE | 6건: ① Notion 카드가 환경 검증 대기로 남아 STOP/확인 필요 ② START의 `Running`·파일 전달 PASS 근거를 실측 주체·방향·2.2.1 범위로 한정 ③ Rebuild 5단계에 M1 승인 조건 명시 ④ 왕복 예제가 원본을 덮어쓰고 해시를 비교하지 않음 ⑤ `monitor.sh`의 root 직접 UFW 조회, 권한 거부 UNKNOWN, 조기 종료 시 레코드 없음 누락 ⑥ 사설 IP 공개. ②~⑥ 반영. ①은 Notion 수정이 지시 범위 밖이어서 미해결 5번과 Owner 확인으로 넘김. 검토자 셸에서 OrbStack이 `Stopped`여서 게스트 재측정은 하지 못했다. `orbctl run`의 `--` 거부는 재현됐다 |
| M0.2-2 | Codex `b42-reviewer` (같은 세션) | REVISE | 4건: ① 왕복 예제의 `rm -rf ~/b42`가 기존 파일을 지울 수 있음 → 고유 임시 디렉터리로 바꾸고 실제 실행해 확인 ② Rebuild 4단계의 push·pull 실패를 이 Mac의 2.2.1로 한정 ③ UFW 명령 오류의 ERROR·종료 코드 2와 로그 한 줄이 남는 조건 명시 ④ '샌드박스 밖' 표현과 원인 단정 충돌 → 원인 미확인으로 정리. 4건 모두 반영 |
| M0.2-3 | Codex `b42-reviewer` (같은 세션) | REVISE | 2건: ① 임시 디렉터리 생성이 실패해도 예제가 계속 실행됨 → `( set -eu ... )`와 `test`로 즉시 중단, 다시 실행해 세 해시 일치·정리 확인 ② 관측 주기 행의 '매 호출 로그' 표현을 기록 조건과 일치시킴. 모두 반영 |
| M0.2-4 | Codex `b42-reviewer` (같은 세션) | **PASS** | 남은 지적 없음. 이 행과 커밋 정보 외에는 PASS 판정 시점의 diff와 같다 |

## 커밋·push 및 다음 작업

- 시작 시 로컬 `feature/b42-lab-environment` HEAD `9ab2704`, `git ls-remote origin`에 `main` = `9ab2704`를 확인했다. 원격 작업 브랜치는 없었다. `git fetch origin`은 이번 세션에서 성공했다.
- 커밋 SHA는 커밋 안에 적을 수 없으므로 push 뒤 `git ls-remote origin feature/b42-lab-environment`로 확인하고 완료 보고에 기록한다.
- `main` 병합은 GPT 검토와 Owner 승인 전까지 보류한다.
- 다음: GPT 검토 → Owner의 M0 마감·M1 전환 승인 → 공식 원문 보관 위치 결정. M1에서는 바이너리를 게스트에 배치하고(정적 점검), 앱 실행 조건을 확인하고, 관측 스크립트를 설계한다. 제공 프로그램 실행·장애 재현은 그 단계의 Owner 승인을 받아야 한다.
