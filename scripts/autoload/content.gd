extends Node
## 교육 콘텐츠·게임 데이터 (res://content). 읽기 전용. 팩 목록은 content/manifest.json(ContentRegistry).

const BASE := "res://content"

var _facilities: Array = []
var _facility_by_id := {}
var _topic_by_id := {}
var _questions_by_topic := {}
var _codex_by_id := {}
var _codex_by_topic := {}
var _items: Array = []
var _item_by_id := {}
var _achievements: Array = []
var _missions := {}
var _npcs: Array = []
var _minigames: Array = []
var _minigame_by_id := {}
var _npc_by_id := {}
var _bonds_by_npc := {}
var _requests: Array = []
var _request_by_id := {}
var _upgrades: Array = []
var _town_props: Array = []
var _quests: Array = []
var _quest_by_id := {}
var _projects: Array = []
var _project_by_id := {}
var _pets: Array = []
var _pet_by_id := {}
var _pack_reviews := {}
var _regions: Array = []
var _region_by_id := {}
var _source_by_id := {}
var _adv_worlds: Array = []
var _build_blocks: Array = []
var _block_types: BlockTypes
var _build_shop: Array = []
var _adv_islands: Array = []
var _adv_stage_by_id := {}
var _adv_stages: Array = []
var _adv_enemy_by_id := {}
var _towns: Array = []
var _town_by_id := {}
var load_errors: Array = []


func _ready() -> void:
	reload()


func reload() -> void:
	load_errors.clear()
	var reg := ContentRegistry.new(BASE).load_all()
	load_errors.append_array(reg.errors)
	_facilities = reg.data["facilities"]
	_facility_by_id.clear()
	_topic_by_id.clear()
	for f in _facilities:
		_facility_by_id[f["id"]] = f
		for t in f.get("topics", []):
			t["facility"] = f["id"]
			_topic_by_id[t["id"]] = t
	_questions_by_topic.clear()
	for q in reg.data["questions"]:
		var tid := String(q.get("topic", ""))
		if not _topic_by_id.has(tid):
			load_errors.append("question %s has unknown topic %s" % [q.get("id", "?"), tid])
			continue
		q["band"] = int(_topic_by_id[tid]["band"])
		q["facility"] = String(_topic_by_id[tid]["facility"])
		if not _questions_by_topic.has(tid):
			_questions_by_topic[tid] = []
		_questions_by_topic[tid].append(q)
	_codex_by_id.clear()
	_codex_by_topic.clear()
	for c in reg.data["codex"]:
		_codex_by_id[c["id"]] = c
		if c.has("topic"):
			_codex_by_topic[c["topic"]] = c
	_items = reg.data["items"]
	_item_by_id.clear()
	for it in _items:
		_item_by_id[it["id"]] = it
	_achievements = reg.data["achievements"]
	_missions = reg.data["missions"]
	_npcs = reg.data["npcs"]
	_npc_by_id.clear()
	for n in _npcs:
		_npc_by_id[n["id"]] = n
	_bonds_by_npc.clear()
	for b in reg.data["bonds"]:
		_bonds_by_npc[String(b.get("npc", ""))] = b
	_requests = reg.data["requests"]
	_request_by_id.clear()
	for r in _requests:
		_request_by_id[r["id"]] = r
	_upgrades = reg.data["upgrades"]
	_town_props = reg.data["town_props"]
	_quests = reg.data["quests"]
	_quest_by_id.clear()
	for q in _quests:
		_quest_by_id[q["id"]] = q
	_pack_reviews = reg.reviews.duplicate()
	_projects = reg.data["projects"]
	_project_by_id.clear()
	for p in _projects:
		_project_by_id[p["id"]] = p
	_pets = reg.data["pets"]
	_pet_by_id.clear()
	for pd in _pets:
		_pet_by_id[pd["id"]] = pd
	_regions = reg.data["regions"]
	_region_by_id.clear()
	for r in _regions:
		_region_by_id[r["id"]] = r
	_source_by_id.clear()
	for sd in reg.data["sources"]:
		_source_by_id[sd["id"]] = sd
	_adv_worlds = reg.data["adv_worlds"].duplicate()
	_adv_worlds.sort_custom(func(a, b): return int(a.get("order", 0)) < int(b.get("order", 0)))
	_adv_stages = reg.data["adv_stages"].duplicate()
	_adv_stages.sort_custom(func(a, b):
		if String(a.get("world", "")) != String(b.get("world", "")):
			return String(a.get("world", "")) < String(b.get("world", ""))
		return int(a.get("order", 0)) < int(b.get("order", 0)))
	_adv_stage_by_id.clear()
	for st in _adv_stages:
		_adv_stage_by_id[st["id"]] = st
	_adv_enemy_by_id.clear()
	for en in reg.data["adv_enemies"]:
		_adv_enemy_by_id[en["id"]] = en
	_build_blocks = reg.data["build_blocks"].duplicate()
	_build_blocks.sort_custom(func(a, b): return int(a.get("num", 0)) < int(b.get("num", 0)))
	_block_types = BlockTypes.from_list(_build_blocks)
	_build_shop = reg.data["build_shop"].duplicate()
	_adv_islands = reg.data["adv_islands"].duplicate()
	_towns = reg.data["towns"].duplicate()
	_towns.sort_custom(func(a, b): return int(a.get("order", 0)) < int(b.get("order", 0)))
	_town_by_id.clear()
	for tw in _towns:
		_town_by_id[tw["id"]] = tw
	_minigames = reg.data["minigames"]
	_minigame_by_id.clear()
	for mg in _minigames:
		_minigame_by_id[mg["id"]] = mg
	if not load_errors.is_empty():
		for e in load_errors:
			push_warning("Content: " + String(e))


