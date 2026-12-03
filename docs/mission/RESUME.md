# RESUME — B4-2 / M0 저장소 초기 구성

- Updated: 2026-12-03
- Repo / Branch / Base SHA / HEAD: `hyun02063185-AX-beginner/Codyssey_B4-2` / `main` / 없음(빈 저장소에서 시작) / 초기 문서 `266d1e7` 다음의 RESUME 갱신 커밋 — 최신은 `git log -1`
- Notion mission card / standard version: https://app.notion.com/p/3d462d4e038081e4afddc74379e1602b / v1.3 (2026-12-02)
- Phase / Gate: **M0** · START_GATE = **PARTIAL** · FEATURE/STORY/VISUAL_DESIGN/CONTENT/VISUAL_QA/RELEASE = 미진행
- Environment (2026-12-03 확인): macOS 15.7.7 x86_64 · shell `/bin/zsh` 5.9 · Herdr 0.9.5 (TUI 안에서 실행) · OrbStack 2.2.1 (VM 미시작) · 호스트 sudo 불가 · pane PATH 조정 없음
  - Lead: Claude Code 2.1.335, 모델 Opus 5.5, 추론 수준 미확인, 샌드박스 설정 미확인, 데몬 모드 해당 없음
  - Reviewer: Codex CLI 0.173.0, 모델 GPT-6.2-Sol, 시작 인자 `-s read-only -a on-request -c model_reasoning_effort=medium` (검토 중 화면에 "Model changed to gpt-6.2-sol high" 표시), `--no-daemon` 지정 안 함(실제 데몬 모드 미확인), hook 신뢰 안 함(Owner 선택)
- Changed files (초기 커밋 `266d1e7`): `README.md`, `AGENTS.md`, `.gitignore`, `docs/mission/START.md`, `docs/mission/RESUME.md`, `docs/mission/evidence.md` (모두 신규)
- Protected: 제공 ZIP·바이너리(저장소 밖), B4-1 저장소, B4-1 Machine `b4-lab`·`b4-recovery-test`

## 확인된 사실 (2026-12-03)

