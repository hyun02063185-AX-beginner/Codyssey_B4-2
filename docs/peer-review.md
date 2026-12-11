# B4-2 동료평가 안내서

[README](../README.md)가 미션 전체를 설명합니다. 이 문서는 평가할 때 **어떤 순서로 무엇을 확인하면 되는지**와 그 근거 파일을 모아 둔 것입니다.

- 공식 동료평가 문항은 아직 확보하지 못했습니다. 아래 순서는 Notion 미션 카드에 옮겨 둔 **공식 미션 요구사항**(Mission Core 9항목, 보너스 1항목)을 기준으로 정리한 것입니다. 공식 평가 문항이나 합격 판정이 아닙니다.
- 실시간 장애 시연 없이도 모든 항목을 저장소의 기록으로 설명할 수 있게 구성했습니다. 시연이 필요하면 [§10](#10-안전한-시연-방법)을 따릅니다.
- 수치는 모두 2026-12-04 `b4-2-lab`에서 제공 앱을 실행한 실측입니다(15회 실행, 14회 기록 보존).

## 1. 미션 목적과 전체 구조

| 확인할 것 | 설명할 내용 | 근거 |
| --- | --- | --- |
| 무엇을 하는 미션인가 | 제공 앱의 세 장애를 재현하고, 로그와 관제 데이터로 원인을 추론해 Issue 형식 리포트로 남긴다 | [README 프로젝트 소개](../README.md#프로젝트-소개) |
| B4-1과의 관계 | B4-1의 `monitor.sh`(한 시점 판정)를 가져와 연속 관측(`watch`)을 더했다 | [README B4-1과의 연계](../README.md#b4-1과의-연계), [monitoring.md §1](monitoring.md#1-구성과-역할) |
| 제공 프로그램과 직접 만든 도구의 구분 | 앱은 제공 바이너리(저장소에 없음), 관제·실행 도구는 직접 작성 | [README 무엇이 제공되고 무엇을 만들었나](../README.md#무엇이-제공되고-무엇을-만들었나) |
| 관측 구조 | 래퍼가 앱을 일반 계정으로 실행하고, 부모와 worker를 각각 `watch`로 기록한다 | [README 전체 구조](../README.md#전체-구조) |

## 2. 실행 환경과 실행 조건 (요구사항 1)

- **볼 것:** 앱이 스스로 출력한 부팅 점검 `[1/6]`–`[6/6]`이 모두 `[OK]`인지, 실행 계정이 `agent-runner`(uid 999)인지, worker가 `0.0.0.0:15034`를 LISTEN했는지.
- **근거:** [first-run.txt](evidence/m1.2-m1.4/first-run.txt)(사전 검증 `errors=0`, 부팅 점검), [port-exposure.txt](evidence/m1.2-m1.4/port-exposure.txt)(LISTEN), [README 환경변수 8개](../README.md#환경변수-8개).
- **질문해 볼 것:** 래퍼의 검증 규칙과 앱 자체의 허용 조건은 어떻게 다른가? (범위 밖 값에 대한 앱의 반응은 시험하지 않았습니다.)

## 3. Memory Leak / OOM (요구사항 2·3)

| 볼 것 | 기록된 값 | 근거 |
| --- | --- | --- |
| `monitor.sh`로 본 메모리 상승 | worker RSS 18,424 → 274,464 KiB (`MEMORY_LIMIT=256`) | [oom-memoryguard.txt](evidence/m1.2-m1.4/oom-memoryguard.txt)의 `worker proc.csv` |
| MemoryGuard 종료 로그 | `[CRITICAL] [MemoryGuard] Self-terminating process <worker PID>` | 같은 파일의 `app log` 절 |
| 생존 시간 비교 | 128 → 17.5 s, 200 → 23.5 s, 256 → 32.7 s | [OOM 리포트](reports/issue-1-oom-memoryguard.md#description) |
| 커널 OOM Killer와 구분 | `oom_kill` 0 → 0, `dmesg` OOM 줄 없음, `wrapper_sent=none` | [wrapper-and-kernel-checks.txt](evidence/m1.2-m1.4/wrapper-and-kernel-checks.txt) |

**설명 포인트:** 종료 코드 137만으로는 누가 죽였는지 알 수 없습니다. 앱 로그, 래퍼 기록, 커널 카운터를 함께 봐야 합니다. `MEMORY_LIMIT`을 올리는 것은 누수를 고친 것이 아닙니다.

## 4. CPU 장애와 관측 한계 (요구사항 4·5)

| 볼 것 | 기록된 값 | 근거 |
| --- | --- | --- |
| 종료 로그 | `[CRITICAL] [CpuWorker] CPU Threshold Violated! (50.61…%)` 직후 SIGTERM, `wrapper_sent=none` (6/6) | [cpu-threshold.txt](evidence/m1.2-m1.4/cpu-threshold.txt) |
| 관제 도구의 CPU | worker `proc_cpu_pct` 최대 4–5, `sys_cpu_pct` 최대 1.17, `ru_utime_s` 0.31–0.47 | 같은 파일, [live-samples.txt](evidence/m1.2-m1.4/live-samples.txt) |
| `CPU_MAX_OCCUPY` 비교 | 80·100 → 24.0–36.5 s 뒤 종료 / 30·10 → cooldown 반복, 150초 시간 제한까지 생존 | [CPU 리포트](reports/issue-2-cpu-threshold.md#description) |

**반드시 함께 말할 한계:**

- 앱 로그의 `Current Load`(앱 내부 값)와 OS가 잰 CPU 사용률은 다른 지표입니다. 이 환경에서 **실제 CPU 급상승은 관측되지 않았습니다.** 그래서 요구사항 4는 PARTIAL입니다.
- 로그에 `Watchdog`이라는 단어는 없습니다. `Threshold Violated`가 Watchdog 역할의 로그라는 것은 판단입니다.
- 150초 실험은 150초 시간 제한까지 살아 있었다는 뜻이며, 그 뒤를 보장하지 않습니다.

## 5. Deadlock (요구사항 6·7)

| 볼 것 | 기록된 값 | 근거 |
| --- | --- | --- |
| PID 존재 | 90·60초 시간 제한까지 유지, 래퍼가 종료 | [deadlock.txt](evidence/m1.2-m1.4/deadlock.txt)의 `run.txt` |
| CPU·메모리 정체 | `proc_cpu_pct` 0, RSS 고정 (`vol_ctxt`는 주 스레드 값이라 정상 실행에서도 멈춰 있었으므로 근거로 쓰지 않음) | 같은 파일의 `worker proc.csv` |
| 로그 멈춤 | 두 스레드의 `WAITING ... (Status: BLOCKED)` 뒤 새 줄 없음 | 같은 파일의 `app log` |
| 스레드 대기 | 작업 스레드 2개 모두 `wchan=futex_wait`, `top -H` 0.0% | `threads.csv` 요약, [live-samples.txt](evidence/m1.2-m1.4/live-samples.txt) |
| 회피 | `MULTI_THREAD_ENABLE=false` → 정상 진행, 작업 스레드 `do_select` | [Deadlock 리포트](reports/issue-3-deadlock.md#workaround--verification) |

**설명 포인트:** 관측(로그·숫자)과 추론(서로 반대 순서로 락을 잡아 생긴 순환 대기)을 나누어 말합니다. 순환 대기 그림은 로그에 근거한 개념도이며 바이너리 내부를 확인한 것이 아닙니다.

## 6. 환경변수 변경 전후 비교

| 변수 | Before | After | 해석 |
| --- | --- | --- | --- |
| `MEMORY_LIMIT` | 128/200/256 → MemoryGuard 종료 | 300/512 → 누수 시나리오 없음 | 임시 조치이며 근본 수정은 누수 코드 수정 |
| `CPU_MAX_OCCUPY` | 80/100 → `Threshold Violated` | 30/10 → cooldown 반복 | OS CPU 변화로는 비교하지 못함 |
| `MULTI_THREAD_ENABLE` | `true` → Deadlock (2/2) | `false` → 정상 진행 | 근본 수정은 락 순서 통일 등 |

요약표: [README 세 장애 종합 비교](../README.md#세-장애-종합-비교).

## 7. 보너스 — 스케줄링 분석

- **볼 것:** 앱 로그의 Thread-A·B·C가 약 100 ms씩 번갈아 실행되고 `Preempted` → `Resumed`로 이어지는 순서.
- **결론과 한계:** Round-Robin과 가장 잘 맞지만, 이것은 앱 내부 작업 스케줄러에 대한 추론이며 Linux 커널 스케줄러 판정이 아닙니다.
- **근거:** [bonus-scheduling.md](reports/bonus-scheduling.md), [scheduler-bonus.txt](evidence/m1.2-m1.4/scheduler-bonus.txt).

## 8. 공식 요구사항별 증적

전체 문장과 상세 근거는 [증빙 색인 evidence.md](mission/evidence.md)에 있습니다.

| # | 요구사항 (요약) | 상태 | 대표 근거 |
| --- | --- | --- | --- |
| 1 | 실행 조건(일반 사용자·환경변수·키·포트·로그) | PASS | [first-run.txt](evidence/m1.2-m1.4/first-run.txt) |
| 2 | OOM 메모리 상승 관찰, MemoryGuard 로그 | PASS | [oom-memoryguard.txt](evidence/m1.2-m1.4/oom-memoryguard.txt) |
| 3 | `MEMORY_LIMIT` 전후 2회 이상 생존 시간 | PASS | [OOM 리포트](reports/issue-1-oom-memoryguard.md) |
| 4 | CPU 급상승 관측, Watchdog 종료 로그 | **PARTIAL** | [cpu-threshold.txt](evidence/m1.2-m1.4/cpu-threshold.txt), [live-samples.txt](evidence/m1.2-m1.4/live-samples.txt) |
| 5 | `CPU_MAX_OCCUPY` 전후 비교 | PASS | [CPU 리포트](reports/issue-2-cpu-threshold.md) |
| 6 | Deadlock PID·CPU/MEM 정체·로그 멈춤, 락 대기 추론 | PASS | [deadlock.txt](evidence/m1.2-m1.4/deadlock.txt) |
| 7 | `MULTI_THREAD_ENABLE` 재현/회피 비교 | PASS | [Deadlock 리포트](reports/issue-3-deadlock.md) |
| 8 | 리포트에 Description, Evidence & Logs, Root Cause Analysis, Workaround & Verification | 작성(검토 대기) | 리포트 3건 |
| 9 | 장애별 필수 증거 첨부 | 작성(검토 대기) | [docs/evidence/m1.2-m1.4/](evidence/m1.2-m1.4/) |

## 9. 미충족·미검증 사항

- 요구사항 4: CPU 급상승을 관제 도구로 확인하지 못했고, `Watchdog` 명칭이 로그에 없습니다.
- 요구사항 8·9: 작성했지만 최종 검토 전입니다. GitHub Issue로 등록하지 않았고 제출하지 않았습니다.
- 관제 도구 자체 시험 145/145는 **합성 프로세스** 시험입니다. 조건부로 건너뛴 5개는 포함하지 않았습니다. 최종 `supervise.py`로 제공 앱을 다시 실행하지는 않았습니다.
- 시나리오 경계 값, 조건 조합, 다른 하드웨어는 시험하지 않았습니다.
- 포트 노출: Owner가 OrbStack LAN 노출을 끄고 가짜 리스너로 Mac 쪽이 `127.0.0.1:15034`뿐임을 확인했습니다. 다른 컴퓨터에서의 접근, 리스너 종료 후 정리, 실제 앱 실행 상태의 포트는 미검증입니다.
- 공식 요구사항 전문의 영구 보관 위치가 미해결입니다(START_GATE PARTIAL).

## 10. 안전한 시연 방법

**권장: 기록으로 설명하기.** 위 §3–§7의 증거 파일과 리포트만으로 모든 항목을 설명할 수 있습니다. 앱을 실행하지 않으므로 포트 노출이나 장애 위험이 없습니다.

**관제 도구만 보여 주기.** 제공 앱 대신 합성 프로세스로 `monitor.sh watch`와 실행 래퍼의 동작을 보여 줄 수 있습니다. `--approved-app-run` 없이 실행하면 래퍼가 제공 앱을 거부합니다. 절차는 [lab-guide.md](lab-guide.md)에 있습니다.

**제공 앱으로 직접 시연할 때**는 다음을 모두 지킵니다.

1. Owner의 실행 승인을 받습니다.
2. [재실습 가이드 §0](hands-on-guide.md#0-시작-전에-꼭--포트-노출-확인)의 포트 노출 확인을 먼저 통과합니다. 통과하지 못하면 실행하지 않습니다.
3. 격리된 `b4-2-lab`에서만, `run-agent.sh --approved-app-run`과 `--max-runtime`으로 실행합니다.
4. 끝난 뒤 [재실습 가이드 §8](hands-on-guide.md#8-실험-끝난-뒤-정리)대로 남은 프로세스와 LISTEN이 없는지 확인합니다.
