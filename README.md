# B4-2 컴퓨터가 갑자기 느려지거나 멈췄을 때 원인 찾아 고치기

코디세이 B4-2 미션 저장소입니다. 제공 프로그램 `agent-leak-app`이 일으키는 세 가지 장애(Memory Leak/OOM, CPU Spike, Deadlock)를 관제 데이터와 로그로 재현·분석하고, 장애마다 GitHub Issue 형식의 기술 리포트를 남깁니다. 재부팅이나 감이 아니라 증거로 원인을 추론하고 Before/After로 검증하는 것이 목적입니다.

## 현재 상태

| 항목 | 상태 |
| --- | --- |
| 단계 | **M1.2–M2 실제 장애 실험·리포트 — 작성 완료, GPT 검수·Owner 승인 대기** (2026-12-04) |
| START_GATE | **PARTIAL** — 실습 환경 PASS, 공식 원문 전문 보관 미해결. 근거는 [START.md](docs/mission/START.md#start_gate) |
| 실습 환경 | `b4-2-lab`(Ubuntu 24.04.5, x86_64)에 앱 배치 구조·실행 계정·환경변수·키(공식 지정 값과 일치 확인) 구성, 관제 도구 자체 시험 통과(M1.1 143/143, M1.2 worker 감시 추가 후 145/145, 합성 프로세스) |
| 장애 재현·리포트 | 제공 앱 15회 실행. OOM(MemoryGuard)·CPU(Threshold Violated)·Deadlock 재현과 전후 비교, Issue 형식 리포트 3건·보너스 작성. Mission Core 6/9 PASS, 1 PARTIAL(CPU 급상승 관측 안 됨), 2 검토 대기 — [evidence.md](docs/mission/evidence.md) |
| 주의 | 앱이 `0.0.0.0:15034`로 열리고 OrbStack 기본 설정이 이를 Mac LAN에 노출한다. 실습 전 [hands-on-guide.md §0](docs/hands-on-guide.md#0-시작-전에-꼭--포트-노출-확인) |
| 최신 재개 정보 | [docs/mission/RESUME.md](docs/mission/RESUME.md) |

## 관리 자료

| 자료 | 위치 | 역할 |
| --- | --- | --- |
| Notion 미션 카드 | [B4-2 미션 페이지](https://app.notion.com/p/3d462d4e038081e4afddc74379e1602b) | 운영 결정·미션 상태의 정본 |
| 운영 표준 | [코디세이 미션 운영 표준 v1.3](https://app.notion.com/p/42962d4e03808166a75fd2f5383b0d9e) | 생애주기·게이트·Herdr 협업 규칙 |
| 시작 정보 | [docs/mission/START.md](docs/mission/START.md) | 공식 요구사항 출처, 안전 제약, 시작 게이트 |
| 재개 기록 | [docs/mission/RESUME.md](docs/mission/RESUME.md) | 현재 상태, 검증 결과, 다음 작업 |
| 증빙 색인 | [docs/mission/evidence.md](docs/mission/evidence.md) | 공식 요구사항별 증빙 위치 |
| 관제 설계 | [docs/monitoring.md](docs/monitoring.md) | 배치 구조, CSV 형식, CPU·RSS 기준, 종료 감지 |
| 재실습 가이드 | [docs/hands-on-guide.md](docs/hands-on-guide.md) | 제공 앱으로 세 장애를 직접 재현·관찰·해석하는 순서와 실제 출력 |
| 기술 리포트 | [docs/reports/](docs/reports/) | OOM·CPU·Deadlock Issue 형식 리포트 3건, 보너스(스케줄링) |
| 관제 도구 연습 | [docs/lab-guide.md](docs/lab-guide.md) | 합성 프로세스로 관제 도구 사용법 익히기 |
| 에이전트 규칙 | [AGENTS.md](AGENTS.md) | 작업 전 읽을 순서와 권한 |
| 선행 미션 | [Codyssey_B4-1](https://github.com/hyun02063185-AX-beginner/Codyssey_B4-1) | Linux 실습 환경과 `monitor.sh` 원본 |

## 저장소 구성

| 경로 | 내용 |
| --- | --- |
| `bin/monitor.sh` | B4-1 Health Check(기본 모드) + B4-2 프로세스 연속 관측(`watch`) |
| `bin/run-agent.sh`, `bin/supervise.py` | 실험 실행 래퍼: 허용 명령·사전 검증, 실행 계정 전환, 관측 동시 시작, 종료 코드와 시그널 구분 기록 |
| `bin/check-env.sh` | 환경변수·경로·권한·포트 사전 검증 |
| `config/agent-app.env.example` | 게스트 `/etc/default/agent-app` 원본 (비밀값 없음) |
| `scripts/setup-lab.sh`, `scripts/guest-setup.sh` | 새 Mac에서 재구성 (반복 실행 안전) |
| `tests/` | 합성 테스트 프로세스와 관제 도구 자체 시험 |
| `docs/` | 미션 문서, 관제 설계, 실습 가이드, 리포트, 검토한 증거 발췌(`docs/evidence/`) |

## 실행 진입점

```sh
git clone https://github.com/hyun02063185-AX-beginner/Codyssey_B4-2.git
cd Codyssey_B4-2
git status -sb && git log --oneline -5
# AGENTS.md → docs/mission/START.md → docs/mission/RESUME.md 순서로 읽는다
scripts/setup-lab.sh --zip <제공 ZIP 경로> --key-file <저장소 밖 키 파일>   # 환경 재구성
# 이후 docs/hands-on-guide.md (먼저 §0 포트 노출 확인)
```

제공 ZIP, 바이너리, `secret.key`는 이 저장소에 없고 앞으로도 올리지 않습니다. 받는 방법과 확인 해시는 [START.md](docs/mission/START.md#제공-자료)에 있습니다.
