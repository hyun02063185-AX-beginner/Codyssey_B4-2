# Agent Entry — B4-2

이 저장소에서 작업하는 모든 에이전트(Claude, Codex 등)가 따르는 진입 계약입니다. 상세 정책은 Notion 원본에 있으며 여기에 복제하지 않습니다.

1. 먼저 읽는다: [Notion 운영 표준 v1.3](https://app.notion.com/p/42962d4e03808166a75fd2f5383b0d9e) → [Notion B4-2 미션 카드](https://app.notion.com/p/3d462d4e038081e4afddc74379e1602b) → [docs/mission/START.md](docs/mission/START.md) → [docs/mission/RESUME.md](docs/mission/RESUME.md) → 승인된 작업 지시.
2. 실제 Git 상태를 확인한다: `git fetch`, `git status -sb`, `git log`. RESUME의 HEAD·단계와 다르거나 Notion과 충돌하면 **STOP/확인 필요**로 보고한다.
3. 공식 원문에 없는 요구를 공식 요구사항으로 만들지 않는다. 실습 계획·설계 선택은 공식 요구와 구분해 표시한다.
4. 보호 범위를 지킨다. 세부 내용은 [START.md §안전 제약](docs/mission/START.md#안전-제약)에 있다.
   - 제공 바이너리 디컴파일·리버스 엔지니어링 금지
   - 제공 ZIP·바이너리·비밀값을 저장소에 올리지 않음 (이 저장소는 **공개** 저장소)
   - B4-1 저장소와 B4-1 실습 Machine을 변경하지 않음
   - 단계 승인 없이 애플리케이션을 실행하거나 장애를 일으키지 않음
5. 실제로 실행해 확인한 결과만 PASS로 쓴다. 확인하지 못한 것은 `미확인`, `PARTIAL`, `BLOCKED`로 남긴다.
6. 단계(M0 → M1 → M2 → S0~S3)를 구분한다. 단계 전환·병합·공개는 Owner 승인을 따른다.
7. 작업을 마치면 실제 검증 결과, commit SHA, 다음 담당과 작업을 [RESUME.md](docs/mission/RESUME.md)에 남긴다.
8. 커밋·push 권한은 작업 지시에 적힌 범위를 따른다. 지시가 없으면 작업 브랜치에 로컬 커밋까지만 하고, push·병합은 Owner가 한다.
9. Herdr를 쓸 때 특정 PC의 절대경로·pane ID·포트에 의존하지 않는다. 그런 값은 그 세션에서 다시 확인한다.
