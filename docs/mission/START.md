# B4-2 실행 시작 정보

- Notion 미션 카드: https://app.notion.com/p/3d462d4e038081e4afddc74379e1602b
- 운영 표준: https://app.notion.com/p/42962d4e03808166a75fd2f5383b0d9e
- 표준 버전: **v1.4 (2026-12-12)** — 이 미션은 v1.3에서 시작했고 2026-12-20 현행 버전에 맞춰 표기를 갱신했다
- Git 실행 계약: [미션 시작 게이트](https://github.com/hyun02063185-AX-beginner/codyssey-mission-tech-glossary/blob/main/docs/mission-guides/mission-start-gate.md) · [저장소 스타터](https://github.com/hyun02063185-AX-beginner/codyssey-mission-tech-glossary/blob/main/docs/mission-guides/mission-repo-starter.md)
- 미션: **B4-2 — 컴퓨터가 갑자기 느려지거나 멈췄을 때 원인 찾아 고치기** (AI/SW 기초 · Linux와 OS)
- 작성: 2026-12-03 (M0) · 갱신: 2026-12-20 (START_GATE·표준 버전 정합화)
- 이어서 읽을 문서: [RESUME.md](RESUME.md)

## 공식 원문

| 자료 | 상태 |
| --- | --- |
| 공식 요구사항 전문 | 2026-12-03 Owner가 채팅에 제공했다. **2026-12-11 보관:** 전문에서 GPT가 추출한 요구사항·학습 목표 정리본(Owner 전달)을 비공개 Notion 페이지(미션 카드 하위, 공유하지 않음)에 받은 그대로 보관했다. **축자 전문 확보와 원본 PDF 직접 대조는 하지 않았다.** `secret.key` 지정 값은 정리본에 없다 |
| 공식 요구사항 목록 | Notion 미션 카드의 "Mission Core — 공식 요구사항" 9항목, 보너스 1항목, 완료 기준. Owner가 전문에서 옮긴 요약이며 전문과 글자 단위로 대조하지 못했다 |
| 공식 실행 조건 | M1.1 작업 지시에 Owner가 옮겨 적은 값: `AGENT_HOME=/opt/agent-app`, `AGENT_PORT=15034`, `AGENT_UPLOAD_DIR=$AGENT_HOME/upload_files`, `AGENT_KEY_PATH=$AGENT_HOME/api_keys`(키 파일이 아니라 `secret.key`가 들어 있는 디렉터리), `AGENT_LOG_DIR=/var/log/agent-app`, `MEMORY_LIMIT` 정수 50–512, `CPU_MAX_OCCUPY` 정수 10–100, `MULTI_THREAD_ENABLE` true/false, 일반 사용자로 실행. 전문과의 대조는 미확인 |
| `secret.key` 값 | 파일 `$AGENT_HOME/api_keys/secret.key`, 내용은 공식 테스트 지정 값. 지정 값은 Owner가 2026-12-03 채팅에 제공한 B4-2 공식 원문에 있다(작업 지시 M1.1 재개, 2026-12-04). **[Agent 실측 2026-12-04]** 호스트 키 파일과 게스트 `secret.key`가 지정 값 + 줄바꿈 1개(19 bytes)와 일치함을 SHA-256 비교로 확인했다(값 미출력). 일치하므로 파일을 바꾸지 않았다. 값과 값의 출처는 저장소에 적지 않는다. 앱 부팅 검증은 별개로 2026-12-04 M1.2에서 확인: 앱이 `[3/6] Checking Required Files [OK] ... Verified 'secret.key' with correct key string.`을 출력했다(값 미출력) |
| 제공 프로그램 | `agent-app-leak.zip` (아래 [제공 자료](#제공-자료)) |

이 저장소는 Notion의 목록을 요구사항 색인으로 쓰고([evidence.md](evidence.md)), 문장을 새로 만들거나 항목을 더하지 않는다. 전문이 보관되면 이 표의 위치를 갱신하고 목록과 대조한다.

**정리본 대조(2026-12-11):** Notion 카드 Mission Core 9항목·보너스·완료 기준과 위 실행 조건은 정리본과 모순이 없다. 정리본에서 새로 확인된 것: 학습 목표 네 줄, 보고서 필수 항목(발생 현상 · 재현 경로 및 객관적 증거 · 근본 원인 분석 · 임시 조치 및 결과 · Before & After 비교), 교착상태 학습 개념(식사하는 철학자들 문제 · 네 조건), 활용 도구(`htop`·`pstree`·`kill` 포함). 대조 기록: [glossary `story-s2-gate-record-v0.1.md`](https://github.com/hyun02063185-AX-beginner/codyssey-mission-tech-glossary/blob/main/content/mission-stories/main-m08/story-s2-gate-record-v0.1.md). 이 대조는 Mission Core 판정(6 PASS · #4 PARTIAL · #8·#9 대기)과 미검증 항목·제출 상태를 바꾸지 않는다.

## 완료 조건 (Notion 카드 기준)

- **필수:** Mission Core 9항목. 각 항목과 증빙 위치는 [evidence.md](evidence.md).
- **제출물:** OOM Crash, CPU Latency/Spike, Deadlock 각각 GitHub Issue 형식 기술 보고서 총 3건. 보고서마다 현상, 재현 증거, 근본 원인, 조치, Before/After 검증. PDF 또는 GitHub Repository 링크로 제출.
- **보너스(필수와 별개):** 로그 타임스탬프와 실행 순서로 스케줄링 알고리즘(Round-Robin/FCFS/Priority)을 추론하고 장단점과 적합한 서비스 유형 정리.
- 기능 완료, 학습 완료, 제출·동료평가 완료는 따로 판정한다.

## 제공 자료

ZIP과 바이너리는 **저장소에 올리지 않는다**(`.gitignore`로 차단). 새 PC에서는 코디세이에서 다시 받아 해시로 같은 파일인지 확인한다.

| 파일 | 크기(byte) | SHA-256 | 형식 |
| --- | --- | --- | --- |
| `agent-app-leak.zip` | 12,589,269 | `249c9c2841718cb29ef2ed680668f328f5ee253354090225347e130a2e456641` | ZIP: 바이너리 2개 + macOS 메타데이터(`__MACOSX/`) 2개 |
| `agent-leak-app-x86` | 6,502,016 | `7e0a19cfa80ece6b547a5008273661f0d4d71e526e96b51e0d0f341dd1bb3e40` | ELF 64-bit x86-64, Linux, stripped |
| `agent-leak-app-arm64` | 6,261,928 | `2edd8eb1b6ae40ac611afe880b864f0399ff0977bfd72d9d0fd98aa41ca6d1ff` | ELF 64-bit ARM aarch64, Linux, stripped |

M0.2에서 로컬 ZIP과 두 바이너리의 크기·SHA-256·ELF 아키텍처가 표와 일치했다. ZIP의 Unix 모드에는 두 바이너리 모두 실행 비트가 있다. Intel 호스트의 `b4-2-lab` 후보는 `agent-leak-app-x86`이다. 게스트의 `uname -m`으로 대상 파일을 확정하고, 전송 후 게스트 해시·실행 권한·ELF 인터프리터 경로를 확인한다. M0.2 재개에서 ZIP 내부 엔트리 해시까지 다시 일치함을 확인했다. M1.1에서 `agent-leak-app-x86`을 `b4-2-lab`의 `/opt/agent-app/agent-leak-app`(root:agent-runner 0750)에 배치했다. `scripts/setup-lab.sh`가 ZIP 해시, 게스트 아키텍처, 설치 전후 SHA-256을 확인한다. M1.1에서는 실행하지 않았고, M1.2–M1.4(2026-12-04, 승인)에서 `run-agent.sh --approved-app-run`으로 15회 실행했다. 디컴파일·리버스 엔지니어링은 하지 않았다.

## 개발 환경·복구

| 항목 | 2026-12-03 실제 확인 결과 |
| --- | --- |
| 호스트 | 교육장 Mac, macOS 15.7.7 (24G720), x86_64. M0 기록 기준 Intel Core i5-8600, 메모리 32 GiB |
| 호스트 sudo | 교육장 제약으로 사용 불가. `b4-2-lab` 내부 passwordless sudo는 확인 |
| Git·GitHub | 작업 시작 시 로컬 작업 브랜치와 원격 `main` HEAD `9ab2704` 확인. M0.2 재개 세션에서 `git fetch origin` 성공 |
| OrbStack | 2.2.1 (`2020100`). [Owner] 일반 호스트 터미널에서 정상 작동. [Agent] Claude Code 세션에서 `orbctl status` `Running`, `orbctl list` 정상. Codex 샌드박스 셸에서는 `Stopped`로 보인다. 업데이트하지 않음. 이 Mac의 2.2.1에서 `orbctl push`·`pull`은 실패했다. 파일 전달은 표준 입출력(왕복)과 `/mnt/mac`(호스트→게스트)으로 한다 |
| B4-1 환경 | 보호 대상 `b4-lab`, `b4-recovery-test`는 이 Mac의 `orbctl list`에 없다 (다른 PC 존재 여부는 판단하지 않음). 접근·변경하지 않았다. B4-1 원본 `7657111` 읽기 전용 열람. [B4-1 환경 인수인계](https://github.com/hyun02063185-AX-beginner/Codyssey_B4-1/blob/76571114afaa03983cab33016fa9b5d047e1a6e2/docs/b4-2-environment-handoff.md) |
| `b4-2-lab` | **PASS**. Owner가 생성. Ubuntu 24.04.5 LTS, x86_64(amd64), `running`, 일반 사용자, 내부 passwordless sudo, 메모리 15 GiB·Swap 16 GiB·디스크 373 GiB. `ps`·`top`·`ss` 기본 포함, `pstree`(`psmisc`)·`file`은 M0.2에서 설치. LISTEN 소켓 없음. Owner와 에이전트의 실측 비교는 [RESUME.md](https://github.com/hyun02063185-AX-beginner/Codyssey_B4-2/blob/4e4895ef9487a31ba238ed7dbb14caa1f46369d3/docs/mission/RESUME.md#orbstacklinux-확인-결과) |
| 앱 배치 (M1.1) | `/opt/agent-app/{agent-leak-app,upload_files,api_keys/secret.key,bin/monitor.sh}`, `/var/log/agent-app`. 실행 계정은 B4-2 전용 `agent-runner`(sudo 없음, 로그인 불가). B4-1 사용자·그룹·ACL·SSH·UFW는 복제하지 않았다. 구조와 권한은 [monitoring.md](../monitoring.md#2-게스트-배치-구조) |
| `monitor.sh` (M1.1) | B4-1 원본(`7657111`)을 그대로 가져와 Health Check를 기본 모드로 두고, 프로세스 연속 관측 `watch` 모드를 추가했다. 실행 래퍼 `run-agent.sh`·`supervise.py`와 사전 검증 `check-env.sh`도 추가했다. 합성 프로세스 자체 시험 M1.1 143/143, M1.2(worker 감시 추가) 145/145. [monitoring.md](../monitoring.md) |

**실습 환경 복구:** Owner가 승인한 전용 Machine 이름은 `b4-2-lab`이다. 정상적인 호스트 터미널에서 Machine 목록을 확인한 뒤 대상이 없으면 이 이름으로만 생성한다. 게스트 명령은 항상 `-m b4-2-lab`으로 대상을 명시한다. B4-1 Agent도 TCP 15034를 사용한다. 각 미션을 별도 머신에서 수행하고, B4-2 게스트의 리스너를 따로 확인한다.

**새 PC에서 재개:** 이 저장소를 clone하고 제공 ZIP을 다시 받아 `~/Downloads/`에 둔다. Mac 터미널의 저장소 루트에서 `bash scripts/prepare-demo.sh --bootstrap`을 실행한다. 키가 없으면 화면에서 입력한다. 수동 구성은 `scripts/setup-lab.sh --zip <ZIP> --key-file <저장소 밖 키 파일>`(Machine이 없으면 `--create-machine`)과 [재실습 가이드 §0-1](../hands-on-guide.md#0-1-앱을-띄우기-전에-가짜-리스너로-전달-경로-확인-필수)을 따른다. 학습자용 순서는 [lab-guide.md](../lab-guide.md).

## 안전 제약

- 제공 바이너리를 디컴파일하거나 리버스 엔지니어링하지 않는다. 동작은 실행·관찰한 범위까지만 쓴다.
- 제공 ZIP·바이너리·`secret.key`·실제 비밀값을 이 **공개** 저장소에 올리지 않는다.
- B4-1 저장소와 B4-1 Machine(`b4-lab`, `b4-recovery-test`)을 변경하지 않는다. B4-1 스크립트는 읽거나 새 B4-2 Machine에 적용할 때만 쓴다.
- 장애 재현은 격리된 B4-2 전용 Linux 환경에서만 한다. 호스트 macOS에서 실행하지 않는다.
- M0·M1.1에서는 제공 애플리케이션을 실행하지 않았다. M1.2–M1.4 실행은 2026-12-04 작업 지시("실제 미션 수행 및 증적 확보 통합 작업")로 승인되었고, `b4-2-lab`에서 `run-agent.sh --approved-app-run`과 실행 시간 제한으로만 했다. `run-agent.sh`는 `--approved-app-run` 없이는 `/opt/agent-lab/tests/`의 합성 도구만 실행하고, 승인이 있으면 제공 앱만 실행한다.
- (이 저장소의 안전 제약, 공식 요구사항 아님) 외부 네트워크·LAN에 포트를 공개하지 않는다. OrbStack이 게스트 포트를 Mac의 `127.0.0.1`로만 전달하는 것(`machines.forward_ports: true`, LAN 노출 꺼짐)은 외부 공개가 아니다. 합성 테스트의 리스너는 127.0.0.1에만 바인딩한다. 예외는 하나다. Owner가 OrbStack LAN 노출 대응을 승인·적용한 뒤, 제공 앱 실행 전에 그 효과를 확인하는 가짜 리스너(60초, `0.0.0.0:15034`, 데이터 송신 없음, `b4-2-lab` 안)뿐이다([hands-on-guide.md §0-1](../hands-on-guide.md#0-1-앱을-띄우기-전에-가짜-리스너로-전달-경로-확인-필수)). **2026-12-04 발견:** 제공 앱은 `0.0.0.0:15034`로 열리고(앱 동작이라 바꿀 수 없음), OrbStack 기본 설정 `machines.expose_ports_to_lan: true`가 이를 Mac의 `*:15034`로 전달한다. 앱 실행 중 Mac LAN 주소로 접속이 됐다. 호스트 전체 설정이라 바꾸지 않았다. 다음 실행 전에 Owner가 결정한다([hands-on-guide.md §0](../hands-on-guide.md#0-시작-전에-꼭--포트-노출-확인)). **이후(Owner 확인, 2026-12-11 전달):** `machines.expose_ports_to_lan: false`로 바꾸었고, 가짜 리스너(게스트 `0.0.0.0:15034`)에 대해 Mac 리스너가 `127.0.0.1:15034`뿐임을 확인했다. 다른 컴퓨터 접근, 리스너 종료 후 정리, 실제 앱 재실행 상태는 미검증이다.
- 공식 원문에 없는 내용을 공식 요구사항으로 쓰지 않는다. Notion의 "실습 계획(초안)"과 "주의" 문장은 계획이며 요구사항이 아니다.
- 실제로 확인하지 않은 결과를 PASS로 쓰지 않는다.

## 현재 단계·Owner 결정

- 단계: **M1.2–M2 실제 장애 실험·리포트 — `main` 병합 완료**(PR #3, 병합 커밋 `8bd6008`, 2026-12-04 13:01 KST). M1.1은 PR #2(`3433d60`)로 병합되었다. 요구사항 8·9의 판정, Issue 등록, 제출은 아직이다. 2026-12-11 README·동료평가 안내서 정비는 PR #4(`6659f45`)로 병합되었다. 2026-12-20 동료평가 시연 정비는 PR #5(`55f1a5f`)로 병합되었고, AI 사전평가 1차 보완은 `feature/b42-ai-assessment-r1`에서 진행 중이다([RESUME.md](RESUME.md)).
- Owner 결정(2026-12-03 M1.1): 실행 계정은 전용 `agent-runner`로 한다. `secret.key`는 2026-12-04 작업 지시에서 Owner가 알려 준 B4-2 공식 지정 값과 설치된 파일이 일치함을 확인했다(위 표).
- Owner 결정(Notion 카드): 운영 표준 적용, 지정 저장소 사용, 격리 환경에서 실행, 원본 바이너리 공개 업로드 금지, 디컴파일 금지.

## START_GATE

**PASS** (2026-12-11, Owner 승인). 운영 표준 시작 게이트 §6 예외 조항("공식 원문이 없어도 출처가 확인된 요구사항이 착수에 충분하면 그 출처를 적고 PASS")을 적용해, 공식 전문에서 추출한 요구사항 정리본(비공개 Notion 보관)과 Notion 카드의 대조 결과를 근거로 인정했다. 축자 전문 확보·원본 PDF 직접 대조는 하지 않았다. 이전 판정: PARTIAL (2026-12-04 M1.1 마감 시, 원문 보관 미해결).

| 조건 | 상태 |
| --- | --- |
| 미션 ID·공식 제목 | 확인 |
| Notion 미션 페이지 | 확인 (재사용, 새 페이지 없음) |
| GitHub 저장소 | 확인 (빈 공개 저장소에 이 초기 문서를 처음 커밋) |
| 현행 운영 표준 | 확인 (Notion v1.4, 2026-12-20 조회) |
| Git 실행 계약 | 확인 — 미션 시작 게이트·저장소 스타터가 glossary `main`에 있고 v1.4 표기 (링크는 이 문서 머리) |
| 로컬 상태 | M0.2 병합 `main` = `4e4895e`. M1.1은 여기서 `feature/b42-app-monitoring`를 만들었다. 커밋·push 상태는 [RESUME.md](RESUME.md#커밋push-및-다음-작업) |
| Owner 목표·결정 | Notion 카드 및 M0.2 작업 지시 확인 |
| 공식 원문 | **PASS** (2026-12-11, Owner 승인) — 요구사항 정리본 비공개 Notion 보관·대조(위 [공식 원문](#공식-원문)). 축자 전문·원본 PDF 미대조 |
| 실습 환경 | **PASS** — `b4-2-lab` 게스트 실측(Owner·Agent 각각), 관제 도구 준비. 파일 전달은 표준 입출력 왕복 SHA-256 일치, `/mnt/mac`은 호스트→게스트만 확인 |
| 제공 자료 | 호스트 ZIP·ZIP 내부 엔트리 해시 일치. M1.1에서 게스트 배치, 설치본 SHA-256 일치, `agent-runner` 실행 권한 확인(정적 검사, 실행 안 함) |
