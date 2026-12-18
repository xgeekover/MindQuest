class_name QuestText
extends RefCounted
## 퀘스트 단계의 "할 일" 문장과 진행 숫자 (E3). 순수 함수만 둔다.
##
## 할 일 문장을 콘텐츠에 손으로 쓰지 않고 조건에서 만든다. 그래서 학년군이 바뀌어
## band_alt가 다른 주제를 가리키면 문장도 같이 바뀐다(T-E3-06).
## names: {"topic": {id: 이름}, "npc": {...}, "facility": {...}, "minigame": {...},
##         "item": {...}, "region": {...}, "project": {...}, "adv_stage": {...}, "adv_world": {...}}


static func _name(names: Dictionary, kind: String, id: String) -> String:
	var table: Dictionary = names.get(kind, {})
	return String(table.get(id, id))


## 조건 하나를 아이에게 보여 줄 할 일 문장으로.
static func goal(cond: Dictionary, names: Dictionary, depth: int = 0) -> String:
	if depth > ConditionEval.MAX_DEPTH:
		return ""
	var t := String(cond.get("type", ""))
	match t:
		"talk":
			return "%s 이야기하기" % Josa.wa(_name(names, "npc", String(cond.get("npc", ""))))
		"study":
			var topic := _name(names, "topic", String(cond.get("topic", "")))
			var sessions := int(cond.get("sessions", 1))
			var mc := int(cond.get("min_correct", 1))
			var s := "'%s' 공부" % topic
			s += " %d번 하기" % sessions if sessions > 1 else " 한 번 하기"
			if mc > 1:
				s += "(%d문제 이상 맞히기)" % mc
			return s
		"stars":
			return "'%s'에서 별 %d개 모으기" % [_name(names, "topic", String(cond.get("topic", ""))), int(cond.get("n", 1))]
		"minigame":
			var mg := _name(names, "minigame", String(cond.get("id", "")))
			var pct := int(round(float(cond.get("min_ratio", 0.0)) * 100.0))
			if pct > 0:
				return "'%s' 놀이에서 점수 %d%% 이상 받기" % [mg, pct]
			return "'%s' 놀이 한 번 하기" % mg
		"creation":
			var n := int(cond.get("n", 1))
			var act := _name(names, "minigame", String(cond.get("activity", "")))
			return "'%s'에서 작품 %s" % [act, "%d개 만들기" % n if n > 1 else "하나 만들기"]
		"visit":
			var spot := String(cond.get("spot", ""))
			if spot != "":
				return "%s에 들어가 보기" % _name(names, "facility", spot)
			return "%s에 가 보기" % _name(names, "region", String(cond.get("region", "")))
		"has_item":
			var n := int(cond.get("n", 1))
			var item := _name(names, "item", String(cond.get("id", "")))
			return "%s 갖기" % item if n <= 1 else "%s %d개 갖기" % [item, n]
		"flag":
			return String(cond.get("text", "이야기 이어 가기"))
		"facility_stage":
			var fac := _name(names, "facility", String(cond.get("id", "")))
			return "%s %d단계까지 복구하기" % [Josa.eul(fac), int(cond.get("n", 1))]
		"td_level":
			return "마을 발전도 %d단계 만들기" % int(cond.get("n", 1))
		"project_done":
			return "'%s' 프로젝트 끝내기" % _name(names, "project", String(cond.get("id", "")))
		"hearts":
			return "%s 친밀도 하트 %d개 만들기" % [_name(names, "npc", String(cond.get("npc", ""))), int(cond.get("n", 1))]
		"adv_stage":
			return "모험 '%s'에서 큰 등불 켜기" % _name(names, "adv_stage", String(cond.get("id", "")))
		"adv_boss":
			return "모험 '%s'의 보스와 친구 되기" % _name(names, "adv_world", String(cond.get("world", "")))
		"all", "any":
			var parts: Array = []
			for sub in cond.get("of", []):
				if typeof(sub) == TYPE_DICTIONARY:
					parts.append(goal(sub, names, depth + 1))
			return (", " if t == "all" else " 또는 ").join(parts)
	return ""


## 진행 숫자 [지금, 목표]. 숫자로 보여 줄 수 없는 조건은 [0, 0].
## 상태 조건은 ctx에서, 사건 조건은 counters에서 읽는다(ConditionEval과 같은 키).
static func progress(cond: Dictionary, ctx: Dictionary, counters: Dictionary) -> Array:
	var t := String(cond.get("type", ""))
	match t:
		"study":
			var key := "study:%s:%d" % [cond.get("topic", ""), int(cond.get("min_correct", 1))]
			var need := int(cond.get("sessions", 1))
			return [mini(int(counters.get(key, 0)), need), need]
		"stars":
			var need := int(cond.get("n", 1))
			return [mini(int((ctx.get("stars", {}) as Dictionary).get(String(cond.get("topic", "")), 0)), need), need]
		"creation":
			var need := int(cond.get("n", 1))
			return [mini(int(counters.get("creation:%s" % cond.get("activity", ""), 0)), need), need]
		"has_item":
			var need := int(cond.get("n", 1))
			return [mini(int((ctx.get("items", {}) as Dictionary).get(String(cond.get("id", "")), 0)), need), need]
		"facility_stage":
			var need := int(cond.get("n", 1))
			return [mini(int((ctx.get("facility_stage", {}) as Dictionary).get(String(cond.get("id", "")), 0)), need), need]
		"td_level":
			var need := int(cond.get("n", 1))
			return [mini(int(ctx.get("td_level", 0)), need), need]
		"hearts":
			var need := int(cond.get("n", 1))
			return [mini(int((ctx.get("hearts", {}) as Dictionary).get(String(cond.get("npc", "")), 0)), need), need]
	return [0, 0]
