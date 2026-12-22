# 점수표 (PLAN_Q)

단계가 merge될 때마다 측정값을 적는다. 점수는 Q7 독립 재검토에서만 매긴다(그 전 칸은 PLAN_Q §4의 추정).

## 측정값

| 값 | 3.3.0 (Q0) | 문턱 |
|---|---|---|
| longest_all | 0.384 | ≤ 0.40 |
| longest_digital | 0.685 | ≤ 0.40 |
| longest_science | 0.367 | ≤ 0.40 |
| longest_library | 0.346 | ≤ 0.40 |
| longest_workshop | 0.319 | ≤ 0.40 |
| longest_museum | 0.298 | ≤ 0.40 |
| longest_math | 0.077 | ≤ 0.40 |
| ox_absolute_x | 0.852 | ≤ 0.65 |
| blank_circle_questions | 28 | 0 |
| b1_prompt_median | 23 | ≤ 20 |
| b1_prompt_over35 | 0.070 | ≤ 0.05 |
| b1_visual | 0.000 | ≥ 0.30 |
| why_wrong_all | 0.000 | ≥ 0.70 |
| why_wrong_b1 | 0.000 | ≥ 0.90 |
| topics_without_std | 87 | 0 |
| gen_restate | 0.486 | 0 |
| town_hud_buttons | 13 | ≤ 7 |
| tutorial_pages | 8 | ≤ 3 |

3.3.0 검토에서 검토자가 잰 값(디지털 87%, 1~2학년 중앙값 23자)과 다른 것은 재는 법이 달라서다. 검토자는 정답과 같은 길이의 보기가 있어도 셌고, 여기서는 정답이 혼자 가장 길 때만 센다(GATES.md).

## Q2 (복습 상자)

- 시뮬레이션(ADR-025 §4): 3지선다 찍기 2단계 이상 비율 0.110 → 0.051, 정답률 70% 아이 단계 바뀜 8.1 → 3.97
- 7일 흐름 시험(test_review_q2): 틀린 문항이 다음 날 같은 시설의 판 앞에 나오고, 1·3·7일 간격으로 3번 맞히면 숙달
