# 실습 안내 — 관제 도구 직접 써 보기 (M1.1)

> 제공 앱으로 장애를 재현하는 재실습은 [hands-on-guide.md](hands-on-guide.md)를 본다. 이 문서는 합성 프로세스로 도구 사용법만 익힌다.

이 안내는 **합성 테스트 프로세스**만 사용한다. 제공 `agent-leak-app`은 실행하지 않는다(실행은 다음 승인 단계). 명령은 Mac 터미널에서 입력한다. 게스트 명령은 모두 `orbctl run -m b4-2-lab`으로 대상 Machine을 명시한다. 게스트 안에서 직접 작업하려면 `orbctl run -m b4-2-lab bash`로 들어가 `orbctl run -m b4-2-lab` 부분을 빼고 입력한다.

설계와 열의 뜻은 [monitoring.md](monitoring.md)에 있다.

## 0. 환경 다시 만들기 (새 Mac 또는 처음 한 번)

Mac 일반 터미널에서 저장소를 복제하고 코디세이에서 받은 ZIP을 `~/Downloads/`에 둔다.

```bash
git clone https://github.com/hyun02063185-AX-beginner/Codyssey_B4-2.git
cd Codyssey_B4-2
bash scripts/prepare-demo.sh --bootstrap
```

키 파일이 없으면 공식 원문의 지정 값을 화면에 입력한다. 값과 파일은 저장소에 적지 않는다. 필요한 LAN 설정·재시작과 포트 확인을 승인한 뒤 `[DONE]`이면 다음 단계로 간다. `[STOP]`이면 해결 안내를 확인한다.

수동 구성 대안은 다음과 같다. 키 파일은 저장소 밖에 미리 준비하고, Machine이 없다면 `--create-machine`을 붙인다.

```bash
scripts/setup-lab.sh --zip ~/Downloads/agent-app-leak.zip --key-file ~/b42-private/secret.key
```

