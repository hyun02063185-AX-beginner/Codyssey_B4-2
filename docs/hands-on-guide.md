# B4-2 재실습 가이드 — 메모리 누수·CPU 임계·Deadlock을 직접 재현하고 읽기

이 가이드는 Owner가 혼자 처음부터 따라 하며 배우기 위한 것이다. 2026-12-04 에이전트 실험(M1.2–M1.4)에서 **실제로 나온 출력**을 각 단계에 함께 적었다. 내 화면과 비교하며 읽는다. 값(PID, 시각, KiB)은 실행마다 조금씩 다르다. 모양과 순서가 같으면 된다.

- 관제 도구 설계와 열 이름: [monitoring.md](monitoring.md)
- 관제 도구만 합성 프로세스로 연습: [lab-guide.md](lab-guide.md)
- 결과 리포트: [OOM](reports/issue-1-oom-memoryguard.md) · [CPU](reports/issue-2-cpu-threshold.md) · [Deadlock](reports/issue-3-deadlock.md) · [보너스](reports/bonus-scheduling.md)
- 에이전트 실험의 원 증거 발췌: [docs/evidence/m1.2-m1.4/](evidence/m1.2-m1.4/)

## 0. 시작 전에 꼭 — 포트 노출 확인

우선 Mac 일반 터미널의 저장소 루트에서 준비 스크립트를 실행한다. 제공 ZIP은 `~/Downloads/`에 두고, 키는 첫 실행 시 화면에서 입력하거나 기존 파일을 사용한다.

```bash
bash scripts/prepare-demo.sh --bootstrap
```

LAN 설정 변경·재시작·가짜 리스너 확인은 필요한 경우 Owner 승인 뒤 수행한다. `[DONE]` 뒤에 §1로 진행한다. PATH export 안내가 나오면 현재 및 새 Mac 터미널마다 먼저 입력한다. 별도 제공 앱 실행 승인을 받고 첫 실행 중 Mac 포트도 다시 확인한다. `[STOP]`이면 해결 안내를 확인한다. 아래 §0-1은 수동 대안이자 판정 원리이다.

**에이전트 실험 중 발견한 문제:** 이 앱은 게스트 안에서 `0.0.0.0:15034`로 열린다. 앱이 도는 동안 Mac에서 다음이 보였다(2026-12-04 실측, [port-exposure.txt](evidence/m1.2-m1.4/port-exposure.txt)).
- OrbStack이 Mac의 **모든 네트워크 인터페이스**(`*:15034`)에서 LISTEN했다. OrbStack 기본 설정은 `machines.expose_ports_to_lan: true`이다.
- Mac에서 자기 LAN 주소로 접속하면 성공했다.

