# ADR-004: 교육 콘텐츠 형식과 규칙 기반 적응형 학습

- 상태: 승인 (2026-12-16)

## 콘텐츠 형식
- 위치: `res://content/`
  - `facilities.json`: 시설 6개 정의(이름, 색, 위치, 주제 목록)
  - `questions/<facility>.json`: 문항 은행. 문항 = `{id, topic, band, difficulty(1~3), type, prompt, choices?, answer, hints[], explanation, basis}`
  - `codex.json`, `items.json`, `achievements.json`, `missions.json`, `npcs.json`, `minigames.json`
- 수학 연산·분수·약수 등은 **절차적 생성기**(`MathGenerator`)가 매번 새 문항을 만들고 정답을 코드로 계산한다(정답 오류 가능성 제거). 개념형 문항(도형 성질 등)은 문항 은행을 함께 쓴다.
- 문항 type: `choice`(객관식), `ox`, `number`(숫자 입력), `text`(짧은 단어 입력, 허용 답 목록), `order`(순서), `match`(짝)
- 모든 문항은 해설(`explanation`)과 1개 이상의 힌트를 가진다(검증기에서 강제).
- `basis`에 근거(교육과정 영역/학년군)를 적는다. 외부 전문가 검수 전 상태는 문서 OPEN_QUESTIONS에 명시한다.

## 적응형 규칙 (주제 단위)
- 상태: 주제별 `level`(1~3), 최근 결과 큐(최대 6), 연속 오답 수
- 승급: 최근 5문항 중 4문항 이상 정답 → level+1(최대 3), 큐 초기화
- 강등: 최근 4문항 중 정답 1개 이하 → level-1(최소 1), 큐 초기화
- 연속 오답 2회: 다음 문항에 첫 힌트를 자동 제안하고 격려 문구 표시(벌점 없음)
- 학년군 자체는 자동으로 바꾸지 않는다(보호자·학습자가 설정에서 변경). 대신 level 1에서 계속 어려워하면 "쉬운 단계로 복습"을 진도 화면에 제안.
- 보상: 정답 EXP = 10 × level, 힌트 사용 시 50%(최소 3), 오답은 0(차감 없음). 세션 완료 보너스 있음.

## 근거
규칙 기반은 설명 가능하고 테스트 가능하며(단위 테스트로 경계값 검증), 학습 데이터가 쌓인 뒤 IRT/BKT 같은 통계 모델로 교체할 수 있도록 `AdaptiveRules` 클래스에 격리한다.
