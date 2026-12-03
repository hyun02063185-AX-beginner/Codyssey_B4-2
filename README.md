# B4-2 컴퓨터가 갑자기 느려지거나 멈췄을 때 원인 찾아 고치기

코디세이 B4-2 미션 저장소입니다. 제공 프로그램 `agent-leak-app`이 일으키는 세 가지 장애(Memory Leak/OOM, CPU Spike, Deadlock)를 관제 데이터와 로그로 재현·분석하고, 장애마다 GitHub Issue 형식의 기술 리포트를 남깁니다. 재부팅이나 감이 아니라 증거로 원인을 추론하고 Before/After로 검증하는 것이 목적입니다.

## 현재 상태

| 항목 | 상태 |
| --- | --- |
| 단계 | **M0 시작·사전 확인** (미션 실습 미시작) |
| START_GATE | **PARTIAL** — 근거는 [START.md](docs/mission/START.md#start_gate) |
| 장애 재현·리포트 | 미착수. M1은 GPT 검토와 Owner 단계 전환 승인 뒤 시작 |
| 최신 재개 정보 | [docs/mission/RESUME.md](docs/mission/RESUME.md) |

## 관리 자료

| 자료 | 위치 | 역할 |
| --- | --- | --- |
| Notion 미션 카드 | [B4-2 미션 페이지](https://app.notion.com/p/3d462d4e038081e4afddc74379e1602b) | 운영 결정·미션 상태의 정본 |
| 운영 표준 | [코디세이 미션 운영 표준 v1.3](https://app.notion.com/p/42962d4e03808166a75fd2f5383b0d9e) | 생애주기·게이트·Herdr 협업 규칙 |
| 시작 정보 | [docs/mission/START.md](docs/mission/START.md) | 공식 요구사항 출처, 안전 제약, 시작 게이트 |
| 재개 기록 | [docs/mission/RESUME.md](docs/mission/RESUME.md) | 현재 상태, 검증 결과, 다음 작업 |
| 증빙 색인 | [docs/mission/evidence.md](docs/mission/evidence.md) | 공식 요구사항별 증빙 위치 |
| 에이전트 규칙 | [AGENTS.md](AGENTS.md) | 작업 전 읽을 순서와 권한 |
| 선행 미션 | [Codyssey_B4-1](https://github.com/hyun02063185-AX-beginner/Codyssey_B4-1) | Linux 실습 환경과 `monitor.sh` 원본 |

## 실행 진입점

아직 실행할 프로그램이나 스크립트가 없습니다. 작업을 이어받는 사람과 에이전트는 다음 순서로 시작합니다.

```sh
git clone https://github.com/hyun02063185-AX-beginner/Codyssey_B4-2.git
cd Codyssey_B4-2
git status -sb && git log --oneline -5
# 이어서 AGENTS.md → docs/mission/START.md → docs/mission/RESUME.md 순서로 읽는다
```

제공 ZIP과 바이너리는 이 저장소에 없고 앞으로도 올리지 않습니다. 받는 방법과 확인 해시는 [START.md](docs/mission/START.md#제공-자료)에 있습니다.