func facilities() -> Array:
	return _facilities


## 1.x 여섯 시설처럼 마을 등급·"모든 시설" 미션에 세는 시설(ADR-008).
func core_facilities() -> Array:
	var out: Array = []
	for f in _facilities:
		if bool(f.get("core", false)):
			out.append(f)
	return out


func facility(id: String) -> Dictionary:
	return _facility_by_id.get(id, {})


## 마을 지도에 건물로 서는 시설(지역 학습소는 빼고). 지역 학습소는 "region"이 town이 아니다(E7).
func town_facilities() -> Array:
	var out: Array = []
	for f in _facilities:
		if String(f.get("region", "town")) == "town":
			out.append(f)
	return out


func topic(id: String) -> Dictionary:
	return _topic_by_id.get(id, {})


func all_topics() -> Array:
	return _topic_by_id.values()


func topics_for(facility_id: String, band: int) -> Array:
	var out: Array = []
	for t in facility(facility_id).get("topics", []):
		if int(t["band"]) == band:
			out.append(t)
	return out


## Q4(OD-Q02): 주제의 grade_min(학년)보다 어린 학년이면 false. 학년을 모르면(0) 거르지 않는다.
func grade_ok(topic_id: String, grade: int) -> bool:
	if grade <= 0:
		return true
	var gm = topic(topic_id).get("grade_min", 0)
	return typeof(gm) not in [TYPE_INT, TYPE_FLOAT] or grade >= int(gm)


## 자동으로 고르는 목록(탐험 주제·복습 숲 등)에서 학년에 이른 주제를 뺀다. 다 빠지면 원래 목록을 그대로 둔다.
func filter_for_grade(topic_ids: Array, grade: int) -> Array:
	var out: Array = []
	for t in topic_ids:
		if grade_ok(String(t), grade):
			out.append(t)
	return out if not out.is_empty() else topic_ids


func questions_for(topic_id: String) -> Array:
	return _questions_by_topic.get(topic_id, [])


