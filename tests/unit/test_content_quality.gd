extends "res://tests/test_case.gd"
## Q0(PLAN_Q §2, docs/quality/GATES.md): 문항 품질 측정값과 문턱.
## 문턱은 그 분야 단계가 merge될 때 on = true로 바꿔 실패 조건이 된다. 그 전에는 값만 남긴다.

const Metrics := preload("res://tests/fixtures/content_metrics.gd")

## key: [비교, 문턱, 켜짐]. "<=": 값이 문턱 이하여야 함. ">=": 이상이어야 함.
const GATES := {
	"longest_all": ["<=", 0.40, true],
	"longest_digital": ["<=", 0.40, true],
	"longest_math": ["<=", 0.40, true],
	"longest_science": ["<=", 0.40, true],
	"longest_library": ["<=", 0.40, true],
	"longest_museum": ["<=", 0.40, true],
	"longest_workshop": ["<=", 0.40, true],
	"longest_english": ["<=", 0.40, true],
	"ox_absolute_x": ["<=", 0.65, true],
	"blank_circle_questions": ["<=", 0, true],
	"b1_prompt_median": ["<=", 20, true],
	"b1_prompt_over35": ["<=", 0.05, true],
	"b1_visual": [">=", 0.30, false],
	"why_wrong_all": [">=", 0.70, true],
	"why_wrong_b1": [">=", 0.90, true],
	"topics_without_std": ["<=", 0, true],
	"gen_restate": ["<=", 0.0, true],
}


func test_measure_and_gates() -> void:
	var m: Dictionary = Metrics.measure()
	var f := FileAccess.open("user://content_metrics.json", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(m, "  ", true))
		f.close()
	for k in GATES.keys():
		ok(m.has(k), "측정값 %s 없음" % k)
		if not m.has(k):
			continue
		var g: Array = GATES[k]
		var v := float(m[k])
		var pass_ := v <= float(g[1]) if String(g[0]) == "<=" else v >= float(g[1])
		print("  [품질] %s = %s (문턱 %s %s, %s)" % [k, str(snappedf(v, 0.001)), g[0], str(g[1]), "켜짐" if g[2] else "기록만"])
		if bool(g[2]):
			ok(pass_, "%s = %s, 문턱 %s %s" % [k, str(v), g[0], str(g[1])])


func test_longest_detector() -> void:
	ok(Metrics.answer_is_longest({"choices": ["가나다라", "가", "가나"], "answer": 0}))
	ok(not Metrics.answer_is_longest({"choices": ["가나", "다라", "가"], "answer": 0}), "같은 길이는 단서 아님")
	ok(not Metrics.answer_is_longest({"choices": ["가", "가나다"], "answer": 0}))


func test_restate_detector() -> void:
	ok(Metrics.is_restate("7 - 5 = 2 이에요."))
	ok(not Metrics.is_restate("일의 자리 2에서 5를 뺄 수 없어 받아내림해요. 12 - 5 = 7이에요."))
