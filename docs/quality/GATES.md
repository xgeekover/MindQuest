# 품질 문턱 (PLAN_Q §2)

- 문항 쪽: `tests/unit/test_content_quality.gd`, 측정은 `tests/fixtures/content_metrics.gd`
- 화면 쪽: `tests/integration/test_quality_gates.gd`
- 문턱마다 "켜짐"이 있다. 그 분야 단계가 merge될 때 켜서 실패 조건으로 바꾼다. 켜기 전에는 시험 출력에 값만 남는다(`[품질] …`).

## 재는 법

| 값 | 뜻 |
|---|---|
| longest_<시설>, longest_all | 고르기 문항 중 정답이 **혼자** 가장 긴 보기인 비율. 글자 수는 공백을 뺀다. 같은 길이의 다른 보기가 있으면 단서가 아니라 세지 않는다 |
| ox_absolute_x | "항상·모두·오직·절대·반드시·전혀·언제나·무조건"이 든 OX 문항 중 답이 X인 비율 |
| blank_circle_questions | 문제 글에 ○ 빈칸이 있는 문항 수. ○ 수가 정답 글자 수를 드러내므로 Q3에서 길이를 드러내지 않는 빈칸으로 바꾼다 |
| b1_prompt_median, b1_prompt_over35 | 1~2학년 문제 글 길이(공백 포함) 중앙값, 35자 넘는 비율. 지문 주제(l1_reading)는 뺀다 |
| b1_visual | 1~2학년 문항 중 그림(`visual`·`choice_art`)이 있는 비율 |
| why_wrong_all, why_wrong_b1 | 고르기 문항 중 보기별 "왜 아닌지"가 있는 비율 |
| topics_without_std | 성취기준 코드(`std`)가 없는 주제 수 |
| gen_restate | 수학 생성 문항(주제마다 30개, 고정 씨앗) 중 해설이 풀이 없이 정답만 되풀이하는 비율 |
| town_hud_buttons | 안내를 마친 마을에서 보이는 버튼 수 |
| tutorial_pages | 미미 안내 대화 쪽 수 |

## 문턱과 켜는 단계

| 값 | 문턱 | 켜는 단계 |
|---|---|---|
| longest_* | ≤ 0.40 | Q3 |
| ox_absolute_x | ≤ 0.65 | Q3 |
| blank_circle_questions | 0 | Q3 |
| b1_prompt_median | ≤ 20 | Q4 |
| b1_prompt_over35 | ≤ 0.05 | Q4 |
| b1_visual | ≥ 0.30 | Q4 |
| why_wrong_all | ≥ 0.70 | Q3 |
| why_wrong_b1 | ≥ 0.90 | Q3 |
| topics_without_std | 0 | Q3 |
| gen_restate | 0 | Q3 |
| town_hud_buttons | ≤ 7 | Q4 |
| tutorial_pages | ≤ 3 | Q4 |

숫자로 잴 수 없는 조건(복습 7일 시뮬레이션, 적응형 확률, 내 답 표시 등)은 각 단계의 시험에 있다(PLAN_Q §3).