func question_count() -> int:
	var n := 0
	for k in _questions_by_topic.keys():
		n += _questions_by_topic[k].size()
	return n


func codex_entry(id: String) -> Dictionary:
	return _codex_by_id.get(id, {})


func codex_for_topic(topic_id: String) -> Dictionary:
	return _codex_by_topic.get(topic_id, {})


func codex_entries() -> Array:
	return _codex_by_id.values()


func items() -> Array:
	return _items


func item(id: String) -> Dictionary:
	return _item_by_id.get(id, {})


## {id: 아이템} 읽기 전용(내 집 배치 규칙용).
func item_map() -> Dictionary:
	return _item_by_id


func achievements() -> Array:
	return _achievements


func main_missions() -> Array:
	return _missions.get("main", [])


func daily_pool() -> Array:
	return _missions.get("daily_pool", [])


func npcs() -> Array:
	return _npcs


func minigames_for(facility_id: String, band: int) -> Array:
	var out: Array = []
	for mg in _minigames:
		if mg.get("facility", "") == facility_id and int(band) in mg.get("bands", [1, 2, 3]):
			out.append(mg)
	return out


func minigame(id: String) -> Dictionary:
	return _minigame_by_id.get(id, {})


func minigames() -> Array:
	return _minigames


# ---------------------------------------------------------------- 살아있는 마을 (E2, town_life 팩)

func npc(id: String) -> Dictionary:
	return _npc_by_id.get(id, {})


## 친밀도가 있는 주민(bonds 항목이 있는 NPC) id 목록. 콘텐츠 순서.
func bond_npcs() -> Array:
	var out: Array = []
	for n in _npcs:
		if _bonds_by_npc.has(String(n["id"])):
			out.append(String(n["id"]))
	return out


func bond(npc_id: String) -> Dictionary:
	return _bonds_by_npc.get(npc_id, {})


func requests() -> Array:
	return _requests


func request(id: String) -> Dictionary:
	return _request_by_id.get(id, {})


func upgrades() -> Array:
	return _upgrades


## 시설 하나의 발전 단계 정의(stage 순).
func upgrades_for(facility_id: String) -> Array:
	var out: Array = []
	for u in _upgrades:
		if String(u.get("facility", "")) == facility_id:
			out.append(u)
	out.sort_custom(func(a, b): return int(a["stage"]) < int(b["stage"]))
	return out


func town_props() -> Array:
	return _town_props


## 퀘스트 정의(E3, quest_world 팩). 순서는 팩 파일 순서.
func quests() -> Array:
	return _quests


func quest(id: String) -> Dictionary:
	return _quest_by_id.get(id, {})


# ---------------------------------------------------------------- 블록 땅 (W2, build 팩)

## 블록 종류(num 순서).
func build_blocks() -> Array:
	return _build_blocks


## 내 땅 블록 가게 물건(W3, OD-W13 A).
func build_shop() -> Array:
	return _build_shop


## 3D 탐험 섬(W4, adventure 팩 islands.json).
func adv_islands() -> Array:
	return _adv_islands


func adv_island(id: String) -> Dictionary:
	for i in _adv_islands:
		if String(i.get("id", "")) == id:
			return i
	return {}


## 이 모험 세계의 섬(없으면 {}: 그 세계는 아직 옆 시점 스테이지).
func adv_island_for_world(world_id: String) -> Dictionary:
	for i in _adv_islands:
		if String(i.get("world", "")) == world_id:
			return i
	return {}


## 블록 종류 표(번호·성질 빠른 찾기). 땅 데이터·메시·규칙이 쓴다.
func block_types() -> BlockTypes:
	return _block_types


# ---------------------------------------------------------------- 통합 프로젝트 (E4, projects 팩)

func projects() -> Array:
	return _projects


func project(id: String) -> Dictionary:
	return _project_by_id.get(id, {})


