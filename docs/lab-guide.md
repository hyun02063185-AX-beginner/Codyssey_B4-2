# 실습 안내 — 관제 도구 직접 써 보기 (M1.1)

이 안내는 **합성 테스트 프로세스**만 사용한다. 제공 `agent-leak-app`은 실행하지 않는다(실행은 다음 승인 단계). 명령은 Mac 터미널에서 입력한다. 게스트 명령은 모두 `orbctl run -m b4-2-lab`으로 대상 Machine을 명시한다. 게스트 안에서 직접 작업하려면 `orbctl run -m b4-2-lab bash`로 들어가 `orbctl run -m b4-2-lab` 부분을 빼고 입력한다.

설계와 열의 뜻은 [monitoring.md](monitoring.md)에 있다.

## 0. 환경 다시 만들기 (새 Mac 또는 처음 한 번)

```bash
git clone https://github.com/hyun02063185-AX-beginner/Codyssey_B4-2.git
cd Codyssey_B4-2
# 제공 ZIP은 코디세이에서 다시 받는다. 키 파일은 저장소 밖에 한 줄로 만든다(예: ~/b42-private/secret.key, 권한 600).
scripts/setup-lab.sh --zip ~/Downloads/agent-app-leak.zip --key-file ~/b42-private/secret.key
# Machine이 없으면 --create-machine 을 붙인다. 여러 번 실행해도 기존 데이터는 지우지 않는다.
```

마지막에 `[RESULT] OK errors=0`이 나오면 배치와 권한이 맞은 것이다.

## 1. 실행 조건 사전 검증

```bash
orbctl run -m b4-2-lab /opt/agent-app/bin/check-env.sh --paths-only
orbctl run -m b4-2-lab sudo /opt/agent-app/bin/check-env.sh --as agent-runner \
  --set MEMORY_LIMIT=128 --set CPU_MAX_OCCUPY=50 --set MULTI_THREAD_ENABLE=true
orbctl run -m b4-2-lab /opt/agent-app/bin/check-env.sh --set MEMORY_LIMIT=600   # 범위 오류가 어떻게 보이는지
```

볼 것: `[ERROR]` 줄이 있으면 실행하지 않는다. 키 파일은 존재, 크기, 권한만 나오고 내용은 나오지 않는다.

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

## 3. 실행 래퍼로 합성 부하 실험 한 번

```bash
orbctl run -m b4-2-lab sudo /opt/agent-app/bin/run-agent.sh --name practice --interval 0.5 \
  --set MEMORY_LIMIT=128 --set CPU_MAX_OCCUPY=50 --set MULTI_THREAD_ENABLE=true \
  -- /opt/agent-lab/tests/fake-agent.py --cpu-sec 4 --mem-mib 64 --lock-sec 4 --threads 3 --exit-code 3
echo "wrapper exit: $?"        # 3 = 합성 프로세스의 종료 코드
```

기록 디렉터리는 출력의 `records:` 줄에 나온다(`/var/lib/agent-lab/experiments/<시각>-practice/`).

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
| 메모리 구간 | `rss_kib`가 계단식으로 증가 | 앱이 로그에 찍는 메모리 값과 RSS가 같다고 볼 수 있나? |
| 잠금 대기 구간 | `threads` 4, `proc_cpu_pct` 0, `rss_kib`·`vol_ctxt` 변화 없음, 로그 줄 없음. `threads.csv`의 `wchan`은 `futex_wait` | PID는 살아 있는데 진행이 없다는 것을 어떤 열로 증명할 수 있나? |
| 종료 | `run.txt`의 `exit_code=3`, `events.log`의 `TARGET_GONE` | 종료 코드와 소멸 시각은 각각 어디서 오나? |

## 4. 멈추는 방법과 기록

```bash
orbctl run -m b4-2-lab sudo /opt/agent-app/bin/run-agent.sh --name stop-test --max-runtime 3 \
  --set MEMORY_LIMIT=128 --set CPU_MAX_OCCUPY=50 --set MULTI_THREAD_ENABLE=true \
  -- /opt/agent-lab/tests/fake-agent.py --hold-sec 30
echo "wrapper exit: $?"        # 143 = 128 + SIGTERM(15)
```

`run.txt`에서 `stop_reason=max_runtime`, `signal=TERM`을 확인한다. 직접 실행 중에 Ctrl-C를 누르면 `stop_reason=operator_SIGINT`로 남는다.

## 5. 도구 자체 시험 (선택)

```bash
orbctl run -m b4-2-lab sudo bash /opt/agent-lab/tests/monitor-selftest.sh
```

마지막 줄의 `0 failed`를 확인한다. 시험 기록은 실제 실험과 섞이지 않도록 `/var/lib/agent-lab/selftest/`에 따로 남는다.

## 하지 말 것

- `run-agent.sh … -- /opt/agent-app/agent-leak-app`은 `--approved-app-run` 없이는 거부된다. 승인 전에 이 옵션을 쓰지 않는다.
- 키 파일, ZIP, 바이너리, 실험 원본 기록을 저장소에 올리지 않는다(`.gitignore`가 막지만 직접도 확인한다).
- 다른 Machine(`b4-lab` 등)에 이 명령을 쓰지 않는다. 포트를 외부에 공개하거나 포워딩하지 않는다.