| 항목 | 결과 |
| --- | --- |
| 원격 저장소 | 공개, 기본 브랜치 `main`, 작업 전 커밋 없음(`git ls-remote` 결과 비어 있음) → 작업 지시에 따라 초기 문서 커밋을 `main`에 생성(아래 "커밋·push 상태") |
| 공식 요구사항 | Notion 카드에 Mission Core 9항목·보너스·완료 기준. 전문의 영구 보관 위치 없음 |
| 제공 ZIP | 교육장 Mac 로컬에만 있음. SHA-256과 내용 목록은 [START.md](START.md#제공-자료) |
| B4-1 | 원격 `main` `7657111`. 이 Mac에 로컬 clone 없음, Machine 존재 여부 미확인. **아무것도 변경하지 않음** |
| OrbStack | 2.2.1 설치. 이 Mac에서 처음 실행되는 상태였다. 조사 중 `orb list`가 OrbStack을 처음 시작시켰고(설정 폴더 `~/.orbstack` 생성), VM 시작은 시간 초과로 실패했다. Machine은 만들지 않았다 |

## QA

| 확인 | 결과 |
| --- | --- |
| 공개 저장소 보호 | `git check-ignore -q <경로>` → `agent-app-leak.zip`, `agent-app-leak/agent-leak-app-x86`, `agent-leak-app-x86`, `__MACOSX/._agent-leak-app-x86`, `secret.key`, `api_keys/secret.key`, `.env`, `logs/run.log`, `monitor.log`, `monitor.log.1`, `tmp/x` 모두 IGNORED. `README.md`, `docs/mission/START.md`는 제외 대상 아님. `git add -A -n`에 문서 6개만 나옴 |
| 문서 링크 | 상대 링크 17개 파일·제목 존재 확인, GitHub 링크 6개 HTTP 200. Notion 링크 2개는 Notion 커넥터로 열람 확인 |
| 민감정보 | `grep -rnE` 로 API 키(`sk-`, `ghp_`, `github_pat_`, `AKIA`), 개인키 머리말, 로컬 절대경로(`/Users/`) 검색 → 일치 없음 |
| 애플리케이션 실행·장애 재현 | **하지 않음** (M0 범위 밖) |

## 미확인

1. 공식 요구사항 전문의 영구 보관 위치, 그리고 Notion 목록과 전문의 일치 여부
2. OrbStack VM이 이 Mac에서 정상 시작되는지, Linux Machine 목록
3. B4-2 전용 격리 Machine을 만들 수 있는지 (B4-1 `bootstrap-orbstack.sh --machine` 재사용 가능 여부)
4. 제공 바이너리의 실행 조건(사용자·환경변수·키·포트·로그)과 대상 아키텍처 확정
5. B4-1 `monitor.sh`를 B4-2 대상 프로세스에 그대로 쓸 수 있는지 (프로세스 식별 기준 `AGENT_PROCESS_PATTERN` 등)

## 역할과 권한

- **역할 변경(작업 지시·Notion 카드와 다름):** 지시서는 Codex가 초기 구성, Claude Code가 독립 검토를 맡게 했다. 이번 M0 작업 지시는 Owner가 Claude Code 세션에 직접 주었고 그때 Herdr 세션에 Codex가 없었으므로, Claude Code가 환경 조사·초기 구성을 하고 Codex를 읽기 전용 독립 검토자로 띄웠다(역할 교환). 작성자와 검토자가 다르다는 원칙은 지켰다. Notion 카드의 "다음 액션" 갱신은 Owner 확인 대기.
- 독립 검토: 아래 "검토 기록" 참고.
- Codex: M1부터 지시서의 역할(환경·기술 검증)을 맡는다. commit·push 권한은 작업 지시를 따른다.

## 다음 작업

- 담당: GPT 결과 검토 → Owner 단계 전환 승인
- Owner 결정 필요:
  1. Notion 미션 카드의 "다음 액션"·역할 배치를 이번 역할 교환(Claude 구성, Codex 검토)에 맞게 고칠지
  2. 공식 요구사항 전문을 어디에 보관할지 (예: Notion 미션 카드 하위 페이지. 공개 저장소에 둘지는 Owner 판단)
  3. B4-2 전용 OrbStack Machine 이름과 생성 승인
- M1 첫 단계(승인 뒤): OrbStack VM 시작 확인 → B4-2 전용 Machine 생성 → B4-1 구성 재사용 범위 확인 → 바이너리 배치(해시 확인). 장애 재현은 그다음.

## Rebuild on a fresh Mac

1. `git clone https://github.com/hyun02063185-AX-beginner/Codyssey_B4-2.git`
2. Notion 운영 표준 → 미션 카드 → `AGENTS.md` → `START.md` → 이 파일 순서로 읽는다.
3. 제공 ZIP을 다시 받아 START.md의 SHA-256과 비교한다. 저장소 폴더 안에 두지 않는다.
4. M0 범위에서는 OrbStack 실행 상태만 확인한다. B4-1의 `scripts/bootstrap-orbstack.sh`는 기본 대상이 보호 대상 `b4-lab`이므로 **기본값으로 실행하지 않는다.** M1 승인 뒤 Owner가 정한 B4-2 전용 Machine 이름을 `--machine <이름>`으로 명시할 때만 쓴다.

## v1.1 기록

- WORK_LEVEL: L2 (문서 6개 신규, 코드·실행 없음, 보호 영역 있음)
- SCOPE: 변경 = 위 "Changed files" 6개 / 보호 = 위 "Protected"
- LEAD_AGENT: Claude Code
- REVIEW_AGENT: 아래 검토 기록
- REUSED_BASELINE: B4-1 `main` `7657111`의 인수인계 문서(읽기만)
- QA_RUN: 위 QA 표(명령과 결과 포함)
- CONTEXT_HANDOFF: 이 파일 + 초기 커밋
- USAGE: 미측정
- TOKEN_WASTE_OBSERVED: none

## 커밋·push 상태

- 초기 문서 커밋: `266d1e7ee442afa5a6af6edc3deb4f9df181517e` (문서 6개). `git push -u origin main` 성공, `git ls-remote origin`에서 `refs/heads/main` = `266d1e7` 확인 (2026-12-03).
- 이 절은 다음 커밋(RESUME 갱신)에서 기록했다. 커밋 안에 자기 SHA를 적을 수 없기 때문이다. 이 갱신 커밋도 `main`에 push한다.
- 작성자 정보: 이 PC에 git 사용자 설정이 없어, B4-1 공개 커밋과 같은 작성자 이름과 GitHub noreply 메일을 이 커밋에만 지정했다(전역 설정 변경 없음).
- 병합·PR·공개: 해당 없음(빈 저장소의 첫 커밋). GitHub Pages 미설정.

## 검토 기록

| 차수 | 검토자 | 판정 | 내용 |
| --- | --- | --- | --- |
| 1 | Codex (읽기 전용, Herdr pane) | REVISE | 8건: ① 커밋 전인데 커밋·push 완료처럼 기록 ② 새 PC 절차가 B4-1 복구 스크립트 기본값(`b4-lab` 대상) 실행을 안내 ③ 제출물 원문 문장 누락 ④ `b4-lab` 부재를 단정 ⑤ START_GATE 표에 Git 실행 계약·로컬 상태 누락 ⑥ Environment의 추론·샌드박스·승인·데몬·PATH 누락 ⑦ QA 명령·SCOPE 누락 ⑧ 역할 배치가 Notion 카드와 다름. 7건 반영, ⑧은 경위만 기록 |
| 2 | Codex (같은 세션, 재확인) | REVISE | ②③④⑤⑦ 해결 확인. ① 커밋 예정 문구, ⑥ Lead 샌드박스·Reviewer 데몬 모드 누락, 추가 1건("추적됨" 표현 부정확)을 지적 → 반영. ⑧ Notion 카드의 다음 담당 불일치는 **Owner 결정 대기**(Notion 미수정). SHA를 두 번째 커밋에 기록하는 방식은 타당하다고 판단 |