## 팩의 검수 상태(manifest review). "drafted" = 검수 전, "ai_reviewed" = AI 교사 2인 검수 완료(실제 교사 검수 아님), "reviewed" = 교사 검수 완료.
func pack_review(pack_id: String) -> String:
	return String(_pack_reviews.get(pack_id, ""))


## 읽은 팩 id(읽은 순서).
func pack_ids() -> Array:
	return _pack_reviews.keys()


## 이 빌드에 들어 있는 팩인가. 검수 전 지역 팩을 뺀 빌드(2.0.0)에서는 knowledge_world가 없다.
func has_pack(pack_id: String) -> bool:
	return _pack_reviews.has(pack_id)


func project_review(project_id: String) -> String:
	return pack_review(String(project(project_id).get("_pack", "")))


## 검수 상태를 화면 글자로. 모르는 값은 검수 전으로 본다(안전한 쪽).
static func review_label(review: String) -> String:
	match review:
		"reviewed":
			return "교사 검수 완료"
		"ai_reviewed":
			return "AI 검수 완료"
	return "교사 검수 전"


## 도감의 프로젝트 기록 카드(facility "project").
func project_codex(project_id: String) -> Dictionary:
	for c in _codex_by_id.values():
		if String(c.get("project", "")) == project_id:
			return c
	return {}


# ---------------------------------------------------------------- 캐릭터 생활 (E6, character 팩)

## 펫 성장 정의 [{id, stages:[{stage, need}]}]. id는 펫 아이템 id와 같다.
func pets() -> Array:
	return _pets


func pet_def(item_id: String) -> Dictionary:
	return _pet_by_id.get(item_id, {})


## 펫 단계표(need 오름차순). 정의가 없으면 자라지 않는 펫([0]).
func pet_stages(item_id: String) -> Array:
	return pet_def(item_id).get("stages", [{"stage": 0, "need": 0}])


# ---------------------------------------------------------------- 지식 세계 (E7, knowledge_world 팩)

## 탐험 지역 정의 [{id, name, facility, theme, unlock, town_gate, markers}].
func regions() -> Array:
	return _regions


## S: 기차로 오가는 마을 목록(order 순). snow_town 팩이 없으면 빈 배열.
func towns() -> Array:
	return _towns


func town(town_id: String) -> Dictionary:
	return _town_by_id.get(town_id, {})


## 지역 id → 그 지역을 마을로 쓰는 마을 정의(없으면 빈 사전).
func town_for_region(region_id: String) -> Dictionary:
	for tw in _towns:
		if String(tw.get("region", "")) == region_id:
			return tw
	return {}


func region(id: String) -> Dictionary:
	return _region_by_id.get(id, {})


func region_marker(region_id: String, marker_id: String) -> Dictionary:
	for m in region(region_id).get("markers", []):
		if String(m["id"]) == marker_id:
			return m
	return {}


## 교육과정 출처 {id, curriculum, unit, refs, checked, note}.
func source(id: String) -> Dictionary:
	return _source_by_id.get(id, {})


# ---------------------------------------------------------------- 모험 모드 (A4, adventure 팩)

## 모험 세계 [{id, title, order, facility, unlock, boss_stage, reward_tool, boss_codex}] (order 순서)
func adv_worlds() -> Array:
	return _adv_worlds


func adv_world(id: String) -> Dictionary:
	for w in _adv_worlds:
		if String(w["id"]) == id:
			return w
	return {}


## 세계의 스테이지(order 순서, 보스 방 포함)
func adv_stages_for(world_id: String) -> Array:
	var out: Array = []
	for st in _adv_stages:
		if String(st.get("world", "")) == world_id:
			out.append(st)
	return out


func adv_stages() -> Array:
	return _adv_stages


func adv_stage(id: String) -> Dictionary:
	return _adv_stage_by_id.get(id, {})


func adv_enemy(id: String) -> Dictionary:
	return _adv_enemy_by_id.get(id, {})
