# ADR-001: 게임 엔진 — Godot 4.8 (GDScript) 채택

- 상태: 승인(자율 결정, 2026-12-16)
- 결정자: MIND QUEST 총괄 아키텍트(Claude)

## 배경

초등학생 대상 Windows PC용 3D 아이소메트릭 교육 게임을 1인(에이전트) 체제로 Phase 0~8까지 완성해야 한다. 학교·가정의 저사양 PC, 오프라인 실행, 콘텐츠 확장성, 라이선스 비용, 그리고 이 작업 환경(Linux 컨테이너, GUI 에디터 없음)에서 빌드·테스트가 가능한지가 핵심 조건이다.

## 비교

| 기준 | Godot 4.8 (GDScript) | Unity 6 (C#) |
|---|---|---|
| 라이선스/비용 | MIT, 런타임 수수료 없음 | Personal 무료이나 매출·자금 기준 초과 시 유료 플랜 필요, 약관 변경 이력 존재 |
| 배포 용량 | 템플릿 약 70~100MB, 단일 exe에 PCK 내장 가능 | 기본 빌드 150MB 이상 |
| 저사양 대응 | Compatibility 렌더러(OpenGL 3.3)로 내장 GPU 지원 | URP로 대응 가능, 설정 복잡 |
| 헤드리스 CI/자동화 | `--headless` 실행·테스트·Windows 내보내기 모두 Linux CLI로 가능 | 에디터 라이선스 활성화 필요, Linux에서 Windows 빌드 시 모듈 설치 필요 |
| 텍스트 기반 자산 | .tscn/.tres/.gd 모두 텍스트, diff·리뷰 쉬움 | .unity/.prefab YAML이나 GUID 의존, 수작업 편집 위험 |
| 학습 곡선/생산성 | 노드 구조 단순, 2D UI(Control) 강력 | 생태계·에셋스토어 풍부 |
| 3D 품질 상한 | 중상 | 상 |
| SQLite | 공식 미포함, GDExtension(godot-sqlite) 필요 | 플러그인 필요 |
| 접근성 | DisplayServer TTS(Windows SAPI) 내장 | 별도 플러그인 필요 |

## 결정

Godot 4.8-stable + GDScript를 사용한다. 렌더러는 ADR-002에 따라 Compatibility(OpenGL 3.3)로 한다.

## 근거

1. 이 작업 환경에서 실제로 빌드·테스트·Windows 내보내기까지 CLI로 검증할 수 있는 유일한 선택지다. Unity는 라이선스 활성화가 필요한 에디터 없이 빌드할 수 없어 "미검증 항목을 PASS로 표시하지 않는다"는 규칙을 지킬 수 없다.
2. 아이소메트릭 교육 게임은 Unity 수준의 그래픽 상한이 필요 없고, 저사양 PC 호환성이 더 중요하다.
3. 모든 장면/리소스가 텍스트라 리뷰와 유지보수가 쉽다.
4. 런타임 비용·약관 리스크가 없다.

## 결과와 리스크

- 공식 SQLite 미지원 → ADR-003에서 저장소 추상화로 해결.
- 3D 에셋 파이프라인 부족 → 절차적 메시(기본 도형 조합)로 스타일을 통일하고, 이후 glTF 교체 가능한 구조(AvatarBuilder/BuildingBuilder)로 둔다.
- GDScript 정적 타입 힌트를 적극 사용해 대규모 코드의 안정성을 보완한다.
