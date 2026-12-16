# Phase 8: 빌드·릴리스 준비

- 날짜: 2026-12-16
- 판정: **부분 검증**

| 게이트 | 내용 |
|---|---|
| 구현 | export_presets.cfg(Windows x64 단일 exe, Linux 검증용), 설치 안내, 릴리스 노트, README, 라이선스 고지, 상태·결정·질문·백로그 문서 |
| 리뷰 | 내보내기 결과에 tests/·tools/·docs/가 빠졌는지 로그로 확인했다. |
| 테스트 | Windows·Linux 내보내기 종료 코드 0 |
| 실행 검증 | Linux 빌드 실행 점검 SMOKE PASS(Xvfb·헤드리스) |
| 남은 것 | Windows 실기 실행 미검증(Q-02), 코드 서명 없음(Q-05) |
