# B4-2 실행 시작 정보

- Notion 미션 카드: https://app.notion.com/p/3d462d4e038081e4afddc74379e1602b
- 운영 표준: https://app.notion.com/p/42962d4e03808166a75fd2f5383b0d9e
- 표준 버전: **v1.3 (2026-12-02)**
- Git 실행 계약: [미션 시작 게이트](https://github.com/hyun02063185-AX-beginner/codyssey-mission-tech-glossary/blob/main/docs/mission-guides/mission-start-gate.md) · [저장소 스타터](https://github.com/hyun02063185-AX-beginner/codyssey-mission-tech-glossary/blob/main/docs/mission-guides/mission-repo-starter.md)
- 미션: **B4-2 — 컴퓨터가 갑자기 느려지거나 멈췄을 때 원인 찾아 고치기** (AI/SW 기초 · Linux와 OS)
- 작성: 2026-12-03 (M0)
- 이어서 읽을 문서: [RESUME.md](RESUME.md)

## 공식 원문

| 자료 | 상태 |
| --- | --- |
| 공식 요구사항 전문 | 2026-12-03 Owner가 채팅에 제공. **영구 보관 위치 미확인** — 이 저장소와 Notion 카드 어디에도 전문이 없다 |
| 공식 요구사항 목록 | Notion 미션 카드의 "Mission Core — 공식 요구사항" 9항목, 보너스 1항목, 완료 기준. Owner가 전문에서 옮긴 요약이며 전문과 글자 단위로 대조하지 못했다 |
| 제공 프로그램 | `agent-app-leak.zip` (아래 [제공 자료](#제공-자료)) |

이 저장소는 Notion의 목록을 요구사항 색인으로 쓰고([evidence.md](evidence.md)), 문장을 새로 만들거나 항목을 더하지 않는다. 전문이 보관되면 이 표의 위치를 갱신하고 목록과 대조한다.

## 완료 조건 (Notion 카드 기준)

- **필수:** Mission Core 9항목. 각 항목과 증빙 위치는 [evidence.md](evidence.md).
- **제출물:** OOM Crash, CPU Latency/Spike, Deadlock 각각 GitHub Issue 형식 기술 보고서 총 3건. 보고서마다 현상, 재현 증거, 근본 원인, 조치, Before/After 검증. PDF 또는 GitHub Repository 링크로 제출.
- **보너스(필수와 별개):** 로그 타임스탬프와 실행 순서로 스케줄링 알고리즘(Round-Robin/FCFS/Priority)을 추론하고 장단점과 적합한 서비스 유형 정리.
- 기능 완료, 학습 완료, 제출·동료평가 완료는 따로 판정한다.

## 제공 자료

ZIP과 바이너리는 **저장소에 올리지 않는다**(`.gitignore`로 차단). 새 PC에서는 코디세이에서 다시 받아 해시로 같은 파일인지 확인한다.

| 파일 | 크기(byte) | SHA-256 | 형식 |
| --- | --- | --- | --- |
| `agent-app-leak.zip` | 12,589,269 | `249c9c2841718cb29ef2ed680668f328f5ee253354090225347e130a2e456641` | ZIP: 바이너리 2개 + macOS 메타데이터(`__MACOSX/`) 2개 |
| `agent-leak-app-x86` | 6,502,016 | `7e0a19cfa80ece6b547a5008273661f0d4d71e526e96b51e0d0f341dd1bb3e40` | ELF 64-bit x86-64, Linux, stripped |
| `agent-leak-app-arm64` | 6,261,928 | `2edd8eb1b6ae40ac611afe880b864f0399ff0977bfd72d9d0fd98aa41ca6d1ff` | ELF 64-bit ARM aarch64, Linux, stripped |

확인 방법은 `unzip -l`, `shasum -a 256`, `file`뿐이다. 실행·디컴파일·문자열 추출은 하지 않았다. 두 파일 모두 Linux 실행 파일이라 macOS에서 직접 실행할 수 없고, Linux 환경이 필요하다. 교육장 Mac은 x86_64이므로 `agent-leak-app-x86`이 대상이 될 것으로 보이며, M1에서 실제 Linux 환경의 아키텍처로 확정한다.

## 개발 환경·복구

| 항목 | 2026-12-03 실제 확인 결과 |
| --- | --- |
| 호스트 | 교육장 Mac, macOS 15.7.7 (24G720), Intel Core i5-8600 (x86_64), 메모리 32 GiB |
| 호스트 sudo | 불가 (`sudo -n true` → 비밀번호 필요) |
| Git·GitHub | Git 2.53.0, `gh` HTTPS 로그인 정상, 원격 쓰기 권한 있음 |
| OrbStack | 2.2.1 설치됨. 이 Mac에서는 처음 실행되는 상태였고, VM 시작이 시간 초과로 실패해 **Linux Machine 목록은 미확인** |
| B4-1 환경 | 이 Mac에 B4-1 로컬 clone 없음. B4-1 Machine(`b4-lab`) 존재 여부는 **미확인**(OrbStack VM 미시작; 조사 전 `~/.orbstack` 데이터 폴더가 없어 초기화된 것으로 보이나 확정 아님). 원본은 [Codyssey_B4-1](https://github.com/hyun02063185-AX-beginner/Codyssey_B4-1) `main` `7657111` |
| `monitor.sh` | 원본 [B4-1 `bin/monitor.sh`](https://github.com/hyun02063185-AX-beginner/Codyssey_B4-1/blob/76571114afaa03983cab33016fa9b5d047e1a6e2/bin/monitor.sh). 배포 위치는 B4-1 Machine 안의 `/opt/agent-app/bin/monitor.sh` ([B4-1 인수인계 §5](https://github.com/hyun02063185-AX-beginner/Codyssey_B4-1/blob/76571114afaa03983cab33016fa9b5d047e1a6e2/docs/b4-2-environment-handoff.md)) |

**격리 환경 (M1 전 확인 필요):** B4-1 인수인계 문서는 `b4-lab`을 지우거나 초기화하지 말고, B4-2 장애 실험은 새 Machine이나 복제 환경에서 하라고 정했다. B4-1의 `scripts/bootstrap-orbstack.sh --machine <이름>`으로 같은 구성을 새 Machine에 만들 수 있다고 문서화되어 있지만, 이 Mac에서는 OrbStack VM이 아직 시작되지 않아 **가능 여부는 미확인**이다. B4-1 Agent도 TCP 15034를 쓰므로, 같은 Machine에서 두 미션을 함께 실행하지 않는다.

**새 PC에서 재개:** 이 저장소를 clone하고 RESUME.md의 "Rebuild on a fresh Mac" 순서를 따른다. 제공 ZIP은 다시 받는다.

## 안전 제약

- 제공 바이너리를 디컴파일하거나 리버스 엔지니어링하지 않는다. 동작은 실행·관찰한 범위까지만 쓴다.
- 제공 ZIP·바이너리·`secret.key`·실제 비밀값을 이 **공개** 저장소에 올리지 않는다.
- B4-1 저장소와 B4-1 Machine(`b4-lab`, `b4-recovery-test`)을 변경하지 않는다. B4-1 스크립트는 읽거나 새 B4-2 Machine에 적용할 때만 쓴다.
- 장애 재현은 격리된 B4-2 전용 Linux 환경에서만 한다. 호스트 macOS에서 실행하지 않는다.
- M0에서는 애플리케이션을 실행하거나 장애를 일으키지 않는다.
- 공식 원문에 없는 내용을 공식 요구사항으로 쓰지 않는다. Notion의 "실습 계획(초안)"과 "주의" 문장은 계획이며 요구사항이 아니다.
- 실제로 확인하지 않은 결과를 PASS로 쓰지 않는다.

## 현재 단계·Owner 결정

- 단계: **M0 시작·사전 확인**. M1 실습은 GPT 검토와 Owner 단계 전환 승인 뒤 진행한다.
- Owner 결정(Notion 카드): 운영 표준 적용, 지정 저장소 사용, 격리 환경에서 실행, 원본 바이너리 공개 업로드 금지, 디컴파일 금지.

## START_GATE

**PARTIAL** (2026-12-03)

| 조건 | 상태 |
| --- | --- |
| 미션 ID·공식 제목 | 확인 |
| Notion 미션 페이지 | 확인 (재사용, 새 페이지 없음) |
| GitHub 저장소 | 확인 (빈 공개 저장소에 이 초기 문서를 처음 커밋) |
| 현행 운영 표준 | 확인 (Notion v1.3) |
| Git 실행 계약 | 확인 — 미션 시작 게이트·저장소 스타터가 glossary `main`에 있고 v1.3 표기 (링크는 이 문서 머리) |
| 로컬 상태 | 빈 원격을 새로 clone. 초기 커밋 전에는 HEAD 없음 — 실제 HEAD·push 결과는 RESUME에 기록 |
| Owner 목표·결정 | 확인 (Notion 카드) |
| 공식 원문 | **PARTIAL** — 요구사항 목록은 있으나 전문의 영구 보관 위치 없음 |
| 실습 환경 | **미확인** — OrbStack VM 미시작, B4-2 전용 Machine 구성 가능 여부 미검증 |
| 제공 자료 | 확인 (로컬 ZIP, 해시 기록) |