마지막에 `[RESULT] OK errors=0`이 나오면 배치와 권한이 맞은 것이다. 미리 검사하는 충돌이 있으면 아무것도 바꾸지 않고 `ERROR …; nothing changed`로 멈춘다. 다른 내용의 키, 심볼릭 링크, 다른 바이너리, 조건에 맞지 않는 `agent-runner` 계정이 그런 충돌이다. 그때는 원인을 확인한 뒤 다시 실행한다. 기존 `/etc/default/agent-app`이 저장소 버전과 다르면 그대로 두고 경고하며 새 버전을 `.b42-new`로 옆에 쓴다. 키가 없거나 남겨 둔 env 파일이 검증을 통과하지 못하면, 도구는 설치된 뒤 마지막 사전 검증에서 오류로 보고된다(지워지는 것은 없다). 제공 앱을 실행할 때는 별도 승인과 [재실습 가이드 §0-1](hands-on-guide.md#0-1-앱을-띄우기-전에-가짜-리스너로-전달-경로-확인-필수)의 안전 조건을 지킨다.

## 1. 실행 조건 사전 검증

```bash
orbctl run -m b4-2-lab /opt/agent-app/bin/check-env.sh --paths-only
orbctl run -m b4-2-lab sudo /opt/agent-app/bin/check-env.sh --as agent-runner \
  --set MEMORY_LIMIT=128 --set CPU_MAX_OCCUPY=50 --set MULTI_THREAD_ENABLE=true
orbctl run -m b4-2-lab /opt/agent-app/bin/check-env.sh --set MEMORY_LIMIT=600   # 범위 오류가 어떻게 보이는지
```

볼 것:
- `[ERROR]` 줄이 있으면 실행하지 않는다.
- 첫 명령은 일반 사용자라 키 디렉터리에 들어갈 수 없다. 그래서 `[WARN] … cannot inspect secret.key`가 나온다. 의도한 권한이다. `sudo`로 실행하면 확인한다.
- 키 파일은 존재, 크기, 소유자, 권한(`root:agent-runner 640`)만 나오고 내용은 나오지 않는다.

## 2. 프로세스 하나를 직접 관측하기

```bash
orbctl run -m b4-2-lab bash -c 'sleep 20 & echo "PID=$!"; \
  /opt/agent-app/bin/monitor.sh watch --pid $! --interval 1 --out ~/watch-sleep; \
  head -3 ~/watch-sleep/proc.csv; cat ~/watch-sleep/events.log'
```

볼 것:
- `state`가 `S`(대기)이고 `proc_cpu_pct`가 0 근처다.
- 프로세스가 끝나면 `TARGET_GONE`에 `last_seen`과 `first_missing`이 찍힌다. 실제 종료는 그 사이다.
- 같은 `--out` 디렉터리로 다시 실행하면 덮어쓰지 않고 거부한다.

다 본 뒤에는 `orbctl run -m b4-2-lab bash -c 'rm -r ~/watch-sleep'`으로 지운다. `~`는 게스트 안에서 풀려야 하므로 `bash -c '…'`로 감싼다.

## 3. 실행 래퍼로 합성 부하 실험 한 번

```bash
orbctl run -m b4-2-lab sudo /opt/agent-app/bin/run-agent.sh --name practice --interval 0.5 \
  --set MEMORY_LIMIT=128 --set CPU_MAX_OCCUPY=50 --set MULTI_THREAD_ENABLE=true \
  -- /opt/agent-lab/tests/fake-agent.py --cpu-sec 4 --mem-mib 64 --lock-sec 4 --threads 3 --exit-code 3
echo "wrapper exit: $?"        # 3 = 합성 프로세스의 종료 코드
```

마지막 줄 근처에 `ended pid=… exit_code=3 status=3 stop=none … observation=complete`가 나온다. 기록 디렉터리는 `records:` 줄에 나온다(`/var/lib/agent-lab/experiments/<시각>-practice/`).

```bash
D=$(orbctl run -m b4-2-lab bash -c 'ls -1d /var/lib/agent-lab/experiments/*-practice | tail -1')
orbctl run -m b4-2-lab cat "$D/run.txt"
orbctl run -m b4-2-lab bash -c "cut -d, -f3,6,7,8,10,12,13 '$D/proc.csv'"
orbctl run -m b4-2-lab bash -c "awk -F, 'NR==1 || \$8 != \"\"' '$D/threads.csv' | tail -8"
```

시간축을 따라 읽는다:

| 구간 | `proc.csv`에서 보이는 것 | 생각할 질문 |
| --- | --- | --- |
| CPU 구간 (약 4초) | `proc_cpu_pct` 약 100, `sys_cpu_pct`는 CPU 수에 따라 훨씬 작음 | 왜 두 값이 다른가? `CPU_MAX_OCCUPY`는 어느 기준일까? (아직 미확인) |
| 메모리 구간 | `rss_kib`가 계단식으로 증가. `run.txt`의 `ru_maxrss_kib`는 종료 때 커널이 알려 준 최대 RSS로, 표본 값과는 따로 잰 값이다 | 앱이 로그에 찍는 메모리 값과 RSS가 같다고 볼 수 있나? |
| 잠금 대기 구간 | `threads` 4, `proc_cpu_pct` 0, `rss_kib`·`vol_ctxt` 변화 없음, 로그 줄 없음. `threads.csv`의 `wchan`은 `futex_wait` | PID는 살아 있는데 진행이 없다는 것을 어떤 열로 증명할 수 있나? |
| 종료 | `run.txt`의 `exit_kind=exit`, `exit_code=3`, `observation=complete`. `events.log`의 `TARGET_GONE` | 종료 코드와 소멸 시각은 각각 어디서 오나? |

## 4. 멈추는 방법과 종료 기록 읽기

```bash
orbctl run -m b4-2-lab sudo /opt/agent-app/bin/run-agent.sh --name stop-test --max-runtime 3 \
  --set MEMORY_LIMIT=128 --set CPU_MAX_OCCUPY=50 --set MULTI_THREAD_ENABLE=true \
  -- /opt/agent-lab/tests/fake-agent.py --hold-sec 30
echo "wrapper exit: $?"        # 143 = 128 + SIGTERM(15)
```

`run.txt`에서 `stop_reason=max_runtime`, `wrapper_sent=TERM`, `exit_kind=signal`, `signal=TERM`을 확인한다. 직접 실행 중에 Ctrl-C를 누르면 `stop_reason=operator_INT`로 남는다.

같은 143이라도 뜻이 다를 수 있다. 아래처럼 스스로 143으로 끝나는 경우와 비교한다.

```bash
orbctl run -m b4-2-lab sudo /opt/agent-app/bin/run-agent.sh --name exit143 \
  --set MEMORY_LIMIT=128 --set CPU_MAX_OCCUPY=50 --set MULTI_THREAD_ENABLE=true \
  -- /opt/agent-lab/tests/fake-agent.py --exit-code 143
echo "wrapper exit: $?"        # 역시 143
D=$(orbctl run -m b4-2-lab bash -c 'ls -1d /var/lib/agent-lab/experiments/*-exit143 | tail -1')
orbctl run -m b4-2-lab grep -E '^(exit_kind|exit_code|signal|wrapper_sent)=' "$D/run.txt"   # exit_kind=exit exit_code=143
```

| `run.txt` | 뜻 | 장애 분석에서 |
| --- | --- | --- |
| `exit_kind=exit`, `exit_code=N` | 프로세스가 스스로 `exit(N)` | 앱 내부 판단(예: MemoryGuard·Watchdog의 자체 종료)일 수 있다. 앱 로그와 맞춰 본다 |
| `exit_kind=signal`, `signal=TERM`, `wrapper_sent=TERM` | SIGTERM으로 종료, 래퍼가 SIGTERM을 보낸 기록이 있음 | 시간 초과·운영자 중지일 가능성이 크다. `wrapper_sent`는 래퍼가 보낸 신호의 기록일 뿐 누가 죽였는지의 증명은 아니다 |
| `exit_kind=signal`, `signal=KILL`, `wrapper_sent=none` | SIGKILL로 종료, 래퍼는 아무 신호도 보내지 않음 | 커널 OOM killer일 수 있다. 커널 로그로 확인하기 전에는 단정하지 않는다 |
| `exit_kind=not_started`, `exec_error=…` | 실행 자체가 실패. 아무것도 돌지 않았다 | 실험 결과가 아니다. 경로·권한을 고친다 |
| `observation=incomplete` | `watch` 기록이 불완전 | 앱 종료 상태는 그대로 믿을 수 있다. 다만 CSV 구간에 빈 곳이 있다 |

## 5. 도구 자체 시험 (선택)

```bash
orbctl run -m b4-2-lab sudo bash /opt/agent-lab/tests/monitor-selftest.sh
```

약 1분 30초 걸린다. 마지막 줄의 `0 failed`를 확인한다. 시험 기록은 실제 실험과 섞이지 않도록 `/var/lib/agent-lab/selftest/`에 따로 남는다.

## 6. 실습 기록 정리

위 3–4절의 기록은 실습용이다. 실제 실험 기록과 섞이지 않게 확인한 뒤 지운다.

```bash
orbctl run -m b4-2-lab sudo bash -c 'rm -r /var/lib/agent-lab/experiments/*-practice /var/lib/agent-lab/experiments/*-stop-test /var/lib/agent-lab/experiments/*-exit143'
```

## 하지 말 것

- `run-agent.sh`는 승인 없이 합성 도구(`/opt/agent-lab/tests/fake-agent.py`, `exec-fail-fixture`) 말고는 실행하지 않는다. `--approved-app-run`은 제공 앱 실행 승인이 난 뒤에만 쓴다.
- Health Check(`monitor.sh` 기본 모드)를 일반 사용자로 실행하면 `/var/log/agent-app/monitor.log`에 쓸 수 없어서 `ERROR LOG`가 나온다. `sudo`로 실행하거나 `MONITOR_LOG_FILE=<쓸 수 있는 파일>`을 준다.
- 키 파일, ZIP, 바이너리, 실험 원본 기록(`proc.csv`·`threads.csv`·`events.log`·`run.txt`·앱 로그)을 저장소에 올리지 않는다. `.gitignore`가 이 이름들을 막는다. 그래도 커밋 전에 `git status`로 직접 확인한다. 보고서에는 검토한 발췌만 옮긴다.
- 다른 Machine(`b4-lab` 등)에 이 명령을 쓰지 않는다. 포트를 외부에 공개하거나 포워딩하지 않는다.
