# ADR-003: 저장소 — JSON 파일 저장 + 저장소 인터페이스 (SQLite는 보류)

- 상태: 승인 (2026-12-16). 저장 형식 변환 부분은 **ADR-007로 대체**(2026-12-17). 1.x 구현은 함수 체인이 아니라 단일 `migrate()`였고, 2.0.0에서 `SaveMigrations` 체인으로 바꿨다.

## 배경
요구사항은 "JSON, SQLite 우선 검토"다. 저장 대상은 1인 플레이어 프로필(슬롯 3개)과 학습 기록이며, 동시 접근·복잡한 질의가 없다.

## 검토한 대안

| 대안 | 장점 | 단점 |
|---|---|---|
| A. SQLite (godot-sqlite GDExtension) | 학습 기록 질의·집계 용이, 트랜잭션 | 서드파티 네이티브 DLL 동봉 필요(Windows 백신 오탐·버전 호환 리스크), 이 환경에서 Windows DLL 동작 검증 불가 |
| B. JSON 파일 + 원자적 쓰기 + 백업 | 의존성 0, 사람이 읽을 수 있음, 디버깅 쉬움 | 기록이 수만 건 이상이면 파일 커짐 |
| C. Godot ConfigFile/Resource | 내장 | 스키마 버전 관리·외부 도구 검증이 불편, Resource 로드는 코드 실행 위험 |

## 결정
B를 채택한다. 단, 게임 코드는 `SaveRepository` 인터페이스(`load_slot/save_slot/list_slots/delete_slot`)만 사용하고, 구현체 `JsonFileRepository`를 주입한다. 향후 SQLite가 필요하면 같은 인터페이스의 `SqliteRepository`만 추가한다.

## 세부 규칙
- 경로: `user://saves/slot_{1..3}.json`, 직전 정상본 `slot_N.bak.json`
- 쓰기: 임시 파일 기록 → 다시 읽어 파싱 검증 → 기존 본을 .bak으로 교체 → 임시 파일을 본 파일로 이름 변경
- 읽기: 본 파일 파싱 실패/스키마 검증 실패 시 .bak으로 자동 복구하고 사용자에게 알림
- 스키마 버전 필드 `schema_version`, 마이그레이션 함수 체인으로 상위 버전 변환
- 학습 기록(answer log)은 최근 500건만 원본 유지, 이전 기록은 주제별 집계로 압축(파일 크기 상한)
- 설정(음량·접근성)은 슬롯과 분리해 `user://settings.cfg`

## 결과
네이티브 의존성이 없어 Windows 빌드 위험이 낮다. ERD(문서 04)는 논리 모델로 유지해 SQLite 이전 시 그대로 테이블화할 수 있다.
