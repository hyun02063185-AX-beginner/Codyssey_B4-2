# RESUME — B4-2 / M1.2–M2 실제 장애 실험·증적·리포트·재실습 가이드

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
