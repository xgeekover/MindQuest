# Phase 2: 학습 시스템·저장

- 날짜: 2026-12-16
- 판정: **PASS**

| 게이트 | 내용 |
|---|---|
| 구현 | Learning(세션, 채점, 힌트, 해설), AdaptiveRules(1~3단계), RewardRules(EXP·코인), Missions(메인·반복·튜토리얼), JsonFileRepository(원자적 쓰기, .bak, 손상 격리), 자동 저장 |
| 리뷰 | 수학 생성기 무한 루프, 생성 문항 ID 충돌, JSON 숫자 형 변환(float→int), 보기 위치 고정 문제를 찾아 고쳤다. |
| 테스트 | test_rules 10, test_game_loop 4, test_save_flow 4, test_math_generator 2 |
| 실행 검증 | 스크린샷 10~16(퀴즈, 피드백) |
| 남은 것 | 없음 |
