# RESUME — B4-2 / 추가 실험: CPU·메모리 보호 동작의 경계 (2026-12-30)

> **2026-12-30 · 실험과 보고서 작성 완료. GPT 검수 대기, `main` 미병합.** 작업 지시 "B4-2 추가 실험"에 따라 `main` `999991b`(PR #10 병합)에서 `experiment/b42-resource-thresholds`를 만들었다. 제공 앱을 `b4-2-lab`에서 **38회 순차 실행**했다(지시서가 실행 승인). **기존 증적 · 리포트 · Wrapper · Watch · 시연 프로그램 · 요구사항 판정 · 미션 스토리 변경 없음**(6/9 PASS, 1 PARTIAL, 2 작성·검토 대기. AI 사전평가 18/20 유지).

- 작업 커밋 `53993ec`(이 기록은 바로 뒤 커밋)
- 보고서: [resource-thresholds.md](../experiments/resource-thresholds.md) · 증거: [evidence/resource-thresholds/](../evidence/resource-thresholds/)
- 실험 · 분석 · 문서 **Claude Code Opus 5.6 Medium**. Codex 미사용 · REVIEW_AGENT: GPT — 대기

| 설정 | 계속 동작 | 앱 자체 종료 | 경계 반복 |
| --- | --- | --- | --- |
| `CPU_MAX_OCCUPY`(메모리 512) | 10~50: cooldown 반복 | 51~100: 위반 로그 뒤 SIGTERM | 49 2회, 50 3회, 51 3회 — 결과 일치 |
| `MEMORY_LIMIT`(CPU 30) | 257~512: 정리 후 반복 | 50~256: MemoryGuard, SIGKILL | 256 3회, 257 3회 — 결과 일치 |

- worker CPU는 1초 표본 최대 4~17%로 앱의 Current Load(최대 58.30%)와 다르다. **CPU 급상승은 이번에도 관측하지 못했다.**
- Heap과 RSS는 약 18MiB 차이로 함께 움직인다. Heap이 25MB씩 늘어 실제 반응 지점은 설정값 이상의 첫 25MB 배수이다.

| 파일 | 변경 |
| --- | --- |
| `docs/experiments/` | 보고서와 그래프 4개(신규) |
| `docs/evidence/resource-thresholds/` | 실행별 증거 38개, 집계 3개, 사전 점검 기록(신규) |
| `scripts/experiments/` | 순차 실행 `run-thresholds.sh`(기존 Wrapper 호출), 증거 추출 · 집계 `thresholds.py`, 그래프 `threshold_charts.py`(신규) |
| `.gitignore` | `experiments/` 규칙이 새 문서 폴더까지 무시해 예외 2줄 추가. 원본 기록 파일 이름의 차단은 그대로 |

| 검증 | 결과 |
| --- | --- |
| 실험 전 `prepare-demo.sh --bootstrap` | PASS 27 / FAIL 0. 루프백 전달 5회 확인 |
| 매 실행 전후 점검 | 38회 모두 프로세스 · 포트 정리, `oom_kill` 0 → 0, 관측 `complete` |
| 실행 중 Mac 포트 표본 3,259개 | 루프백 3,190, 리스너 없음 69, LAN 노출 0 |
| 집계값 독립 재계산(`awk`) | RSS · CPU 최대값 38회 모두 일치. 나머지 열은 도구 집계만 |
| 실험 후 `prepare-demo.sh` | PASS 26 / FAIL 0 / SKIP 1(전달 경로 실측) |
| `demo-test.sh` / `prepare-demo-test.sh` | 36/36 · 113/113 (시연 파일은 변경 없음) |
| 문서 상대 링크 77개 | 깨진 것 0 |

**남은 사항**
- 50.00%와 51.00% 사이의 정확한 종료 기준, 고정 조건 밖의 조합, 150초 이후 동작은 미확인이다. 경계 밖 조건은 대부분 1회 실행이다.
- 기존 CPU 리포트의 "40·50·60 경계 미시험", OOM 리포트의 "256과 300 사이 미시험" 문장은 당시 기록으로 두었다. 이번 결과를 연결할지는 검수에서 정한다.
- 아래 이전 기록의 "`main` 미병합"은 당시 상태이며 PR #10으로 병합됐다.

**다음:** GPT 검수(경계 해석, 사실과 추론 구분, 판정 불변 확인) → Owner 승인 → 병합과 미션 스토리 반영 여부 결정.

---

# 이전 기록 — B4-2 / 최종 정비: 미션 스토리 연결 (2026-12-29)

> **2026-12-29 · 구현과 Claude 검수 완료. GPT 최종 검수와 Owner 승인 대기, `main` 미병합.** 작업 지시 "B4-2 미션 최종 정비 및 마무리"에 따라 `main` `76f5521`(PR #9 병합)에서 `docs/b42-final-alignment`를 만들었다. **제공 앱 실행 없음. 시연 명령 · 실행 조건 · 관제 · 실측 데이터 · 요구사항 판정 변경 없음**(6/9 PASS, 1 PARTIAL(CPU 관측), 2 작성·검토 대기. 스택 추적 미확보, AI 사전평가 18/20 유지).

- 작업 커밋 `7c6bfb8`(이 기록은 바로 뒤 커밋)
- 구현 **Codex GPT-6.2 Sol Medium** · 지시서 작성, 검수, 기록, 커밋 **Claude Code Opus 5.6**
- 연결 대상: `codyssey-mission-tech-glossary@170f45a`(PR #78 병합, GitHub Pages 배포 성공)

| 쪽 | 제목 | 주소 | 연결한 곳 |
| --- | --- | --- | --- |
| 9 · 10 · 11 | 스레드와 공유 자원 · 교착상태의 발생 원리 · 교착상태의 관찰과 진단 | `screen=9` · `10` · `11` | 시연 메뉴 3, STEP 5, 진단 항목 |
| 12 | 교착상태의 조치와 예방 | `screen=12&v=2` | 시연 메뉴 3, STEP 5, true/false 비교, 근본 예방, 코드 개선 |
| 13 | 세 가지 장애 종합 정리 | `screen=13` | 시연 메뉴 4, STEP 6, 리포트 · 증거 · 치명도 · 대응 순서 · 회고 |

`screen=12`만 쓰면 하위 호환 처리로 13쪽이 열린다. 12쪽 링크에는 반드시 `v=2`를 넣는다. 1~8쪽과 SQ-1~3 링크는 그대로이다.

| 파일 | 변경 |
| --- | --- |
| `scripts/demo.sh` | `story()`의 번호 · 제목 · 주소만. `url`을 지역 변수로 선언 |
| `docs/peer-review.md` · `peer-review-detail.md` · `peer-review-checklist.md` | 스토리 링크와 제목. 답변 문장은 그대로 |
| `tests/demo-test.sh` | 기존 36개 유지. 메뉴 3과 메뉴 4의 번호 · 제목 · 전체 주소 검사를 기존 사례에 추가 |

| 검증 | 결과 |
| --- | --- |
| 공개 사이트 | 1~13쪽, SQ-1~3, 옛 `screen=12`를 Chrome으로 열어 화면 번호 · 제목 · 이동 주소 확인 |
| Bash 문법 · `git diff --check` | 통과 |
| `demo-test.sh` / `prepare-demo-test.sh` | 수정 전후 모두 36/36, 113/113 |
| 새 검사의 결함 검출 | 복사본에서 `v=2`를 빼거나 메뉴 4를 12로 바꾸면 해당 시험이 실패 |
| Markdown 19개 파일 | 상대 링크 579개와 앵커, 참조 링크 128개 확인, 깨진 것 0 |
| 옛 제목 · 옛 주소 | 0건. RESUME의 과거 기록은 고치지 않음 |

**남은 사항**
- 시험 묶음 4개를 동시에 돌렸을 때 복사본 두 곳에서 `viewer` · `offset` 사례가 `FileNotFoundError`로 실패했다. 단독으로 다시 돌린 3회는 모두 36/36이다. 부하가 클 때만 나타난 것으로 보이며 원인은 확인하지 않았다. 시험은 한 번에 하나씩 실행한다.
- 실제 앱으로 하는 시연은 이번에 다시 하지 않았다. 스토리 링크는 Chrome에서만 확인했다.
- 공식 동료평가 문항 미확보, GitHub Issue 미등록, 리포트 검토 대기는 이전과 같다.

## 학습자료 제작 회고

이번 미션 스토리 개선에서 확인한 원칙이다. 향후 my-tech-story 스킬을 통합 개선할 때 쓸 자료이며, 이번에 스킬 저장소는 바꾸지 않았다.

| 원칙 | 이번에 확인한 것 |
| --- | --- |
| 페이지 수보다 학습 단계의 완결성을 우선한다 | 12장에 맞추려 하지 않고 발생 → 진단 → 조치 · 예방 → 종합의 13장으로 나눴다 |
| 서로 중복되는 개념은 통합한다 | 별도 심화 3화면이 본편과 겹쳐 본편으로 합쳤다 |
| 그림과 시뮬레이션은 학습 흐름상 필요한 위치에서 제공한다 | 철학자 문제는 발생 원리(10쪽), 예방 시뮬레이션은 조치와 예방(12쪽)에 두었다 |
| 상세 설명은 그림의 의미를 보충하며 본편을 대체하지 않는다 | 예방 방법 비교표를 상세 설명에서 화면으로 옮겼다 |
| 실측, 추론, 이론적 예시를 구분한다 | 12쪽에서 실제 조치 결과와 이론적 제안을 나눠 표시했다. 검수자가 제안한 문장 2개도 증거보다 앞서 있어 바로잡았다 |
| 동료평가 시연과 미션 스토리의 연결을 유지한다 | 쪽 번호가 바뀌면 공개 문서의 옛 링크가 어디로 가는지 먼저 정하고, 문서 · 시연 메뉴 · 시험을 함께 고친다 |

## GPT 최종 검수 요청

`git diff 76f5521..docs/b42-final-alignment`를 대상으로 다음을 확인한다.
1. 체크리스트의 진단 → 11, 조치 · 검증 → 12, 종합 보고 → 13 연결이 항목 내용과 맞는지. 진단 항목에는 기존 9 · 10 연결도 남겼다.
2. 12쪽 링크에 `v=2`가 빠진 곳이 없는지.
3. 시연 명령, 실측, 판정이 바뀌지 않았는지.

**다음:** GPT 최종 검수 → Owner 승인 · 병합 → Notion 미션 카드에 최종 상태 반영.

---

# 이전 기록 — B4-2 / 시연 화면 UX 개선 (2026-12-29)

> **2026-12-29 · Owner 확인 완료, push·`main` 병합 승인.** 작업 지시 "B4-2 시연 화면 UX 개선"에 따라 `main` `7087797`(PR #8 병합)에서 `feature/b42-demo-ux`를 만들었다. B5-1 M2.5의 화면 단위 진행을 `scripts/demo.sh`에 적용했다. **제공 앱 실행 · 장애 조건 · Wrapper · Watch · 증적 · 리포트 · 요구사항 판정 변경 없음**(6/9 PASS, 1 PARTIAL, 2 작성·검토 대기. AI 사전평가 18/20 유지). 아래 이전 기록의 "`main` 미병합"은 당시 상태이며 PR #8로 병합됐다.

- 작업 커밋 `669ed98`(화면 단위 진행), `66ebf2d`(y/N 제거. 이 기록은 바로 뒤 커밋). Owner가 확인 후 push와 병합을 승인해 에이전트가 PR로 진행
- **Claude Code Opus 5.6**(구현 · 자체 검증 · 커밋) · REVIEW_AGENT: Codex GPT-6.2 Sol High — **검토 대기(미실시)** · WORK_LEVEL L2

| 파일 | 변경 |
| --- | --- |
| `scripts/demo.sh` | 단계마다 화면 초기화, 상단에 장애 유형 · 단계 · `화면 n / N` · 모드 표시. 실제 시연과 기록 학습 모두 10화면, 메뉴 4는 2화면 |
| `scripts/demo_view.py` | 관제 기록과 결과 요약을 따로 출력(`record-summary`). 제목은 `demo.sh`가 표시 |
| `tests/demo-test.sh` | 기존 32개를 새 화면 순서에 맞춰 유지, 4개 추가(실제 시연 화면 분리, 기록 학습 화면 분리, `TERM=dumb`, 관제 중 Enter 입력) |
| `docs/peer-review.md` | 화면 순서와 조작 안내 |

**설계 판단**
- 메뉴도 화면을 비우므로, 점검 실패 · 중단 · 정리 미확인 안내가 읽기 전에 사라질 수 있다. 이 경우 Enter를 기다린 뒤 메뉴로 돌아간다.
- 관제 중에 누른 Enter가 결과 화면을 건너뛰지 않도록 실행이 끝나면 밀린 입력을 버린다.
- **Owner 결정(2026-12-29):** 지시서 6번은 실행 승인 유지였으나, 화면 검수 뒤 실행마다 묻던 y/N을 뺐다(Enter만 누르면 거부로 처리되어 시연이 끊김). 그 밖의 화면은 좋다는 의견이다. 실제 시연의 조건 화면에서 Enter를 누르면 바로 실행한다. 그 화면에 실행 안내와 취소 방법(Ctrl-C)을 표시하고, 미리 누른 Enter는 버리며, 터미널 입력이 아니면 실행하지 않는다. 실행 직전 점검은 그대로다. After 거부 뒤 기존 기록으로 비교하던 경로는 없어졌다.
- 초기화는 표준 입력과 출력이 모두 터미널이고 `TERM`이 `dumb`이 아닐 때만 한다. 스크롤 기록은 지우지 않는다.
- B5-1의 이전 화면 보기(`B`)는 지시 범위에 없어 넣지 않았다.

| 검증 | 결과 |
| --- | --- |
| 수정 전 기준선 | `demo-test.sh` 32/32, `prepare-demo-test.sh` 113/113 |
| 수정 후 | `demo-test.sh` 36/36, `prepare-demo-test.sh` 113/113 |
| 복사본에서 동작을 하나씩 제거(`669ed98` 기준) | 확인 대기 제거 14건, 입력 버리기 제거 1건, 터미널 조건 제거 5건 실패 — 새 시험이 결함을 잡음 |
| 실제 Mac, PTY 80×24, 기록 학습으로 메뉴 1~4 | 화면 분리 · 번호 · 종료 정상. 관제 출력(최대 61줄)과 메뉴 4 비교(39줄)는 24줄보다 길어 스크롤 필요 |

**미확인:** (1) 제공 앱을 실행한 새 화면 흐름과 실행 중 Ctrl-C — 에이전트는 stub으로만 확인. Owner가 "다 확인했다"고 전달했으나 항목별 결과는 받지 않음 (2) Windows Git Bash의 화면 초기화와 기록 학습 (3) Codex 독립 검토.

**Notion:** 미션 카드의 main SHA와 단계가 PR #8 병합 전 상태다. 이 작업에서는 수정하지 않았다.

**다음:** 동료평가 시연 연습. 남은 항목은 위 미확인과 Notion 카드 갱신.

---

# 이전 기록 — B4-2 / 동료평가 시연 간소화 (2026-12-28)

> **2026-12-28 · 세 장애 실시간 검증 완료, 화면 출력 개선 후 재확인과 Owner 검수 대기.** 작업 지시 "B4-2 동료평가 시연 간소화"에 따라 `feature/b42-demo-preparation`(`b5173b5`, `main` 미병합) 위에 `feature/b42-simple-demo`를 만들었다. 터미널 하나에서 `bash scripts/demo.sh`로 세 장애를 시연한다. **증적 · 리포트 · Wrapper · Watch · 준비 스크립트 · 요구사항 판정 변경 없음**(6/9 PASS, 1 PARTIAL, 2 작성·검토 대기. AI 사전평가 18/20, #5·#15 미통과 유지).

- **Codex GPT-6.2 Sol High**(구현 · 1차 검토 반영) · **Claude Code**(지시서 · 독립 검토 · 실제 환경 확인 · 소수정 · 커밋)

| 파일 | 변경 |
| --- | --- |
| `scripts/demo.sh` (신규) | Mac 메뉴. 시작할 때와 매 실행 전 `prepare-demo.sh` 점검, 실행마다 승인(기본 No), 기존 Wrapper 호출, 실행 중 Mac 포트 1초 감시, 중단·정리 확인 |
| `scripts/demo_view.py` (신규) | Wrapper·Watch 기록과 기존 증적을 읽어 같은 화면으로 표시. 게스트에 배포하지 않고 표준 입력으로 전달 |
| `tests/demo-test.sh` (신규) | stub·PTY 시험 32개, 약 12초 |
| `docs/peer-review.md` | 미션 소개 · 구조도 · 메뉴 진행 안내로 새로 씀 |
| `docs/peer-review-detail.md` (신규) | 이전 `peer-review.md` 본문을 그대로 옮긴 명령어 실습 문서 |
| 체크리스트 · 명령어 안내서 · README | 공식 9항목·AI 20항목의 확인 위치(메뉴 / 스토리 / 보고서·증거) 표, 링크 정리 |

**설계 판단**
- **현재 실행의 로그 구분:** Wrapper가 실행 직전에 남기는 `app-logdir-before.txt`의 앱 로그 크기 이후만 읽는다.
- **중단:** `orbctl`에 TERM만 보낸다. TERM이 `sudo`를 거쳐 `supervise.py`까지 전달되는 것을 합성 Agent로 확인했다(약 2초에 정리). KILL을 보내면 Wrapper의 정리 절차가 사라진다.
- **시간 제한:** 메모리·CPU 60초, 교착상태 40초. 기존 실측(최대 150초)과 다르므로 비교표에 제한 시간을 함께 표시한다.
- **구조도:** 자동 시연 프로그램은 Mac에서 돌며 게스트의 Wrapper를 호출하므로, 지시서의 그림과 달리 Mac 쪽에 그렸다.

| 검증 | 결과 |
| --- | --- |
| `tests/demo-test.sh` / `tests/prepare-demo-test.sh` | 31/31 · 113/113 |
| 기록 학습 화면 3종과 비교 메뉴, 증적 파싱값 | 원본과 일치 |
| 실제 Mac: 메뉴 진입, 승인 거부, 입력 대기 중 Ctrl-C·TERM·HUP | 정상. 거부하면 앱을 시작하지 않음 |
| 게스트: 뷰어로 기존 실행 기록(`peer-run`) 읽기 | 정상(읽기 전용) |
| 제공 앱 실시간 시연(Owner 승인 7회, 메뉴 1~3 Before/After 6회 + 메모리 Before 1회) | 6회 모두 예상한 결과. 화면의 생존 시간·PID·최대 RSS·CPU·Load를 게스트 원본 CSV·로그에서 따로 계산한 값과 대조해 일치. 매번 잔류 없음 |
| 실행 중 Mac 포트(1초 간격 별도 기록 330회) | 206회 `127.0.0.1:15034`, 124회 리스너 없음, LAN 노출 0회 |
| 문서 링크·앵커 579개, bash 블록 101개 | 오류 0 |
| Claude 검토 | 차단 3 · 권고 8 → 모두 반영 확인 |

**실시간 시연 관측값(2026-12-28, 이름 `demo-*`, 게스트에만 보관. 저장소 증적에는 추가하지 않음)**

| 실행 | 생존 | 최대 RSS | 최대 CPU(프로세스 / 앱 Load) | 종료 |
| --- | --- | --- | --- | --- |
| 메모리 128 → 256 | 17.4초 → 32.6초 | 143.1 → 268.0 MiB | 4.01 → 5.00% / – | 둘 다 MemoryGuard 자체 종료(추론) |
| CPU 100 → 30 | 27.2초 → 60초 제한 | 18.0 → 493.4 MiB | 5.01 → 7.00% / 53.89 → 30.00% | 앱 CPU 보호(추론) → 시간 제한 |
| 교착상태 true → false | 40초 제한 → 40초 제한 | 18.0 → 318.3 MiB | 0.00 → 6.00% / – → 30.00% | 둘 다 시간 제한. true는 마지막 로그 후 30.0초 정지 |

입력을 기다리지 않고 자동으로 넘겼을 때 메뉴당 57 · 95 · 86초가 걸렸다(설명 시간 제외).

**실시간 검증에서 찾아 고친 문제:** `orbctl`은 표준 출력이 터미널이면 제어 문자와 커서 위치 질의를 보낸다. 화면이 깨지고 터미널의 응답이 다음 입력에 섞일 수 있어, 뷰어 출력을 이름 있는 파이프로 받아 표시하도록 바꿨다. stub도 같은 동작을 흉내 내게 해 수정 전 13건 실패, 수정 후 31건 통과를 확인했다. 수정 후에는 실제 `orbctl`로 기존 기록만 재생했고 제공 앱은 다시 실행하지 않았다.

**화면 출력 개선(작업 지시 "시연 화면 출력 개선", Claude Code 직접 구현)**

- **계단식 출력의 원인:** `orbctl`은 표준 입력·출력·오류 중 하나라도 터미널이면 터미널을 raw 모드로 바꾼다(`OPOST`·`ICANON`·`ECHO`·`ISIG` 해제, 무해한 `echo`로 실측). LF가 왼쪽 끝으로 돌아가지 않고, Ctrl-C도 신호가 되지 않는다. TERM·KILL로 끝나면 `ICANON`·`ECHO`가 꺼진 채 남는다. 바로 위의 제어 문자 수정은 표준 오류를 터미널에 남겨 둬서 이 문제를 막지 못했다.
- **수정:** `demo.sh`의 모든 `orbctl` 호출에 터미널을 넘기지 않는다. 시작할 때 `stty` 상태를 저장하고 실행 뒤와 종료 때 복구한다. 실행·중단·정리 절차는 그대로다.
- **표시:** 앱 로그 기본색, CRITICAL 붉은색, Linux 관제 파란색, 종료·정리 확인 녹색. 앞머리로도 구분된다(`NO_COLOR`, `TERM=dumb`에서는 색 없음). 날짜·밀리초·`[INFO]`는 화면에서만 줄이고, 관제에도 같은 형식의 시각을 붙였다. TID 상태는 바뀔 때만 표시한다.
- **문구:** `Worker 소멸 확인 (no)` → `Worker 잔류 없음`, `Heap(앱 내부 Heap 지표)`와 계산 방식 미확인 표시.

| 검증 | 결과 |
| --- | --- |
| stub이 raw 전환을 흉내 내게 한 뒤 수정 전 / 후 | 20건 실패(실행 중 Ctrl-C 무반응 포함) / `demo-test.sh` 32/32, `prepare-demo-test.sh` 113/113 |
| 실제 `orbctl` + pty, 앱 자리에 `sleep`, 기존 기록 재생(메뉴 1~3, Ctrl-C 1회) | LF만 있는 줄 0, 실행 중 터미널 설정 변화 0, Ctrl-C 뒤 0.4초에 정리, 종료 후 터미널 정상 |
| 수정 후 제공 앱 실시간 재검증 | **미확인** — Owner 승인 필요 |

같은 날 20:31~20:40의 `demo-*` 기록 7개는 이 작업에서 실행한 것이 아니며 증적으로 쓰지 않았다.

검토에서 찾은 차단 3건: 입력 대기 중 신호 무반응(bash 3.2), 시험이 일반 macOS에서 종료 대기에 멈춤, Wrapper 거부 이유 미표시.

**미확인:** (1) 제공 앱 실행 중 Ctrl-C 중단과 정리 — 7번째 실행에서 확인하려 했으나 검증 스크립트가 신호를 보내기 전에 앱이 스스로 끝났다. 합성 Agent와 stub으로만 확인. 추가 1회는 Owner 승인 필요 (2) Windows Git Bash의 기록 학습 (3) GitHub 화면의 구조도.

**다음:** Owner 승인 → 수정된 화면과 실행 중 Ctrl-C를 제공 앱으로 확인 → Owner 검수 → `main` 병합(먼저 `feature/b42-demo-preparation`, 또는 이 브랜치로 함께).

---

# 이전 기록 — B4-2 / 동료평가 시연 안내서 이해도 개선 (2026-12-28)

> **2026-12-28 · GPT 검수와 Owner 승인 대기.** 작업 지시 "B4-2 동료평가 시연 안내서 개선"에 따라 같은 브랜치 `feature/b42-demo-preparation`(당시 `main` 미병합, 시작 `75b9c34`)에서 문서만 고쳤다. **제공 앱 실행 · 새 실험 · 증적 · 리포트 · 스크립트 · 요구사항 판정 변경 없음**(6/9 PASS, 1 PARTIAL, 2 작성·검토 대기. AI 사전평가 #5·#15 미통과 유지).

- **Codex GPT-6.2 Sol Medium**(초안 구현) · **Claude Code**(지시서 · 독립 검토 · 검토 뒤 수정 · 커밋). Codex가 네 문서를 고친 뒤 사용 한도로 멈춰 완료 보고를 받지 못했다. 검토에서 나온 수정은 Claude가 직접 했으므로 **그 수정분은 다른 에이전트의 검토를 받지 않았다.**

| 파일 | 변경 |
| --- | --- |
| `docs/peer-review.md` | 맨 앞에 미션 목적 · Mermaid 구조도 · 세 기록 비교. 실시간은 경로 A 메모리(추천, STEP 3) / B CPU(STEP 4) / C 교착상태(STEP 5) 중 하나만 선택하고 STEP 0만 마치면 독립 진행. 세 경로 모두 목적→조건→명령→관찰→결과→해석→비교 7단계. 정상 실행은 STEP 1·2의 선택 실습으로 이동. 질의응답 추가, 마지막 정리는 실행 횟수 기준 |
| `docs/peer-review-checklist.md` | 참고 질문 21개 ↔ AI 20개 대응과 핵심 답변. #11을 무응답 프로세스 진단 순서로 정정, #17을 치명도 판단과 근본 예방으로 구분, #5·#15 추론 과정 추가 |
| `docs/peer-review-command-guide.md`, `README.md` | 선택형 구성에 맞춰 연결. 무응답 진단 순서 표 추가 |

**설계 판단:** 경로 A의 실시간 조건을 `MEMORY_LIMIT` 128에서 **256**으로 바꿨다. 첫 실행 안에서 Mac 포트 확인까지 마쳐야 하는데 128은 17.5초, 256은 32.7초 만에 끝난다(둘 다 기존 실측). 앵커 18개와 스토리 링크 15개는 모두 유지했다.

| 검증 | 결과 |
| --- | --- |
| 링크·앵커 527개, bash 블록 99개 문법 | 오류 0 |
| 시작 커밋 대비 앵커 · 스토리 링크 · 시간 제한 · 증적 경로 · 판정 · 공통 셸 함수 | 누락 0. 실행 값은 위의 128→256만 바뀜 |
| 시연 안내서 기록 명령 15줄 실제 실행 | 모두 출력 있음 |
| 경로 A·B·C 필수 흐름의 정상 실행(`R`)·임시 디렉터리(`W`) 의존 | 없음 |
| 구조도 | Mermaid 11로 로컬 렌더링 확인. GitHub 화면은 push 뒤 확인 필요 |
| 경로 C 관찰 블록(②~⑥) | 게스트에서 합성 대기 프로세스로 실행, 6초, 락 대기 스레드 구별됨. 제공 앱 아님. 임시 파일 정리 |

**미확인:** (1) 경로 A·B·C의 제공 앱 실시간 시연과 소요 시간, 실행 중 Mac 포트 상태 (2) 참고 자료 "미션 오디세이 B4-2 평가 해설"의 질문 원문. 저장소 · Notion · 웹 검색에서 찾지 못해 질문 문구는 옮기지 않았고, 구분 안의 1:1 대응은 작업 지시의 범위 표를 순서대로 이은 것이다 (3) 실제 교육생이 읽었을 때의 이해도.

작업 커밋 `c1afaf8`(이 기록은 바로 뒤 커밋). 작업 브랜치에 push했고 병합하지 않았다.

**다음:** GPT 검수 → Owner 승인 → `main` 병합 → 교육장 Mac에서 경로 A부터 시연 연습.

---

# 이전 기록 — 동료평가 시연 환경·안내서 개선 (2026-12-28)

> **2026-12-28 · GPT 검수와 Owner 승인 대기.** 작업 지시 "B4-2 동료평가 시연 환경 및 안내서 개선"에 따라 최신 `main`(`cc4637f`, PR #7 병합)에서 `feature/b42-demo-preparation`을 만들었다. 준비 명령을 `prepare-demo.sh --bootstrap` 하나로 모으고 시연 안내서를 실행 순서대로 다시 정리했다. **제공 앱 실행 · 새 장애 실험 · 증적 · 리포트 · 요구사항 판정 변경 없음**(6/9 PASS, 1 PARTIAL, 2 작성·검토 대기). 아래 R2 기록의 "병합 대기"는 당시 상태이며 PR #7은 병합됐다.

- **LEAD·REVIEW_AGENT Claude Code**(설계 · 독립 검토 · 실제 Mac 확인 · 커밋) · **Codex GPT-6.2 Sol Medium**(구현) · WORK_LEVEL L2 · 교육장 Mac, macOS 15.7.9, OrbStack 2.2.5

| 파일 | 변경 |
| --- | --- |
| `scripts/prepare-demo.sh` | `--bootstrap` 추가(11단계). 무옵션 점검과 `--setup`은 유지. 구성은 계속 `setup-lab.sh`에 위임 |
| `tests/prepare-demo-test.sh` | 44개 → 113개. 시나리오마다 독립 디렉터리, 6개 묶음 병렬(약 17~20초) |
| `docs/peer-review.md` | STEP마다 요구사항 · 목적 · 명령 · 결과 · 의미 · 스토리 6단 구성. 실행 위치(Mac / 터미널 A / 터미널 B / 기록) 표시, 역할표, 공통 셸 함수 포함 |
| `README.md`, `hands-on-guide.md`, `lab-guide.md`, `peer-review-command-guide.md`, `START.md` | `--bootstrap`을 우선 경로로 연결. 수동 절차는 대안으로 유지. 키 오류 등 문제 해결 추가 |

**안전 설계:** 사용자 승인은 LAN 설정 변경, OrbStack 재시작, 가짜 리스너 세 가지이며 기본값은 No다. 터미널 입력이 아니면 거부로 처리하고, 승인을 건너뛰는 옵션은 없다. 다른 Machine·컨테이너·Kubernetes가 실행 중이거나 조회에 실패하면 재시작하지 않는다. 키 값은 출력·인자·저장소에 남지 않으며 기존 키 파일은 덮어쓰지 않는다. `[DONE]`은 제공 앱 실행 승인이 아니다.

| 검증 | 결과 |
| --- | --- |
| `/bin/bash tests/prepare-demo-test.sh` (Bash 3.2, stub·PTY) | 113/113 |
| 실제 Mac, 기존 `b4-2-lab`에서 `--bootstrap` 1~9단계 | 통과, PASS 26, `changed=0` |
| 실제 Mac 10~11단계 (별도 터미널에서 승인 입력 뒤 실행) | 통과. Mac 전달 5회 모두 루프백, 종료 뒤 게스트·Mac 포트 비어 있음(스크립트와 별도로 `ss`·`lsof`·`pgrep` 재확인), PASS 27 / FAIL 0, `[DONE]` |
| 승인할 수 없는 입력(비터미널) | 10단계에서 리스너를 띄우지 않고 STOP, 종료 코드 1 |
| 문서 링크·앵커·bash 문법, `main` 대비 앵커·스토리 링크·실행 값·수치·판정 보존 | 오류 0, 누락 0 |
| Claude 검토 | 스크립트 차단 3 · 권고 3, 문서 차단 3 · 권고 2 → 모두 반영 확인 |

**실제 확인 전:** (1) 새 Mac에서의 Machine 생성과 키 입력 (2) LAN 설정 변경 · OrbStack 재시작 (3) 제공 앱 실행 중의 Mac 포트 상태, 실시간 시연 전체와 소요 시간. (1)·(2)는 stub 시험, (3)은 문서 검토까지만 했다.

**Notion 갱신 필요:** 미션 카드가 PR #7 미병합, main `87242d8`로 남아 있다. 이 작업은 Notion을 수정하지 않았다.

작업 커밋 `8e0f2da`(10~11단계 실측 기록은 바로 뒤 커밋). 작업 브랜치에 push했고 병합하지 않았다.

**다음:** GPT 검수 → Owner 승인 → `main` 병합 → 교육장 Mac에서 `--bootstrap`부터 시연 연습.

---

# 이전 기록 — AI 사전평가 1차 결과 보완 (2026-12-20)

> **2026-12-24 · 동료평가 재구성 R2 (Owner가 개선 방향 승인 · Owner 병합 대기).** 브랜치 `docs/b42-peer-review-r2`(base `87242d8`). Owner가 R1 재구성안을 승인해 [peer-review.md](../peer-review.md)에 적용했다(641 → 347줄, STEP 0~7). 공통 셸 함수와 상세 명령은 [명령어 학습 안내서](../peer-review-command-guide.md#공통-셸-함수)로 옮겼고 초안 파일은 지웠다. [체크리스트](../peer-review-checklist.md)와 README의 링크를 새 스토리 화면 번호로 바꾸고 [AI 사전평가 2차 18/20](ai-assessment-r2.md)을 기록했다. 옛 STEP 제목 앵커는 그대로 열린다. 제공 앱 실행 · 새 실험 · 증적 · 리포트 변경 없음, 요구사항 판정 변화 없음(6/9 PASS, 1 PARTIAL).
>
> - **병합 순서:** 용어사전 저장소의 스토리를 먼저 배포하고 새 화면 번호(`1`~`12`) 링크를 확인한 뒤 이 브랜치를 병합한다. 먼저 병합하면 `1`~`12` 링크가 해당 화면이 아니라 스토리 첫 화면으로 열린다.
> - **AI 2차 평가(2026-12-20 22:52:17):** #5·#15는 스택 추적 미확보로 순환 대기의 실행 경로 확인이 불충분해 미통과. 남은 기회 1회.
> - **학습과 시연 계획:** Windows에서는 기존 기록을 활용해 학습하고, 교육장에서 실제 Linux 환경의 시연을 검증할 예정이다.
> - **미완료:** 실시간 시연 검증(실시간 명령, 시연 시간 15분). **미확보:** 공식 동료평가 문항.
> - **다음:** Owner가 [STEP 0](../peer-review.md#step-0)부터 따라가며 질문하고, 거기서 드러난 문제만 고친다. 스토리와 검증 기록은 용어사전 저장소 `content/b42-linux-learning-r2`의 `reports/b42-learning-r2/RESUME.md`에 있다.

> **2026-12-20.** 작업 지시 "B4-2 AI 사전평가 결과 기반 증빙 및 학습 자료 개선"에 따라 최신 `main`(`55f1a5f`, PR #5 병합)에서 `feature/b42-ai-assessment-r1`을 만들었다. 기존 증적을 통합 보고서로 모으고 설명을 보강했다. **제공 앱 실행·새 실험·Mission Core 판정 변경은 없다.** `main` 병합은 GPT 검수와 Owner 승인 뒤에 한다.

- [Notion 미션 카드](https://app.notion.com/p/3d462d4e038081e4afddc74379e1602b) · 운영 표준 v1.4 · **LEAD_AGENT Claude Code**(작성) · **REVIEW_AGENT Codex**(읽기 전용 증적 대조) · 작업 PC는 Windows(OrbStack 없음)
- Mission Core **6/9 PASS**, 1 PARTIAL(4), 2 작성·검토 대기(8·9) — 변화 없음
- AI 사전평가 1차 **3/20 PASS**(#9·#10·#11), 당시 재평가 기회 2회 — [결과 기록](ai-assessment-r1.md). 2차는 위 R2 기록 참고

## START_GATE 정합화

저장소의 PARTIAL·v1.3 표기를 **PASS·v1.4**로 맞췄다. 근거는 Notion 카드의 2026-12-11 Owner 승인, 시작 게이트 §6 예외 조항, 이번 작업 지시 §12다. 2026-12-11에 만들었지만 병합되지 않은 커밋 `be94a60`(`docs/b42-start-gate-source`)을 가져와 반영했고(`dc1c90e`), 그 브랜치는 지우지 않았다. 축자 전문·원본 PDF와 대조하지 않은 한계는 그대로다. START_GATE는 착수 판정이며 Mission Core 완료 판정이 아니다.

## 이번 작업 변경

| 파일 | 변경 |
| --- | --- |
| `MISSION_REPORT.md` | 신규. 세 장애의 조건·PID·로그·측정값·비교표, 관제 정책, 대응 우선순위, 코드 개선 제안, 회고 |
| `docs/mission/ai-assessment-r1.md` | 신규. 전달받은 1차 평가 결과 보존 |
| `docs/peer-review-checklist.md` | AI 평가 20개 항목 표(공식 요구사항 9개와 분리) |
| `docs/peer-review.md` | STEP 3–6에 대표 기록, 예방 제안, 대응 우선순위, 회고 연결 |
| `README.md` | 상단에 통합 보고서 링크와 대표 결과. Quick Start 유지 |
| `START.md`, `AGENTS.md`, `evidence.md` | 위 정합화 |

`docs/evidence/`, `docs/reports/`, `bin/`, `scripts/`, `tests/`, `config/`는 바꾸지 않았다.

## 검증·검토

| 항목 | 결과 |
| --- | --- |
| 통합 보고서의 시각·정수 수치·로그 인용 | 증적과 스크립트로 대조. 첫 실행의 두 값(2,200·299,884 KiB)만 증적 파일에 없음(기록 삭제, 수행 기록의 값) |
| 상대 링크·앵커·증적 줄 범위·스토리 장면 ID | 오류 0 |
| Codex R1 | **REVISE** — 차단 7(서버 메모리·CPU 시간 표현, 래퍼 종료 조건, CPU 계산식, `false` 효과 과장, 복구 설명, 락 해제 의사코드), 권고 8 → 모두 반영. 대표 수치·줄 범위·실행 혼합 문제는 없음 |
| Codex R2 (최종) | **REVISE** — 차단 7/7 해결, 권고 7/8 해결, 새 문제 없음. 남은 1건(CPU 종료 주체를 추론으로 표현)은 이후 세 줄을 고쳐 반영했고, 그 수정에 대한 **Codex 재판정은 받지 않았다** |

## 남은 일

1. AI 평가 20개 문항 원문: 전달받지 못함. 항목별 보완 요구는 Owner의 정정 지시에 적힌 정리본을 따른다.
2. MC4(OS CPU 급상승, `Watchdog` 명칭): 문서로 해결할 수 없음. 새 실측이나 요구사항 해석이 필요하다.
3. Owner 개인의 회고 소감, 교육장 Mac 시연 연습, 최종 `supervise.py`로 제공 앱 실행 확인.

## 커밋·다음 작업

작업 커밋 `22afea3`(이 SHA를 적은 기록 커밋이 바로 뒤에 있다).

**대응표 정정 (2026-12-20):** GPT가 `MISSION_REPORT.md` 검수를 통과시켰다(Owner 전달). Owner의 정정 지시에 따라 체크리스트와 결과 기록의 AI 평가 20개 항목 대응을 바로잡았다. #4는 기존 비교 증거가 있어 추가 검증 대상에서 뺐고, #3·#13(OS CPU 급상승 미관측)과 #15(스택 추적 미확보)의 한계는 유지했다. #11은 [관제 설계 8절](../monitoring.md#8-실행-래퍼-run-agentsh--supervisepy)과 연결했다. 링크 오류 0, Mission Core 판정 변화 없음. Codex 검토 **REVISE**(차단 1: #7 공통 양식 링크 누락, 권고 1: #9 추출 명령 링크 누락) → 두 링크를 추가했고 재판정은 받지 않았다. 정정 커밋 `cd7e4f6`.

Owner 승인 → `main` 병합 → AI 2차 사전평가.

---

# 이전 기록 — 동료평가 시연 체계 구축 (2026-12-20)

> **이후 경과:** PR #5는 `main`에 병합되었고(`55f1a5f`), 아래 "확인 필요"의 START_GATE 불일치는 위 작업에서 정리했다.

> **2026-12-20.** 작업 지시 "B4-2 동료평가 시연 체계 구축 및 학습 자료 정비"에 따라 최신 `main`(`6659f45`, PR #4 병합)에서 `feature/b42-peer-review-demo`를 만들었다. 시연 문서와 준비 스크립트를 정비했다. **제공 앱 실행·새 장애 실험·요구사항 판정 변경은 없다.** `main` 병합은 GPT 검수와 Owner 승인 뒤에 한다.

- [Notion 미션 카드](https://app.notion.com/p/3d462d4e038081e4afddc74379e1602b) · **LEAD_AGENT Claude Code**(분석·설계·문서) · **Codex**(준비 스크립트 구현, 문서 독립 검토) · 작업 PC는 Windows(OrbStack 없음)
- Mission Core **6/9 PASS**, 1 PARTIAL(4), 2 작성·검토 대기(8·9) — 변화 없음

## 확인 필요 (Owner)

Notion 카드는 START_GATE **PASS**(2026-12-11 Owner 승인)와 운영 표준 **v1.4**를 기록하지만, 저장소의 [START.md](START.md#start_gate)는 **PARTIAL**, START.md·AGENTS.md는 v1.3이다. 이번 작업에서는 판정을 바꾸지 않고 START.md에 불일치를 표시했다.

## 이번 작업 변경

| 파일 | 변경 |
| --- | --- |
| `README.md` | `0. Quick Start` 신설, 시연 자료 표, 저장소 트리·스크립트 표, 낡은 문장(스토리 미작성) 정리. 기존 기술 설명·분석은 유지 |
| `scripts/prepare-demo.sh` | 신규. 기본은 읽기 전용 점검, `--setup`일 때만 `setup-lab.sh`에 위임. 앱 실행·OrbStack 설정 변경·키 출력 없음 |
| `tests/prepare-demo-test.sh` | 신규. 가짜 `orbctl` 등으로 점검 분기 44개 시험 |
| `docs/peer-review.md` | STEP 0~7 시연 안내서로 재구성. 실시간 경로와 기록 경로, 스토리 장면·증적 연결 |
| `docs/peer-review-command-guide.md` | 신규. 시연 명령의 목적·옵션·출력·한계 |
| `docs/peer-review-checklist.md` | 신규. 요구사항 9개+보너스 ↔ STEP·증적·리포트·스토리. AI 사전평가·공식 문항 기록란은 비어 있음 |

`bin/`, `config/`, 기존 `scripts/`·`tests/`, `docs/evidence/`, `docs/reports/`는 바꾸지 않았다.

## 검증

| 항목 | 결과 |
| --- | --- |
| `tests/prepare-demo-test.sh` | 44/44 (Windows Git Bash, 가짜 `orbctl`. 실제 OrbStack 아님) |
| 상대 링크·앵커·스토리 장면 ID, 문서 속 bash 블록 문법 | 오류 0 |
| 기록 경로 명령 | 저장소 증적에 실제로 실행해 출력 확인 |
| 게스트 관찰 명령(`ps`·`pstree`·`top`·`ps -L`·`wchan`·`watch`)과 `pick`·`runlog` | WSL Ubuntu 26.04에서 **합성 프로세스·증적 사본**으로 동작 확인(`b4-2-lab` 아님). 준비 스크립트의 권한 판별식은 같은 곳의 임시 디렉터리에서 정상 1·이상 6가지 구별 확인 |
| 관제 도구 자체 시험(145개) | **재실행하지 못함**(`b4-2-lab` root 필요). 대상 파일이 `main`과 같음만 확인 |

## 상호 검토

| 검토 | 판정 | 요지 |
| --- | --- | --- |
| Claude → 준비 스크립트 | 통과 | 계약·읽기 전용·bash 4 이상 문법 없음 확인 |
| Codex → 문서 R1 | STOP | 상태 불일치(위 "확인 필요") 외 차단 6, 권고 10. 이전 실행 기록을 이번 결과로 읽을 위험, OOM의 `monitor.sh` 증거 누락, 정상 실행 주 스레드의 `futex_wait`, 종료 확인, 실행 파일 권한 점검 등 → 모두 반영 |
| Codex → 문서·스크립트 R2 | REVISE | R1의 10건 해결, 7건 부분. 실행 기록 식별(`worker_start_ticks` 대조), 권한 검사 실패 시 `check-env.sh` 실행 차단, 포트 확인 순서, `dmesg` 전후 비교 등 → 반영 |
| Codex → R3 | REVISE | 6건 해결, 차단 2(`pick` 실패 시 후속 명령 실행, 종료 시각 없는 기록의 로그 범위) → 반영 |
| Codex → R4·R5 (STEP 0 함수만) | REVISE | R4: 빈 `worker_start_ticks` 비교 → 반영. R5: `pick`의 `end_ts` 미확인 → 반영. `end_ts`는 있고 `worker_start_ticks`가 없는 기록을 `runlog`가 허용하는 점은 **미수용**(시작·종료 시각이 있으면 로그 구간이 정확히 정해짐). **R5 반영 뒤 Codex 재판정은 받지 않았다** — 합성 기록 7종 시험으로만 확인 |

## 미검증 — 교육장 Mac에서 확인

1. `prepare-demo.sh`의 실제 macOS Bash 3.2·OrbStack 동작(기본 점검, 중지된 Machine의 `--setup`)
2. 실시간 경로 전체와 소요 시간(15분은 설계 목표)
3. 최종 `supervise.py`로 제공 앱 실행, 실행 중 Mac 포트 상태, 앱 실행 중 `monitor.sh health` 판정
4. MC4(OS CPU 급상승): 새 실측 또는 요구사항 해석 판단 필요

## 커밋·다음 작업

작업 커밋 `85eadcf`(이 SHA를 적은 기록 커밋이 바로 뒤에 있다). 작업 지시에 따라 push까지 했고 병합은 하지 않았다.

GPT 검수 → Owner 승인 → `main` 병합 → 교육장 시연 연습(위 미검증 1–3) → AI 사전평가 → 결과를 [체크리스트](../peer-review-checklist.md#ai-사전평가-20개-항목)에 기록하고 보완.

---

# 이전 기록 — README·동료평가 안내서 정비 (2026-12-11)

> **2026-12-11.** 작업 지시 "B4-2 README 개선"에 따라 최신 `main`(`8bd6008`, PR #3 병합)에서 `docs/b42-readme-improvement`를 만들었다. README를 교육생·동료평가자 중심으로 다시 쓰고 동료평가 안내서를 새로 만들었다. 소스 변경·새 앱 실행·새 장애 실험은 없다. `main` 병합은 GPT 독립 최종 검토와 Owner 승인 뒤에 한다.

- [Notion 미션 카드](https://app.notion.com/p/3d462d4e038081e4afddc74379e1602b) · 운영 표준 v1.3 · **LEAD_AGENT Claude Code** · **REVIEW_AGENT Codex**(읽기 전용, Herdr)
- **START_GATE = PARTIAL**(변화 없음) · Mission Core **6/9 PASS**, 1 PARTIAL(4), 2 작성·검토 대기(8·9) — 판정 변화 없음

## 상태 정합성 확인 (2026-12-11)

| 항목 | 확인 결과 | 근거 |
| --- | --- | --- |
| PR #3 병합 | **병합 완료**. 병합 커밋 `8bd6008`, 2026-12-04 13:01:26 KST (`0e1ac27` 포함). 아래 2026-12-04 기록의 "병합 대기"는 당시 상태다 | `git log` (작업 시작 시 `git fetch` 후 `main...origin/main` 일치) |
| 기존 README | "GPT 검수·Owner 승인 대기"로 남아 있었음 → 새 README로 교체 | 이번 커밋 |
| hands-on-guide 기본 브랜치 | `feature/b42-mission-execution` → `main`으로 수정 | §1 |
| OrbStack LAN 노출 | **Owner 확인(이번 작업 지시로 전달, 에이전트 실측 아님):** `machines.expose_ports_to_lan: false`, `machines.forward_ports: true`. 게스트 가짜 Python 리스너 `0.0.0.0:15034`일 때 Mac 리스너 `127.0.0.1:15034` → hands-on-guide §0-1 4단계 기준 통과. **미검증:** 다른 컴퓨터 접근, 리스너 종료 후 정리(5단계), 실제 앱 재실행 상태의 포트 | hands-on-guide §0, START 안전 제약 |
| Notion 카드 | 아직 "병합 대기", "main 3433d60", "재실행 안전 게이트 BLOCKED"로 남아 있음. 이 작업은 Notion을 수정하지 않았다(갱신 필요 항목은 아래) | Notion 조회 2026-12-11 |

## 이번 작업 변경

| 파일 | 변경 |
| --- | --- |
| `README.md` | 전면 재작성: 소개·B4-1 연계·결과·구조도·설계 6개·환경변수·실행·세 장애(같은 8단계 구조)·종합 비교·기술·보너스·검증과 한계·자료. Mermaid 6개(관계도·구조도·부모/worker·RSS 선 그래프·생존 시간 막대·순환 대기 추론도), 그래프 값은 `oom-memoryguard.txt` 실측 표본 |
| `docs/peer-review.md` | 신규: 확인 순서 10절, 요구사항별 증적, 미검증, 안전한 시연 방법. 공식 평가 문항 미확보를 명시 |
| `docs/hands-on-guide.md` | §0 현재 상태(Owner 확인·미검증) 추가, §1 브랜치 `main`, 포트 규칙을 저장소 안전 제약으로 표기, §5·§6의 SIGTERM 시점·`ctxt` 설명 정정 |
| `docs/mission/START.md` | 현재 단계(PR #3 병합), 포트 노트에 Owner 확인 사실 추가, "포트 포워딩 금지"를 LAN·외부 공개 금지(저장소 안전 제약)로 명확화 |
| `docs/mission/evidence.md` | 깨진 앵커 1개(`monitoring.md §8`) 수정. 판정은 바꾸지 않음 |
| `docs/reports/issue-2-cpu-threshold.md` | 사실 정정: SIGTERM 종료는 위반 로그 "약 0.1초 뒤"가 아니라 직후(`end_ts` 차이 2–4 ms, 6회). 0.1초는 마지막 Load 로그→위반 로그 간격. `end_ts` `12:10:52.9xx` → `.879`. 시나리오 조건을 시험한 조합(300·512)으로 한정 |
| `docs/reports/issue-3-deadlock.md` | 사실 정정: `vol_ctxt`는 주 스레드 값이며 정상 실행 `m13-cpu-occ30`에서도 약 4초 뒤부터 35로 고정 → Deadlock 근거에서 제외. 판단 근거는 로그 정지·CPU 0·작업 스레드 `futex_wait` |

검증: 변경 문서의 상대 링크·앵커 전수 검사 0건 오류, Mermaid 6개 `mermaid.parse` 통과(로컬, 외부 전송 없음), 민감정보 검색(이메일·개인 경로·IP) 해당 없음. 증적·관제 설계 문서는 보존했다. 리포트는 아래 표의 사실 정정 2건만 고쳤다.

## 독립 검토 (Codex `b42-readme-review`, Herdr, 읽기 전용)

| 회차 | 판정 | 요지 |
| --- | --- | --- |
| R1 | STOP | RESUME·Notion은 "병합 대기", main은 PR #3 병합(`8bd6008`) → 작업 지시 §8에 따라 RESUME 상단에 정합성 표를 기록하고 재개 |
| R2 | (중단) | Codex 사용량 한도로 중단. 중단 전 15회/14회, 145/145 집계 일치 확인 |
| R3 | **REVISE** (차단 0) | 수정 권고 5: 설치 예시 자리표시자·성공 출력, `check-env.sh`(1)와 `run-agent.sh`(65·64) 종료 코드 구분, 결론을 시험한 조건으로 한정·`ps -L` 0.7%는 1회 2표본, `vol_ctxt` 의미 축소, 포트 규칙 출처(저장소 안전 제약)와 루프백 전달 구분. 모두 반영. `vol_ctxt`는 Claude가 정상 실행 기록을 대조해 리포트·가이드까지 정정. 백로그: README 목차(반영) |

Claude 자체 대조로 찾은 정정: CPU 종료 시점(0.1초 → 2–4 ms), `end_ts` 값, Deadlock `futex_wait` 표본 수(81/83, 51/53).

## 최종 정돈 (2026-12-11, Owner 지시 "README 최종 검수 후 가독성 및 기술적 표현 개선")

- 목차를 8개로 통합(구조·설계 / 환경·실행 합침, 주요 기술 절은 각 장애·설계 절로 흡수). 장애별 설명을 ① 현상과 관측 ② 결과와 원인 ③ 조치·Before/After ④ 결론·자료로 정돈. 저장소 트리 주석 축약.
- 전체 구조도를 실행 주체·관측·기록 중심의 간단한 그림으로 바꾸고, 기존 상세 구조도는 [monitoring.md §1-1](../monitoring.md#1-1-상세-구조도)로 옮김.
- 표현 정정: 소개에 CPU 급상승 미관측 명시, B4-2 전용 Machine 구축과 B4-1 방식·`monitor.sh` 재사용 구분, "worker 최대 RSS" → 1초 표본 최대값으로 표기하고 `run.txt` `ru_maxrss_kib`(171,776 / 223,196 / 299,860 KiB)와 구분, Deadlock 로그 원본 접두어 복원·생략 줄 표시, 1초 표본 한계 명시, 바이너리 내부 동작 단정 완화.
- 실험 수치·증적·요구사항 판정·동료평가 안내서 구조는 바꾸지 않음. 검증: 링크·앵커 오류 0, Mermaid 7개(README 6, monitoring 1) 파싱 통과. 지시에 따라 추가 독립 검토는 하지 않음.

## Notion 갱신 필요 (Owner)

- 단계: "M1.2–M2 수행 기록·리포트 검수 — 병합 대기" → PR #3 병합 완료(`8bd6008`), README 정비 브랜치 검토 대기
- GitHub 행: main `3433d60` → `8bd6008`
- 현재 게이트·다음 액션: "재실행 안전 게이트 BLOCKED (LAN 포트 노출)" → LAN 노출 설정 변경·가짜 리스너 판정 통과(Owner 확인), 정리·타 호스트·실제 앱 상태 미검증
- 마지막 검증: README 정비 결과 추가

## 커밋·다음 작업

- 브랜치 `docs/b42-readme-improvement`, 로컬 커밋까지. push·병합은 Owner.
- 다음: GPT 독립 최종 검토 → Owner 승인·병합 → Notion 갱신 → Owner 재실습(실제 앱 실행 시 hands-on-guide §0-1 5단계와 실행 조건 3번 확인) → 미션 스토리·개념지도.

---

# 이전 기록 — M1.2–M2 실제 장애 실험·증적·리포트·재실습 가이드 (2026-12-04)

> **2026-12-04.** 작업 지시 "B4-2 — 실제 미션 수행 및 증적 확보 통합 작업"에 따라 `main`(`3433d60`)에서 `feature/b42-mission-execution`을 만들었다. 제공 앱을 `b4-2-lab`에서 15회 실행했고 OOM·CPU·Deadlock을 재현·비교했다. 리포트 3건, 보너스, Owner 재실습 가이드를 작성했다. `main` 병합과 GitHub Issue 등록은 GPT 검수와 Owner 승인 뒤에 한다. Owner 학습·제출·동료평가 완료는 선언하지 않는다.

- [Notion 미션 카드](https://app.notion.com/p/3d462d4e038081e4afddc74379e1602b) · 운영 표준 v1.3 · 작업 등급 L2 · **LEAD_AGENT Claude Code** · **REVIEW_AGENT Codex**(읽기 전용) · 대상 Machine `b4-2-lab`
- Base `3433d60` (M1.1 병합, PR #2) · 이전 단계 기록: [M1.1 마감 RESUME](https://github.com/hyun02063185-AX-beginner/Codyssey_B4-2/blob/c4da373abbb8458f0b3aeb3196e693743c96ab15/docs/mission/RESUME.md)
- **START_GATE = PARTIAL**(공식 원문 전문 보관 미해결, 변화 없음) · Mission Core **6/9 PASS**, 1 PARTIAL(4), 2 작성·검토 대기(8·9) — [evidence.md](evidence.md)
- 환경: macOS 15.7.7 x86_64 · OrbStack 2.2.1 · `b4-2-lab` Ubuntu 24.04.5 x86_64(CPU 6, 메모리 15 GiB) · Claude Code 2.1.336

## 시작 확인 (2026-12-04 12:00)

| 항목 | 결과 |
| --- | --- |
| Git | `origin/main` = `3433d60`(PR #2 병합). 여기서 작업 브랜치 생성 |
| `b4-2-lab` | running, hostname 일치, 앱 프로세스 없음, 15034 비어 있음, 실험·로그 디렉터리 비어 있음. 정상이므로 재구성하지 않음 |
| Notion | 카드 "M1.1 병합 완료 — M1.2~M1.4 실제 장애 실험 준비", Mission Core 0/9. 저장소와 충돌 없음 |

## 실험 요약 (모두 `run-agent.sh --approved-app-run`, 기록 1초, 실행 시간 제한 있음)

| 실행 | `MEMORY_LIMIT`/`CPU_MAX_OCCUPY`/`MULTI_THREAD_ENABLE` | 시나리오 | 생존 | 종료 |
| --- | --- | --- | --- | --- |
| `m12-first` (기록 삭제, 아래 결함 1) | 256/80/false | MemoryWorker | 32.8 s | KILL (MemoryGuard) |
| `m12-oom-limit128` | 128/80/false | MemoryWorker | 17.5 s | KILL (MemoryGuard) |
| `m12-oom-limit200` | 200/80/false | MemoryWorker | 23.5 s | KILL (MemoryGuard) |
| `m12-oom-limit256` | 256/80/false | MemoryWorker | 32.7 s | KILL (MemoryGuard) |
| `m12-oom-limit300` | 300/80/false | CpuWorker | 24.1 s | TERM (Threshold Violated) |
| `m12-oom-limit512`, `-r2`–`-r4` | 512/80/false | CpuWorker ×4 | 24.1–36.5 s | TERM (Threshold Violated) |
| `m13-cpu-occ100` | 512/100/false | CpuWorker | 24.0 s | TERM (Threshold Violated) |
| `m13-cpu-occ30`, `m13-cpu-occ10` | 512/30·10/false | Healthy | 150 s 상한 | 래퍼 시간 제한 |
| `m14-deadlock-mt-true`, `-r2` | 512/30/true | Deadlock ×2 | 90·60 s 상한 | 래퍼 시간 제한 |
| `m12-port-check` | 512/30/false | Healthy | 20 s 상한 | 래퍼 시간 제한 (포트 노출 확인용) |

- 기록이 남은 14회: 실행 전후 `/proc/vmstat` `oom_kill` 0 → 0, `dmesg`에 OOM 줄 없음, 끝난 뒤 앱 프로세스 0, 15034 LISTEN 0([wrapper-and-kernel-checks.txt](../evidence/m1.2-m1.4/wrapper-and-kernel-checks.txt)). 첫 실행(기록 삭제)은 끝난 뒤 `ps`·`ss` 확인만 했다(커널 OOM 검사 전).
- 원본 기록은 게스트 `/var/lib/agent-lab/experiments/`(Git 밖, 14개). 저장소에는 검토·정제한 발췌만 있다: [docs/evidence/m1.2-m1.4/](../evidence/m1.2-m1.4/). 발췌는 키 값과 일치하는 바이트가 없음을 확인했고, `invoked_by`(Mac 사용자 이름)를 뺐다.
- 시나리오 선택 규칙(관측): `MEMORY_LIMIT` ≤ 256이면 누수, `CPU_MAX_OCCUPY` ≥ 80이면 CPU 임계, `MULTI_THREAD_ENABLE=true`이면 Deadlock, 모두 권장 범위면 Healthy. 부팅 배너의 `Recommend Over 256MB`·`Recommend Under 50%`와 맞는다. 256–300과 30–80 사이 경계는 시험하지 않았다.

## 예상과 다른 결과 (그대로 기록)

1. **앱이 부모·자식 두 프로세스로 돈다.** 일(LISTEN, 메모리, 스레드)은 자식(worker, nice 10)이 한다. 관제 도구가 부모만 보고 있었다(결함 1).
2. **CPU 시나리오에서 실제 CPU가 오르지 않았다.** 앱 보고 Load는 5→50%였다. 그동안 위반 6회의 worker `proc_cpu_pct`는 최대 4–5, `sys_cpu_pct`는 최대 1.17, `ru_utime`은 0.31–0.47초였다. 실행 중 `ps -L` 표본도 0.7% 이하였다. Mission Core 4번을 PARTIAL로 둔다.
3. **로그에 `Watchdog`이라는 단어가 없다.** 종료 로그는 `[CRITICAL] [CpuWorker] CPU Threshold Violated!`와 직후 SIGTERM이다. 요구사항의 Watchdog 로그로 볼지 Owner 확인이 필요하다.
4. **CPU 위반 기준은 `CPU_MAX_OCCUPY`가 아니라 약 50%였다**(80·100 모두 50–55%에서 위반).
5. **MemoryGuard는 SIGKILL로 끝낸다**(앱 자체 종료, 커널 OOM killer 아님).

## 관제 도구 변경 (실험을 막은 결함만)

1. **worker 미관측(결함):** 첫 실행에서 `watch`가 부모(RSS 2,200 KiB 고정)만 기록했다. `ru_maxrss`는 299,884 KiB였다. `bin/supervise.py`에 최소 변경을 했다:
   - 대상의 첫 자식을 15초 동안 찾아 두 번째 `watch`(`worker/`)를 붙인다.
   - SIGKILL 단계 상승 때 worker도 죽인다.
   - 끝난 뒤 worker가 남았는지 기록한다(`worker_left_running`).

   첫 실행 기록은 worker 기록이 없어 삭제했다. 같은 조건(256/80/false)을 다시 실행해 결과가 같았다(32.7 s vs 32.8 s).
2. 수정 중 `finish_watch`에 `meta`를 넘기지 않은 오류로 자체 시험 17개가 실패했다. 고친 뒤 138/138.
3. Codex M1.2-1 지적을 반영했다.
   - worker 후보는 pidfd를 연 상태에서 살아 있고 부모가 대상일 때만 받는다(PID 재사용 차단).
   - 남은 worker는 SIGKILL 후 종료를 확인해 `yes_killed`·`yes_already_gone`·`yes_kill_unconfirmed`로 기록한다.
   - 래퍼 예외 경로에서도 worker를 정리한다.
   - 합성 시험용으로 `fake-agent.py --child-sec`(자식 하나 생성)를 추가하고 worker 시험 7개를 넣었다.
   - 최종 자체 시험은 **145/145**다([기록](../evidence/m1.2-monitor-selftest.txt)). 빠진 5개는 `/var/log/agent-app`이 비어 있을 때만 도는 앱 로그 사본 시험으로, 설계대로 건너뛰었다.
   - 이 최종 코드로는 제공 앱을 다시 실행하지 않았다. 포트 노출 BLOCKER 때문이다. 앱 실행 14회는 identity 검사 추가 전 코드로 했다.
4. `monitor.sh`, `run-agent.sh`, `check-env.sh`, 설치 스크립트는 바꾸지 않았다.

배포본 SHA-256 앞 12자리(저장소·게스트 일치): `supervise.py 7ae26cafeccb`, `fake-agent.py 655c8e025171`, `monitor-selftest.sh 19261dc4e4bd`. 앱 실행 14회 때의 `supervise.py`는 `b2a7f3ae5857`이었다. 나머지는 M1.1과 같다(`monitor.sh 0954a8d6b36f`, `run-agent.sh bb13e0afae48`, `check-env.sh fba6feafbd5d`).

## 산출물

| 산출물 | 위치 |
| --- | --- |
| 리포트 3건 (Issue 형식) | [OOM](../reports/issue-1-oom-memoryguard.md) · [CPU](../reports/issue-2-cpu-threshold.md) · [Deadlock](../reports/issue-3-deadlock.md) — Issue 미등록 |
| 보너스 | [bonus-scheduling.md](../reports/bonus-scheduling.md) — 앱 Scheduler 로그로 Round-Robin 추론, 커널 스케줄러 판정 아님 |
| Owner 재실습 가이드 | [hands-on-guide.md](../hands-on-guide.md) — 환경 복구, 첫 실행, 관찰 명령 기본기, 장애별 목적·명령·이유·예상·실제 출력·해석·전후 비교, 정리 |
| 증거 발췌 | [docs/evidence/m1.2-m1.4/](../evidence/m1.2-m1.4/) — 장애별 `run.txt`·앱 로그·worker CSV 발췌, `first-run.txt`, `wrapper-and-kernel-checks.txt`(oom_kill·dmesg·잔류 확인), `live-samples.txt`(`top -H`·`ps -L`), `port-exposure.txt` |

## BLOCKER·Owner 결정 필요

1. **포트 15034의 LAN 노출 (안전).** 재실습 가이드 §0-1에 대응 순서를 넣었다: 앱 대신 가짜 리스너로 Mac 쪽 전달을 먼저 확인하고, 통과하지 못하면 앱을 실행하지 않는다(절차 자체는 미실행·미검증). 앱이 `0.0.0.0:15034`로 열린다. OrbStack 기본값 `machines.expose_ports_to_lan: true`가 이를 Mac `*:15034`로 전달했다. 앱 실행 중 Mac에서 자기 LAN 주소로 TCP 접속이 성공했다(12:19, `m12-port-check`, [port-exposure.txt](../evidence/m1.2-m1.4/port-exposure.txt), Claude 실측. 다른 컴퓨터에서의 접속은 시험하지 않음). 직접 확인한 것은 `m12-port-check` 한 번이다. 설정이 바뀌지 않았으므로 다른 14회(래퍼 실행 시간 합계 약 12분)도 같은 상태였을 **가능성이 높다**. 다만 실측은 아니며, 노출이 실제로 이어진 시간도 재지 않았다. 앱이 끝나면 닫혔다(확인). 호스트 전체 설정이라 에이전트가 바꾸지 않았다. 다음 앱 실행 전에 `orbctl config set machines.expose_ports_to_lan false` 여부를 Owner가 정한다(효과 미검증).
2. 공식 원문 전문 영구 보관 미해결(START_GATE PARTIAL 유지).
3. Mission Core 4번: CPU 급상승 미관측과 "Watchdog" 명칭 — 요구사항 해석을 Owner·GPT가 판단.

## 백로그 (비필수)

- 시나리오 경계(`MEMORY_LIMIT` 256–300, `CPU_MAX_OCCUPY` 30–80) 확인 실험
- 다른 하드웨어(Apple Silicon)에서 CPU 시나리오의 실제 CPU 사용 비교
- 앱 로그가 실행마다 이어 붙는 문제: 실습 편의를 위한 실행별 구분 방법
- 자체 시험 보강: worker 후보가 확인 도중 사라지는 경로, 래퍼 예외 시 worker 정리, 부모·worker 동시 SIGKILL 단계 상승 (Codex 백로그)
- 최종 `supervise.py`(`7ae26cafeccb`)로 제공 앱 재실행 확인 — 포트 노출 대응 뒤 Owner 재실습에서 함께 확인

## 검토 기록

| 회차 | 검토자 | 판정 | 요지 |
| --- | --- | --- | --- |
| M1.2-1 | Codex `b42-m11-reviewer2` (읽기 전용, 브리프로 범위 지정) | **REVISE** | 차단 2: 재실습 가이드가 포트 노출 확인 없이 앱 실행으로 이어짐, worker PID 재사용 창. 수정 권고 6: worker 정리 확인·예외 경로, 도구 버전 확보, worker PID 식별, 증거 인용 부족(첫 실행·oom_kill·top), CPU 수치 범위, Deadlock 실행별 수치, 자체 시험 수 표기. 모두 반영 |
| M1.2-2 | 같은 세션 | **REVISE** | 차단 1: 가이드의 노출 확인이 앱 실행 뒤에 있음 → 가짜 리스너로 사전 확인(§0-1). 수정 권고 3: worker 후보의 부모·시작 tick을 한 번의 `/proc` 읽기로 얻고 탈락 fd 즉시 닫기(자체 시험 145/145), 15회 → 확인된 14회로 한정, 0.7%의 출처(`ps -L`)와 시나리오 경계 미검증 표기, §2-2 예시 출력 출처. 모두 반영 |
| M1.2-3 | 같은 세션 | **REVISE** | 차단 2: 가짜 리스너가 Owner 승인 전에 뜰 수 있음·START 규칙과 충돌, 리스너 소유권 미확인. 수정 권고 2: 리스너 종료·포트 비움 확인 없음, 노출 15회 단정. 반영: §0-1을 승인·적용 → 포트 비었는지 → 리스너 `PROBE LISTENING`·`ss -p` 주인 확인 → Mac 판정(비루프백 주소 하나라도 불통과) → 종료·포트 비움 순서로 다시 씀, START에 예외 명시, RESUME 문구를 가능성으로 |
| M1.2-4 | 같은 세션 | **PASS** | 차단·수정 권고 없음. 백로그: 후보 PID 소멸 경로·래퍼 예외 시 worker 정리 전용 시험, 노출 시간 표기(반영). Codex는 게스트·앱을 실행하지 않았고, 포트 확인 절차의 효과는 미검증으로 남김 |

## 커밋·push 및 다음 작업

- 작업 브랜치 `feature/b42-mission-execution`. 커밋 SHA는 push 후 `git ls-remote`로 확인한다. `main` 병합 안 함.
- 다음:
  1. GPT 검수 → Owner 승인(병합, Issue 3건 등록 여부)
  2. 포트 노출 설정 결정
  3. Notion 카드 갱신(이 작업은 Notion을 수정하지 않았다)
  4. Owner 재실습([hands-on-guide.md](../hands-on-guide.md))
