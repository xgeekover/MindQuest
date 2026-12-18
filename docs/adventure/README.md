# MIND QUEST 모험 모드 설계 문서 (A0)

- 작성일: 2026-12-18
- 기준 코드: 2.0.0 (커밋 `6ce6ed0`). 이 폴더와 ADR-016~018은 **설계와 계획만** 담는다. 코드·콘텐츠·기존 문서는 바꾸지 않았다.
- 상태: 2026-12-18 Joon 승인("기본안대로 A1 시작"), ADR-016~018 채택. A1 움직임 코어 조건부 완료(보고 `docs/phase-reports/PHASE_A1.md`). A2 흐림이와 문제 조건부 완료(2026-12-18 Joon "A2 시작", 보고 `docs/phase-reports/PHASE_A2.md`). A3 보스 뭉게셈 조건부 완료(2026-12-18 Joon "기본안대로 A3 시작", OD-A05 A·OD-A06 A, 보고 `docs/phase-reports/PHASE_A3.md`). A4 모험 지도·저장·보상 조건부 완료(2026-12-18 Joon "기본안대로 A4 시작", OD-A03 A·OD-A10 A, 보고 `docs/phase-reports/PHASE_A4.md`). A5 세 세계 콘텐츠 조건부 완료(2026-12-18 Joon "기본안대로 A5 시작", OD-A07 A·OD-A08 A·OD-A09 A, 보고 `docs/phase-reports/PHASE_A5.md`). A6 다듬기·2.1.0 배포 준비 조건부 완료(2026-12-18 Joon "A6 시작", 보고 `docs/phase-reports/PHASE_A6.md`, 업그레이드 확인표 `UPGRADE_CHECKLIST_2.1.0.md`). 커밋·올리기는 Joon 요청 대기.

## 읽는 순서

| 순서 | 문서 | 내용 |
|---|---|---|
| 1 | [A0_REPORT.md](A0_REPORT.md) | 최종 보고: 결론, 정할 것, 다음 단계 시작 조건 |
| 2 | [01_ADVENTURE_GDD.md](01_ADVENTURE_GDD.md) | 게임 디자인: 흐림이·보스·아이템·하트·도움 모드·세계 |
| 3 | [02_ARCHITECTURE.md](02_ARCHITECTURE.md) | 기술 설계: 재사용, 새 모듈, 모터, 스테이지 형식, 저장, 성능 |
| 4 | [03_FEATURE_MAPPING.md](03_FEATURE_MAPPING.md) | 기존 기능 연결, 새 기능 AV-01~23, 위험 RA-01~11 |
| 5 | [04_ROADMAP.md](04_ROADMAP.md) | A1~A6 작업과 완료 기준 |
| 6 | [05_TEST_STRATEGY.md](05_TEST_STRATEGY.md) | 테스트, 검증기 규칙 ADV-01~09, 도달 검사 |
| 7 | [06_OPEN_DECISIONS.md](06_OPEN_DECISIONS.md) | ADR-016~018, 정할 것 OD-A01~A11 |
| 8 | [07_ORIGINALITY_GUIDE.md](07_ORIGINALITY_GUIDE.md) | 다른 게임과 닮지 않게 하는 지침 |

## 번호 체계

| 접두어 | 뜻 |
|---|---|
| AV-xx | 모험 모드 새 기능(03 §2) |
| RA-xx | 모험 모드 위험(03 §3) |
| OD-Axx | 모험 모드 정할 것(06 §2) |
| ADV-xx | 검증기 규칙(05 §2) |
| CP-11~15 | 아동 보호 요구 추가(01 §14) |
| T-Ax-xx | 단계별 작업(04) |
| A1~A6 | 모험 모드 개발 단계 |
