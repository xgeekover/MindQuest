# MIND QUEST 확장판 설계 문서 (Phase 0)

- 작성일: 2026-12-17
- 기준 코드: 1.1.0 (커밋 `c37324f`). 이 폴더의 문서는 **설계와 계획만** 담고, 코드·콘텐츠·기존 문서는 바꾸지 않았다.
- 상태: 모두 "제안". Joon의 승인 전이다.

## 읽는 순서

| 순서 | 문서 | 내용 | 먼저 볼 사람 |
|---|---|---|---|
| 1 | [PHASE_X0_REPORT.md](PHASE_X0_REPORT.md) | 최종 보고: 결론, 위험, 결정할 것, 다음 단계 착수 조건 | 모두 |
| 2 | [00_CURRENT_STATE_REPORT.md](00_CURRENT_STATE_REPORT.md) | 현재 프로젝트 상태 분석, 위험 R-01~R-17 | 기술 리드 |
| 3 | [01_EXPANSION_GDD.md](01_EXPANSION_GDD.md) | 확장판 게임 디자인: 여섯 기둥, 핵심 루프, 아동 보호 체크리스트 CP-01~CP-10 | 기획·교육 |
| 4 | [02_SYSTEM_ARCHITECTURE.md](02_SYSTEM_ARCHITECTURE.md) | 시스템 아키텍처, 모듈, 데이터 스키마 초안, 성능 예산 | 개발 |
| 5 | [03_FEATURE_MAPPING.md](03_FEATURE_MAPPING.md) | 기존 → 확장 기능 매핑, 신규 기능 N-01~N-22, 의존성, 충돌 위험 | 개발·기획 |
| 6 | [04_SAVE_MIGRATION.md](04_SAVE_MIGRATION.md) | 세이브 호환성과 v1→v2 마이그레이션 | 개발 |
| 7 | [05_ROADMAP.md](05_ROADMAP.md) | Expansion 1~7 범위·선행 조건·작업 목록·완료 기준 | 모두 |
| 8 | [06_TEST_STRATEGY.md](06_TEST_STRATEGY.md) | 테스트 단계, 고정 샘플 세이브, 검증기 규칙, 성능·아동 보호 자동 검사 | 개발·QA |
| 9 | [07_OPEN_DECISIONS.md](07_OPEN_DECISIONS.md) | ADR 목록과 미결정 사항 OD-01~OD-15 | Joon |

새 ADR(제안): `docs/adr/ADR-007` ~ `ADR-015` (목록은 07 §1).

## 번호 체계

| 접두어 | 뜻 | 정의된 곳 |
|---|---|---|
| R-xx | 위험 | 00 §10 |
| N-xx | 신규 기능 | 03 §2 |
| CP-xx | 아동 보호 요구사항 | 01 §12 |
| OD-xx | 미결정 사항 | 07 §2 |
| ADR-0xx | 아키텍처 결정 기록 | `docs/adr/` |
| T-Ex-xx | 단계별 작업 | 05 |
| E1~E7 | 확장 단계 | 05 §0 |
