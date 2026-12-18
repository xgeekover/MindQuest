extends RefCounted
## 시험용: 문항의 정답·오답 값을 만든다(봇·통합 테스트). 게임 코드에서는 쓰지 않는다.


static func right(q: Dictionary):
	match String(q.get("type", "")):
		"choice":
			return int(q["answer"])
		"ox":
			return String(q["answer"])
		"number":
			return str(q["answer"])
		"text":
			var a = q["answer"]
			return String(a[0]) if typeof(a) == TYPE_ARRAY else String(a)
		"order":
			return q["answer"].duplicate()
		"match":
			var d := {}
			for p in q["answer"]:
				d[String(p[0])] = String(p[1])
			return d
	return null


static func wrong(q: Dictionary):
	match String(q.get("type", "")):
		"choice":
			return (int(q["answer"]) + 1) % q["choices"].size()
		"ox":
			return "X" if String(q["answer"]).to_upper() == "O" else "O"
		"number":
			return str(float(q["answer"]) + 1000.0)
		"text":
			return "모르겠어요아무말"
		"order":
			var a: Array = q["answer"].duplicate()
			a.reverse()
			if a == q["answer"]:
				a = []
			return a
		"match":
			return {}
	return null
