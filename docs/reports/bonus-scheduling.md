# 보너스 (M1.5) — 로그로 본 스케줄링 방식 추론

증거: [scheduler-bonus.txt](../evidence/m1.2-m1.4/scheduler-bonus.txt). 정상 시나리오 3회(`m13-cpu-occ30`, `m13-cpu-occ10`, `m12-port-check`)의 `app.stdout.log`에서 `[Scheduler]`와 `[Thread-A/B/C]` 줄만 뽑았다. 추가 실험은 하지 않았다.

## 관측 (`m13-cpu-occ30`, 시각은 앱 로그)

```
12:11:21,103 [Scheduler] Registered Tasks: ['Thread-A', 'Thread-B', 'Thread-C']
12:11:21,103 [Thread-A] Task Started. Calculating... (20%)
12:11:21,155 [Thread-A] Calculating... (40%)
12:11:21,206 [Thread-A] Preempted. Progress saved at (40%)
12:11:21,257 [Thread-B] Task Started. Calculating... (20%)
12:11:21,309 [Thread-B] Calculating... (40%)
12:11:21,361 [Thread-B] Preempted. Progress saved at (40%)
12:11:21,412 [Thread-C] Task Started ... 12:11:21,516 [Thread-C] Preempted (40%)
12:11:21,567 [Thread-A] Resumed. Calculating... (60%)  ... 12:11:21,669 Preempted (80%)
12:11:21,720 [Thread-B] Resumed ... (60%) ... 12:11:21,823 Preempted (80%)
12:11:21,874 [Thread-C] Resumed ... (60%) ... 12:11:21,976 Preempted (80%)
12:11:22,028 [Thread-A] Resumed. Calculating... (100%)
12:11:22,079 [Thread-B] Resumed. Calculating... (100%)
12:11:22,131 [Thread-C] Resumed. Calculating... (100%)
12:11:22,183 [Scheduler] All tasks completed.
```

| 관측 | 근거 |
| --- | --- |
| 실행 순서가 A→B→C→A→B→C→A→B→C로 고정 순환한다 | 3회 모두 같은 순서 |
| 한 번에 최대 2단계(20%p씩, 약 51 ms 간격)만 실행하고 `Preempted. Progress saved`로 양보한다. 한 번의 몫은 약 100 ms | 시각 차이 |
| 끝나지 않은 작업은 다음 차례에 `Resumed`로 이어서 실행한다. 큐 뒤로 이동하는 것 자체는 로그에 없고 순서로 추론한다 | `Progress saved at (40%)` → `Resumed ... (60%)` |
| 우선순위 표시나 순서 바뀜이 없다 | 세 작업이 같은 몫을 받음 |
| 먼저 온 작업이 끝날 때까지 기다리지 않는다 | A가 40%에서 멈추고 B가 시작됨 |

## 추론

- **Round-Robin**과 가장 잘 맞는다. 고정된 시간 몫(time quantum, 약 100 ms)과 선점, 순환 큐가 보인다.
- **FCFS가 아니다.** FCFS라면 A가 100%까지 끝난 뒤 B가 시작해야 한다.
- **Priority 스케줄링 근거는 없다.** 세 작업의 몫과 순서가 같아 우선순위 차이가 드러나지 않는다. 같은 우선순위끼리 Round-Robin을 하는 Priority+RR 혼합일 가능성은 이 로그만으로 배제할 수 없다.
- 이것은 **앱 안의 작업 스케줄러가 남긴 로그**에 대한 추론이다. Linux 커널 스케줄러(CFS/EEVDF)를 이 로그로 판정하지 않는다. `ps -L` 표본에서 이 작업들이 별도 커널 스레드로 보였는지도 확인하지 않았다(1.1초 만에 끝남).

## 장단점과 적합한 서비스

| 방식 | 장점 | 단점 | 어울리는 서비스 |
| --- | --- | --- | --- |
| Round-Robin | 모든 작업이 짧은 간격으로 차례를 받는다. 응답 시간이 고르고 기아(starvation)가 없다 | 문맥 교환 비용. 몫이 너무 작으면 오버헤드, 너무 크면 FCFS처럼 됨. 긴 작업의 완료가 늦어짐 | 대화형·시분할 시스템, 웹 요청 처리, 여러 사용자가 동시에 쓰는 서비스 |
| FCFS | 구현이 단순하고 문맥 교환이 적다. 처리량 예측이 쉽다 | 긴 작업 하나가 뒤의 짧은 작업을 모두 붙잡는 호위 효과(convoy effect). 응답 시간이 나쁨 | 배치 처리, 인쇄 큐, 순서 보장이 중요한 메시지 처리 |
| Priority | 중요한 작업을 먼저 처리한다 | 낮은 우선순위의 기아. aging 등 보정이 필요. 우선순위 역전 | 실시간·제어 시스템, 장애 알림·결제처럼 지연이 치명적인 작업이 섞인 서비스 |

참고: 이 앱은 시작할 때 `Process priority lowered (nice=10)`를 남긴다. worker 프로세스의 `ps` `NI` 값도 10이었다. 이것은 커널 스케줄러에 대한 우선순위 힌트이고, 위의 앱 내부 작업 스케줄링과는 별개다.