다른 컴퓨터에서 접속되는지는 시험하지 않았다. 그래도 `*:15034`는 보통 LAN 접속을 받는다. 이 저장소의 안전 제약([START.md](mission/START.md#안전-제약), 공식 요구사항이 아님)인 "외부 네트워크·LAN 공개 금지"에 어긋나므로, 실습 전에 Owner가 대응을 결정한다.

```bash
# Mac 터미널. 현재 설정 읽기(바꾸지 않음)
orbctl config show | grep -E 'expose_ports_to_lan|forward_ports'
# Owner 결정 후: LAN 노출 끄기 (OrbStack 전체 설정이다. 다른 Machine에도 적용된다)
orbctl config set machines.expose_ports_to_lan false
```

> **미검증:** 에이전트는 호스트 전체 설정이라 이 명령을 실행하지 않았다. 설정을 바꾼 뒤 OrbStack 재시작이 필요한지, 실제로 `127.0.0.1`에만 남는지는 아래 0-1로 직접 확인해야 한다.

> **현재 상태 (Owner 확인, 2026-12-11 작업 지시로 전달):** Owner가 설정을 바꾸고 아래 0-1의 가짜 리스너로 확인했다. 에이전트가 직접 잰 값이 아니다.
> - `orbctl config show`: `machines.expose_ports_to_lan: false`, `machines.forward_ports: true`
> - 게스트 가짜 리스너(제공 앱 아님, Python): `0.0.0.0:15034`
> - Mac 호스트 리스너: `127.0.0.1:15034` → 0-1의 4단계 기준으로 **통과**
>
> **아직 미검증:** 다른 컴퓨터에서의 접근 시험, 가짜 리스너 종료 후 5단계 정리 확인, 실제 제공 앱을 다시 실행한 상태의 포트 확인. 그래서 다시 실습할 때도 0-1 전체와 아래 실행 조건 3번(첫 실행 중 Mac `lsof` 재확인)을 그대로 지킨다.

### 0-1. 앱을 띄우기 전에 가짜 리스너로 전달 경로 확인 (필수)

bootstrap의 자동 포트 점검을 대신하여 직접 확인할 때는 아래 순서를 지킨다. **1단계가 끝나기 전에는 가짜 리스너도 띄우지 않는다.**

1. **Owner 결정과 적용:** Owner가 LAN 노출 대응(위 `orbctl config set ...` 등)을 승인하고 적용했다. 적용 후 `orbctl config show`에서 `machines.expose_ports_to_lan: false`를 확인한다. 이 승인에는 아래 2–4단계의 가짜 리스너(60초, `0.0.0.0:15034`, 데이터 송신 없음, `b4-2-lab` 안)도 포함된다. 평소 합성 리스너는 127.0.0.1에만 묶는다는 규칙([START.md 안전 제약](mission/START.md#안전-제약))의 예외는 이 확인뿐이다.
2. **포트가 비어 있는지:** 게스트 `orbctl run -m b4-2-lab ss -H -ltn 'sport = :15034'`의 출력이 **비어 있어야** 한다. 무엇이든 있으면 멈추고 원인부터 찾는다.
3. **가짜 리스너 띄우기:** 아무것도 하지 않는 리스너를 같은 주소에 60초 동안 연다. 접속을 받기만 하고 데이터는 보내지 않는다.
   ```bash
   orbctl run -m b4-2-lab timeout 60 python3 -c 'import os,socket,time; s=socket.socket(); s.bind(("0.0.0.0",15034)); s.listen(1); print("PROBE LISTENING", os.getpid(), flush=True); time.sleep(60)' &
   sleep 3
   orbctl run -m b4-2-lab sudo ss -H -ltnp 'sport = :15034'   # 0.0.0.0:15034 한 줄, users:(("python3",...))
   ```
   `PROBE LISTENING`과 PID가 찍히고 `ss`는 정확히 `0.0.0.0:15034` 한 줄이어야 한다. 주인이 `python3`이고 PID도 방금 출력한 값과 같아야 한다. bind 오류가 나거나 주인이 다르면 판정하지 않고 멈춘다.
4. **Mac 쪽 판정** (가짜 리스너가 떠 있는 60초 안에, Mac 터미널):
   ```bash
   for i in 1 2 3 4 5; do
     lsof -nP -iTCP:15034 -sTCP:LISTEN
     echo "lsof 종료 코드=$?"
     [ "$i" = 5 ] || sleep 1
   done
   ```
   - **통과:** 5회 모두 `NAME`이 `127.0.0.1:15034` 또는 `[::1]:15034`뿐이거나, 오류 없이 줄이 없다(종료 코드 1은 전달 없음).
   - **확인 실패:** lsof 오류 또는 출력 해석 실패도 중단하고 직접 확인한다.
   - **불통과:** `*:15034`, 또는 `127.0.0.1`·`[::1]`이 아닌 주소(LAN 주소 등)의 `NAME`이 하나라도 있다. 이 경우 앱을 실행하지 않고 Owner에게 알린다.
5. **정리:** `wait`로 가짜 리스너가 끝나기를 기다린 뒤, 게스트 `ss -H -ltn 'sport = :15034'`와 Mac `lsof -nP -iTCP:15034 -sTCP:LISTEN`가 다시 비었는지 확인한다(`ss` 종료 코드 0, `lsof` 종료 코드 1 및 오류 출력 없음). 남아 있으면 다음 절로 가지 않는다(앱 사전 검증이 "포트 사용 중"으로 실패한다).

**앱 실행(§2 이후)은 다음을 모두 만족할 때만 한다. 하나라도 아니면 앱을 실행하지 않고 멈춘 뒤 Owner에게 알린다.**

1. 위 1단계(Owner 승인·적용)가 끝났다.
2. 4단계가 **통과**였고 5단계에서 포트가 비었다.
3. §2-2 첫 실행 중에도 Mac에서 `lsof -nP -iTCP:15034 -sTCP:LISTEN`을 한 번 더 본다. 4단계와 같은 기준으로 불통과이면 창 A에서 즉시 `Ctrl-C`로 앱을 멈추고 실습을 중단한다.

## 1. 실습 환경 복구와 접속

**목적:** 실습용 Linux(`b4-2-lab`)가 살아 있고 앱 배치가 맞는지 확인한다. §0에서 bootstrap을 완료했다면 다시 실행하지 않고 접속으로 넘어간다. 환경을 다시 준비할 때는 다음 명령을 사용한다.

```bash
# Mac 터미널
orbctl list                                  # b4-2-lab 이 running 인지
cd ~/Codyssey_B4-2 && git fetch origin
git switch main && git pull --ff-only      # 장애 실험·리포트·worker 감시 도구는 PR #3으로 main에 병합됨
bash scripts/prepare-demo.sh --bootstrap
```

- **이유:** `setup-lab.sh`는 ZIP 해시, 바이너리, 키, 실행 계정, 도구를 확인한다. 이미 맞으면 아무것도 바꾸지 않는다(`changed=0`). 저장소의 도구가 더 새로우면 게스트 도구를 백업하고 바꾼다.
- **도구 버전 확인:** 이 가이드는 worker 감시가 있는 `supervise.py`가 필요하다. 아래 두 해시가 같고, 두 번째 명령이 1 이상이어야 한다.
  ```bash
  shasum -a 256 bin/supervise.py | cut -c1-12
  orbctl run -m b4-2-lab sha256sum /opt/agent-app/bin/supervise.py | cut -c1-12
  orbctl run -m b4-2-lab grep -c worker_pid /opt/agent-app/bin/supervise.py
  ```
- **예상 출력:** bootstrap에서 `FAIL 0`, 포트 확인·정리 뒤 `[DONE] 시연 준비 완료`. 수동 구성은 [lab-guide §0](lab-guide.md#0-환경-다시-만들기-새-mac-또는-처음-한-번)의 setup-lab 명령과 §0-1을 사용한다.

이제 **Mac 터미널 창을 두 개** 연다. 둘 다 게스트로 들어간다.

```bash
orbctl run -m b4-2-lab bash      # 창 A: 실험 실행용
orbctl run -m b4-2-lab bash      # 창 B: 관찰용 (ps, top, ss, 로그)
```

아래 명령은 모두 이 게스트 셸 안에서 입력한다. `hostname`이 `b4-2-lab`인지 먼저 본다.

## 2. 첫 실행 — 앱이 요구하는 조건 확인

**목적:** 공식 요구사항 1번을 확인한다. 일반 사용자, 환경변수 8개, 키, 포트 15034, 로그 디렉터리.

### 2-1. 실행 전 사전 검증

```bash
sudo /opt/agent-app/bin/check-env.sh --as agent-runner \
  --set MEMORY_LIMIT=512 --set CPU_MAX_OCCUPY=30 --set MULTI_THREAD_ENABLE=false
```

- **이유:** 앱이 실패하기 전에 우리 쪽 조건(경로, 권한, 키 파일 존재, 포트 비어 있음)을 먼저 확인한다. 키 내용은 출력하지 않는다.
- **실제 출력(발췌):**
  ```
  [OK]    VALUE AGENT_KEY_PATH=/opt/agent-app/api_keys
  [OK]    KEY secret.key present (root:agent-runner 640 regular file, 19 bytes, content not shown)
  [OK]    ACCESS run user agent-runner uid=999 groups=agent-runner
  [OK]    PORT tcp/15034 is free
  [RESULT] OK errors=0 warnings=0
  ```

### 2-2. 실행 (정상 조건, 40초 뒤 자동 종료)

창 A:

```bash
sudo /opt/agent-app/bin/run-agent.sh --approved-app-run --name first --interval 1 --max-runtime 40 \
  --set MEMORY_LIMIT=512 --set CPU_MAX_OCCUPY=30 --set MULTI_THREAD_ENABLE=false \
  -- /opt/agent-app/agent-leak-app
```

- **이유:** `run-agent.sh`가 다음을 대신해 준다.
  - 앱을 `agent-runner`로 실행하고 8개 변수를 준다(5개 경로는 `/etc/default/agent-app`, 3개는 `--set`).
  - 1초마다 `monitor.sh watch`로 기록한다.
  - `--max-runtime` 초가 지나면 SIGTERM으로 멈추고, 어떻게 끝났는지 `run.txt`에 남긴다.
- **실제 출력** (에이전트의 같은 조건 실행 `m12-port-check`, 512/30/false, 20초 상한):
  ```
  [run-agent] 2026-12-04T12:19:36.112+0900 started pid=50063 as agent-runner -> /var/lib/agent-lab/experiments/20261204T121936-m12-port-check
  [run-agent] 2026-12-04T12:19:57.132+0900 ended pid=50063 signal=TERM status=143 stop=max_runtime duration_ms=20024 observation=complete worker=50076 worker_observation=complete
  ```
  그 사이에 `worker child pid=… found; watching it too -> worker/` 줄도 나온다.

창 B에서 바로(40초 안에) 확인한다.

```bash
ps -eo pid,ppid,user,ni,nlwp,rss,stat,args | grep '[a]gent-leak-app'
```

- **이유:** 누가(user), 몇 개의 프로세스로(pid/ppid), 어떤 우선순위로(ni) 도는지 본다.
- **실제 관측:** 프로세스가 **두 개**다. 부모(ni 0, RSS 약 2 MB)가 자식을 하나 만들고, 실제 일은 자식(`ni 10`, RSS 약 18 MB 이상)이 한다. 둘 다 user가 `agent-r+`(agent-runner)이다. 아래는 에이전트의 **첫 실행(256/80/false, 누수 조건)** 6초 시점 출력이다. 그래서 자식 RSS가 이미 69 MB다. 정상 조건에서도 부모·자식 구조는 같았다(기록이 남은 14회 모두 `worker_pid` 기록).
  ```
  35936  35850 agent-r+   0 1   2200 S    /opt/agent-app/agent-leak-app
  35949  35936 agent-r+  10 1  69604 SN   /opt/agent-app/agent-leak-app
  ```
- **해석:** 관찰 대상은 **자식(worker)** 이다. 부모만 보면 메모리가 2 MB로 그대로라 아무 일도 없어 보인다. 에이전트도 첫 실행에서 이것 때문에 도구를 고쳤다(`worker/` 기록 추가). 자식 PID는 그 실행의 `run.txt`에 `worker_pid=`로 기록된다(시작 0.2초 안). 앞으로 §3의 `wpid` 함수로 잡는다.

```bash
sudo ss -ltnp 'sport = :15034'
tail -n 20 /var/log/agent-app/agent_app.log
```

- **실제 관측:** `LISTEN 0 1 0.0.0.0:15034 ... users:(("agent-leak-app",pid=<자식>,fd=4))`. 열린 주소가 `127.0.0.1`이 아니라 `0.0.0.0`이다(§0 참고). 로그 파일 `agent_app.log`가 `agent-runner` 소유로 생긴다.

40초 뒤 창 A에 `ended ... signal=TERM status=143 stop=max_runtime`이 나온다. 우리가 정한 시간 제한으로 멈춘 것이다.

### 2-3. 앱의 부팅 점검 출력 읽기

```bash
D=$(ls -1d /var/lib/agent-lab/experiments/*-first | tail -1)
sudo head -30 $D/app.stdout.log
```

- **실제 출력:**
  ```
  [1/6] Checking User Account               [OK]   ... Running as service user 'agent-runner' (uid=999)
  [2/6] Verifying Environment Variables     [OK]   ... All required Envs correct
  [3/6] Checking Required Files             [OK]   ... Verified 'secret.key' with correct key string.
  [4/6] Checking Port Availability          [OK]   ... Port 15034 is available.
  [5/6] Verifying Log Permission            [OK]   ... Log directory is writable: /var/log/agent-app
  [6/6] Verifying Mission Environment       [OK]
  All Boot Checks Passed!
   [ MEMORY ] Limit: 512MB   [ OK ]
   [ CPU    ] Limit: 30%     [ OK ]
   [ THREAD ] Concurrency: False   [ OK ]
  ```
- **해석:** 앱 스스로 6가지를 점검한다. 배너의 `WARNING`이 어떤 장애가 날지 미리 알려 준다. 실험에서 본 규칙은 다음과 같다.
  - `MEMORY ... Recommend Over 256MB`: 128·200·256에서 누수 시나리오, 300·512에서는 아님(256–300 사이 경계는 미검증).
  - `CPU ... Recommend Under 50%`: 80·100에서 CPU 시나리오, 10·30에서는 아님(30–80 사이 경계는 미검증).
  - `THREAD Concurrency: True`: Deadlock 시나리오.

## 3. 관찰 도구 기본기 (모든 실험에 공통)

| 보고 싶은 것 | 명령 (창 B) | 무엇을 보나 |
| --- | --- | --- |
| 프로세스 살아 있나, 메모리 | `ps -o pid,stat,ni,pcpu,rss,etimes -p $P` | `rss`(KiB)가 늘어나는지, `etimes`(초) |
| CPU 실시간 | `top -p $P` (스레드: `top -H -p $P`) | `%CPU`, `RES`, `S` 열 |
| 스레드별 상태 | `ps -L -o pid,tid,stat,pcpu,wchan:20 -p $P` | `wchan`: 그 스레드가 커널 어디서 기다리는지 |
| 포트 | `sudo ss -ltnp 'sport = :15034'` | LISTEN 여부와 주인 PID |
| 앱 로그 | `tail -f /var/log/agent-app/agent_app.log` | 앱이 스스로 말하는 상태 |
| 문맥 교환 횟수 | `grep ctxt /proc/$P/status` | 주 스레드의 값만 보인다. 정상 실행에서도 이 카운터는 고정될 수 있다(§6 참고) |
| 커널 OOM killer | `grep oom_kill /proc/vmstat`, `sudo dmesg \| tail` | 숫자가 늘었는지, `Killed process` 줄 |

관찰 대상 PID는 추측하지 말고 그 실행의 기록에서 읽는다. 창 B에서 먼저 한 번 정의해 둔다:

```bash
wpid() { sed -n 's/^worker_pid=//p' "$(ls -1d /var/lib/agent-lab/experiments/*-"$1" | tail -1)/run.txt"; }
P=$(wpid first); echo $P      # 예: §2-2 실행의 worker PID
```

`run-agent.sh`가 같은 값을 1초마다 `$D/worker/proc.csv`, `$D/worker/threads.csv`에 남긴다. 실습 중에는 눈으로 보고, 끝난 뒤 CSV로 시간축을 확인한다.

## 4. OOM (Memory Leak) — MemoryGuard

**목적:** 공식 요구사항 2·3번. 메모리가 오르는 것을 관제 도구로 보고, MemoryGuard 종료 로그를 찾고, `MEMORY_LIMIT` 전후의 생존 시간을 비교한다.

### 4-1. Before: `MEMORY_LIMIT=128`

창 B를 먼저 준비한다(커널 OOM 카운터와 로그):

```bash
grep oom_kill /proc/vmstat            # 실행 전 값 기억 (에이전트 실험: 0)
tail -f /var/log/agent-app/agent_app.log
```

창 A:

```bash
sudo /opt/agent-app/bin/run-agent.sh --approved-app-run --name oom-128 --interval 1 --max-runtime 150 \
  --set MEMORY_LIMIT=128 --set CPU_MAX_OCCUPY=80 --set MULTI_THREAD_ENABLE=false \
  -- /opt/agent-app/agent-leak-app
echo "exit: $?"
```

- **이유:** 한도를 낮게 주면 누수 시나리오가 시작되고 빨리 한도에 닿는다. `CPU_MAX_OCCUPY`와 `MULTI_THREAD_ENABLE`은 뒤의 `256` 실험과 같게 둔다(바꾸는 것은 하나만).
- **예상:** 약 3초마다 Heap 25 MB씩 증가한다. 한도를 넘으면 앱이 스스로 종료한다.
- **실제 관측(창 B 로그):**
  ```
  12:09:11,840 [INFO] [MemoryWorker] Current Heap: 25MB
  12:09:14,896 [INFO] [MemoryWorker] Current Heap: 50MB
  ...
  12:09:27,116 [INFO] [MemoryWorker] Current Heap: 150MB
  12:09:27,117 [CRITICAL] [MemoryGuard] Memory limit exceeded (150MB >= 128MB) / (Recommend Over 256MB)
  12:09:27,117 [CRITICAL] [MemoryGuard] Self-terminating process 44521 to prevent system instability.
  ```
  창 A: `ended ... signal=KILL status=137 stop=none duration_ms=17467`, `exit: 137`.

실행 도중 창 B에서 `ps`를 몇 번 쳐 보면 RSS가 계단처럼 오르는 것이 직접 보인다.

```bash
P=$(wpid oom-128); while ps -o etimes=,rss= -p $P; do sleep 2; done
```

### 4-2. After: `MEMORY_LIMIT=256` (나머지 동일)

`--name oom-256`, `--set MEMORY_LIMIT=256`으로 바꿔 같은 명령을 실행한다.

- **실제 관측:** Heap이 275 MB에서 `Memory limit exceeded (275MB >= 256MB)`, `duration_ms=32709`, `signal=KILL`.

### 4-3. 결과 읽기

```bash
for n in oom-128 oom-256; do D=$(ls -1d /var/lib/agent-lab/experiments/*-$n | tail -1)
  grep -E '^(env_MEMORY_LIMIT|duration_ms|exit_kind|signal|wrapper_sent|worker_pid)=' $D/run.txt
  awk -F, 'NR>1 && $10>m {m=$10} END {print "worker max rss_kib", m}' $D/worker/proc.csv; done
grep oom_kill /proc/vmstat            # 실행 전과 같은가
```

| | `MEMORY_LIMIT=128` | `200` (참고) | `256` |
| --- | --- | --- | --- |
| 생존 시간 (에이전트 실측) | 17.5 s | 23.5 s | 32.7 s |
| worker 최대 RSS | 146,368 KiB | 197,684 KiB | 274,464 KiB |
| 종료 | `signal=KILL`, `wrapper_sent=none` | 같음 | 같음 |
| `oom_kill` 카운터 | 0 → 0 | 0 → 0 | 0 → 0 |

**해석하기:**
- 메모리가 일정한 속도(약 8 MB/s)로 줄지 않고 늘었다. 이것이 메모리 누수다.
- 한도가 클수록 오래 살았다(한도 ÷ 증가 속도).
- 누가 죽였나?
  - 래퍼는 아무것도 보내지 않았다(`wrapper_sent=none`).
  - 커널 OOM killer라면 `oom_kill`이 늘고 `dmesg`에 `Killed process`가 남는다. 둘 다 없었다.
  - 앱 로그에는 `Self-terminating process <worker PID>`가 있다.

  → **앱의 MemoryGuard가 스스로 SIGKILL**. 같은 137(=128+9)이라도 원인이 다를 수 있으니 반드시 셋을 함께 본다.
- **스스로 질문해 보기:** Heap 로그(MB)와 RSS(KiB)는 같은 값인가? 15 GiB 머신에서 300 MB가 정말 "시스템 위험"일까? MemoryGuard 같은 자체 감시가 없으면 어떻게 됐을까?

### 4-4. 임시 조치 확인 (선택)

`MEMORY_LIMIT=512`, `CPU_MAX_OCCUPY=30`으로 `--max-runtime 90` 이상 실행하면 누수 시나리오가 나오지 않는다. §2-2의 40초 실행은 정리 시점 전에 끝나므로 짧다. 정상 시나리오에서는 Heap이 500 MB대까지 오른다. 에이전트 실험에서는 시작 약 64초 뒤였다. 그다음 `Memory Usage Reached Limit (525MB). Starting cleanup...`과 `Memory Cache Flushed. Process Stabilized.`로 돌아온다. RSS도 505,252 → 18,776 KiB로 내려갔다. 다만 `MEMORY_LIMIT` 300 이상에 `CPU_MAX_OCCUPY` 80을 주면 **CPU 시나리오**가 시작된다(다음 절).

## 5. CPU Spike — Threshold Violated

**목적:** 공식 요구사항 4·5번. 특정 프로세스의 CPU를 관제 도구로 보고, 종료 로그를 찾고, `CPU_MAX_OCCUPY` 전후를 비교한다.

### 5-1. Before: `CPU_MAX_OCCUPY=80`

창 B: `tail -f /var/log/agent-app/agent_app.log`

창 A:

```bash
sudo /opt/agent-app/bin/run-agent.sh --approved-app-run --name cpu-80 --interval 1 --max-runtime 150 \
  --set MEMORY_LIMIT=512 --set CPU_MAX_OCCUPY=80 --set MULTI_THREAD_ENABLE=false \
  -- /opt/agent-app/agent-leak-app
```

실행 중 창 C(Mac에서 `orbctl run -m b4-2-lab bash`를 하나 더) 또는 창 B에서:

```bash
P=$(wpid cpu-80); top -H -p $P     # q로 나간다
```

- **예상:** 앱 로그의 `Current Load`가 오르면서 `top`의 `%CPU`도 오를 것이다.
- **실제 관측(앱 로그):**
  ```
  12:06:29,308 [INFO] [CpuWorker] Started. Maximum CPU Limit: 80%
  12:06:29,308 [INFO] [CpuWorker] Current Load: 5.00%
  12:06:51,130 [INFO] [CpuWorker] Current Load: 30.47%
  12:07:03,602 [INFO] [CpuWorker] Current Load: 50.62%
  12:07:03,703 [CRITICAL] [CpuWorker] CPU Threshold Violated! (50.620000000000005%).
  ```
  창 A: `ended ... signal=TERM status=143 stop=none duration_ms=36514`.
- **실제 관측(`ps -L`, `top -H`, [live-samples.txt](evidence/m1.2-m1.4/live-samples.txt)):** `ps -L`에서 worker 스레드 `%CPU` 0.7 이하, 상태 `S`(`m13-cpu-occ100` 실행 중 표본). `top -b -H`의 상위 행은 모두 0.0%였고, 앱 스레드는 상위 행에 나오지도 않았다. 관제 기록 `proc_cpu_pct`는 최대 4–5, 머신 전체 `sys_cpu_pct`는 최대 1.17(위반 6회 전체). `run.txt`의 `ru_utime_s`는 0.31–0.47(24–36초 중 CPU 0.5초 미만). 실행 중 표본은 [live-samples.txt](evidence/m1.2-m1.4/live-samples.txt).

### 5-2. After: `CPU_MAX_OCCUPY=30` (나머지 동일)

`--name cpu-30`, `--set CPU_MAX_OCCUPY=30`.

- **실제 관측:**
  ```
  >>> Scenario Selected: [Healthy System Monitoring]
  [CpuWorker] Peak reached (30.00%). Starting cooldown...
  [CpuWorker] Cooldown complete (5.00%). Resuming load increase...
  ```
  150초 상한까지 위반 없이 반복했다. 창 A: `stop=max_runtime`(우리가 멈춤).

### 5-3. 결과 읽기

| | `CPU_MAX_OCCUPY=80` | `100` | `30` | `10` |
| --- | --- | --- | --- | --- |
| 시나리오 | CpuWorker (배너 `WARNING: Recommend Under 50%`) | 같음 | Healthy | Healthy |
| 앱 Load | 5% → 50–55%에서 `Threshold Violated` | 50.61%에서 위반 | 30%에서 cooldown 반복 | 10%에서 cooldown 반복 |
| 생존 | 24–36.5 s (5회) | 24.0 s | 150 s 상한까지 | 150 s 상한까지 |
| 종료 | `signal=TERM`, `wrapper_sent=none` | 같음 | 래퍼 시간 제한 | 래퍼 시간 제한 |
| 관제 도구 worker 최대 CPU | 4–5% | 4% | 10% | 6% |

**해석하기:**
- 종료 로그는 `[CRITICAL] [CpuWorker] CPU Threshold Violated!`이다. 그 직후(`run.txt` `end_ts`와 2–4 ms 차이) 프로세스가 SIGTERM으로 끝났고 래퍼는 보내지 않았다. 앱의 감시 로직(Watchdog 역할)이 스스로 끝낸 것으로 본다. 로그에 `Watchdog`이라는 단어 자체는 없다.
- 80과 100 모두 약 50%에서 위반했다. 위반 기준은 `CPU_MAX_OCCUPY`가 아니라 배너의 "50%"로 보인다. `CPU_MAX_OCCUPY`가 낮으면 그 값이 상한이 되어 50%에 닿지 않는다. **미검증:** 40·50·60처럼 50% 근처의 설정값은 시험하지 않았으므로 정확한 경계는 모른다.
- **예상과 다른 점:** 앱이 말하는 부하(50%)와 커널이 잰 CPU(1% 안팎)가 다르다. 이 환경에서는 "CPU 급상승"을 `top`이나 `monitor.sh`로 볼 수 없었다.
- **스스로 질문해 보기:** `proc_cpu_pct`(1코어=100)와 `sys_cpu_pct`(머신 전체=100)는 왜 다른가? 앱 로그만 믿었다면 어떤 잘못된 결론을 냈을까? 실제 CPU 급상승을 보고 싶다면 무엇으로 연습할 수 있을까? 합성 도구 `fake-agent.py --cpu-sec`는 [lab-guide.md §3](lab-guide.md#3-실행-래퍼로-합성-부하-실험-한-번)에 있다.

## 6. Deadlock — 스레드 락 대기

**목적:** 공식 요구사항 6·7번. PID 존재, CPU·MEM 정체, 로그 멈춤을 증명하고, 스레드·락 대기를 추론한다. `MULTI_THREAD_ENABLE` 전후를 비교한다.

### 6-1. Before: `MULTI_THREAD_ENABLE=true`

창 B: `tail -f /var/log/agent-app/agent_app.log`

창 A:

```bash
sudo /opt/agent-app/bin/run-agent.sh --approved-app-run --name deadlock --interval 1 --max-runtime 90 \
  --set MEMORY_LIMIT=512 --set CPU_MAX_OCCUPY=30 --set MULTI_THREAD_ENABLE=true \
  -- /opt/agent-app/agent-leak-app
```

- **실제 관측(앱 로그, 부팅 9초 뒤 멈춤):**
  ```
  [WARNING] [System] CAUTION: Strict resource locking is enabled.
  [Worker-Thread-1] LOCK ACQUIRED: [Shared_Memory_A]. (Holding...)
  [Worker-Thread-2] LOCK ACQUIRED: [Socket_Pool_B]. (Holding...)
  [Worker-Thread-1] WAITING for [Socket_Pool_B]... (Status: BLOCKED)
  [Worker-Thread-2] WAITING for [Shared_Memory_A]... (Status: BLOCKED)
  ```
  이후 `tail -f`에 새 줄이 나오지 않는다.

20초쯤 뒤 창 B(`Ctrl-C`로 tail을 멈추고)에서:

```bash
P=$(wpid deadlock)
ps -o pid,stat,pcpu,rss,etimes -p $P          # 살아 있나, CPU·RSS
ps -L -o pid,tid,stat,pcpu,wchan:20 -p $P     # 스레드별
top -b -H -n 1 -p $P | tail -n +7             # 스레드별 CPU
grep ctxt /proc/$P/status; sleep 10; grep ctxt /proc/$P/status   # 10초 동안 변화가 있나
```

- **이유:**
  - `ps`로 "죽은 게 아니다"를 확인한다.
  - `ps -L`/`top -H`로 스레드가 몇 개이고 무엇을 기다리는지 본다.
  - `ctxt`는 주 스레드의 값이다. 정상 실행(`m13-cpu-occ30`)에서도 시작 약 4초 뒤부터 35로 멈춰 있었으므로, 이 값만으로 "아무 일도 안 한다"를 증명할 수는 없다(2026-12-11 정정).
- **실제 관측:**
  ```
  PID     TID  NI %CPU STAT WCHAN
  48536   48536  10  0.1 SNl  -
  48536   48601  10  0.0 SNl  -
  48536   48602  10  0.0 SNl  -
  ```
  (`ps`의 `wchan`이 `-`로 보이면 `sudo cat /proc/$P/task/*/wchan; echo`로 본다. 관제 기록 `threads.csv`에는 세 스레드 모두 `futex_wait`로 남았다.) `top -H`: 세 TID 모두 `S` 0.0%. 관제 기록에서 스레드가 생긴 뒤 끝까지 `proc_cpu_pct` 0.00이었다. 첫 실행(90초)은 RSS 18,560 → 18,528 KiB, `vol_ctxt` 14 고정이었다. 반복 실행(60초)은 RSS 18,476 KiB, `vol_ctxt` 16 고정이었다.

90초 뒤 창 A: `ended ... signal=TERM status=143 stop=max_runtime`. 앱은 스스로 끝나지 않았다.

### 6-2. After: `MULTI_THREAD_ENABLE=false` (나머지 동일)

`--name no-deadlock`, `--set MULTI_THREAD_ENABLE=false`.

- **실제 관측:** `Scenario Selected: [Healthy System Monitoring]`. Scheduler 작업이 `All tasks completed.`로 끝난다. Memory·CPU Worker 로그가 계속 늘어난다. 작업 스레드의 `wchan`은 `do_select`(정해진 시간만큼 잠깐 쉬는 대기)였다.

### 6-3. 결과 읽기

| | `true` (2회) | `false` |
| --- | --- | --- |
| 로그 | BLOCKED 2줄 뒤 정지 | 계속 진행 |
| PID | 60·90초 상한까지 유지 | 유지 |
| CPU / RSS | 0 / 고정 | 오르내림 |
| 작업 스레드 `wchan` | `futex_wait` | `do_select` |
| 끝 | 래퍼 시간 제한 | 래퍼 시간 제한 |

**해석하기:**
- 관측 사실과 추론을 나눠 쓴다.
  - **관측:** 로그에 A를 쥔 Thread-1이 B를 기다리고, B를 쥔 Thread-2가 A를 기다린다. 두 스레드 모두 커널에서 `futex_wait`(사용자 공간 락 대기)이고, CPU가 0이다.
  - **추론:** 락을 서로 반대 순서로 잡아 **순환 대기**가 생겼다. 네 조건(상호 배제·점유 대기·비선점·순환 대기)이 모두 성립하는 deadlock이다. 내부 코드는 보지 않았으므로 "어떤 락 함수인지"는 추론으로 남긴다.
- CPU 0이므로 바쁘게 도는(spin) 대기가 아니라 잠드는 대기다. 이런 장애는 CPU·메모리 경보에 걸리지 않는다. 로그가 멈췄는지, 스레드가 어디서 기다리는지(`wchan`)를 봐야 잡힌다.
- **스스로 질문해 보기:** "멈춤"과 "느림"은 어떤 숫자로 구별하나? 이 상황에서 `kill -TERM`이 통한 이유는? 근본 수정 방법 세 가지(락 순서 통일, 한 번에 획득, 타임아웃)를 각각 설명할 수 있나?

## 7. 보너스 — 실행 순서로 스케줄링 추론

정상 시나리오(§2-2, §6-2)의 표준 출력에서:

```bash
D=$(ls -1d /var/lib/agent-lab/experiments/*-first | tail -1)
sudo grep -E 'Scheduler|Thread-[ABC]\]' $D/app.stdout.log
```

A→B→C가 각자 두 단계(약 100 ms)만 하고 `Preempted. Progress saved`로 양보한 뒤, 다음 차례에 `Resumed`로 이어서 실행한다. 정리는 [bonus-scheduling.md](reports/bonus-scheduling.md)에 있다(Round-Robin 추론, FCFS·Priority 비교). 이것은 앱 안의 작업 순서이며 Linux 커널 스케줄러가 아니다.

## 8. 실험 끝난 뒤 정리

매 실험 뒤:

```bash
pgrep -af '^/opt/agent-app/agent-leak-app' || echo "앱 프로세스 없음"
ss -H -ltn 'sport = :15034' | wc -l          # 0 이어야 한다
grep oom_kill /proc/vmstat
```

- 기록이 남은 에이전트 실험 14회는 모두 끝난 뒤 남은 앱 프로세스 0, LISTEN 0이었다([wrapper-and-kernel-checks.txt](evidence/m1.2-m1.4/wrapper-and-kernel-checks.txt), `run.txt`의 `worker_left_running=no`). 도구 수정 전 첫 실행(기록 삭제)은 끝난 뒤 `ps`·`ss`로 앱 프로세스와 LISTEN이 없음만 확인했다.
- 실습 기록은 `/var/lib/agent-lab/experiments/<시각>-<이름>/`에 남는다. 에이전트 실험 기록도 여기 있으니, 지울 때는 **내 실습 이름만** 지운다:
  ```bash
  sudo bash -c 'rm -r /var/lib/agent-lab/experiments/*-first /var/lib/agent-lab/experiments/*-oom-128'   # 예시
  ```
- 앱 로그 `/var/log/agent-app/agent_app.log`는 실행마다 이어 붙는다. 비교할 때는 시각으로 구간을 나누거나 `$D/app-logs/` 사본을 본다.
- 실험 기록 원본(`proc.csv`, `run.txt`, 앱 로그)은 저장소에 올리지 않는다(`.gitignore`). 리포트에는 검토한 발췌만 옮긴다.
