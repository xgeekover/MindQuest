extends Node
## 캐릭터 생활 (확장 E6, 01_EXPANSION_GDD §8, ADR-013).
## - 옷장: 액세서리·신발 칸과 세트 3개(세트 1·2·3) 저장·입기.
## - 펫 성장: 지금 데리고 다니는 펫(avatar.pet)만, 공부·놀이·창작·처음 가 본 장소로만 자란다.
##   시간이 지나도 줄지 않고, 돌보지 않아도 불이익이 없다. 돌보기는 친밀도만 올린다(OD-06 A, 무료).
## - 탐험 도구: 퀘스트로만 받는 도구(팔지 않고 잃어버리지 않음). 지도·채집통은 지금 쓰고, 돋보기는 E7 숨은 표식용.
## 날짜·시각을 읽지 않는다(성장 규칙은 PetRules).

const TOOL_IDS := ["tool_magnifier", "tool_map", "tool_jar"]
const CARE_TEXT := {"pat": "쓰다듬기", "play": "놀아 주기", "treat": "간식 주기"}


func _ready() -> void:
	EventBus.session_finished.connect(func(_s): _gain("study"))
	EventBus.minigame_finished.connect(func(_r): _gain("minigame"))
	EventBus.creation_finished.connect(func(_a): _gain("creation"))
	EventBus.facility_entered.connect(func(fid): _gain("explore", String(fid)))
	EventBus.region_changed.connect(_on_region_changed)


func _on_region_changed(region_id: String) -> void:
	# 마을은 시작하는 곳이라 탐험 점수를 주지 않는다. 새 지역(내 집 등)에 처음 데려가면 준다.
	if region_id != "town":
		_gain("explore", "region:" + region_id)


func _writable() -> bool:
	return Game.has_profile() and not Game.read_only


# ================================================================ 펫

## 지금 데리고 다니는 펫 id. 없으면 "".
func current_pet() -> String:
	if not Game.has_profile():
		return ""
	var p := String(Game.avatar().get("pet", "none"))
	return "" if p == "none" or Content.item(p).is_empty() else p


## 펫 기록(고쳐 읽은 사본). 바꿔도 저장 문서에 영향이 없다.
func pet_record(item_id: String) -> Dictionary:
	if not Game.has_profile():
		return PetRules.empty_record()
	return PetRules.normalize(Game.state.pets.growth(item_id), Content.pet_stages(item_id))


func pet_stage(item_id: String) -> int:
	return int(pet_record(item_id)["stage"]) if item_id != "" else 0


## 가진 펫 가운데 가장 높은 단계(업적 pet_stage).
func max_pet_stage() -> int:
	var best := 0
	if not Game.has_profile():
		return 0
	for id in Game.state.pets.ids():
		best = maxi(best, pet_stage(String(id)))
	return best


## 진행 막대용 {stage, name, pts, from, to(다 자랐으면 -1), affinity}
func pet_progress(item_id: String) -> Dictionary:
	var rec := pet_record(item_id)
	var stages := Content.pet_stages(item_id)
	var st := int(rec["stage"])
	return {"stage": st, "name": PetRules.stage_name(st), "pts": int(rec["pts"]),
		"from": PetRules.stage_need(st, stages), "to": PetRules.next_need(st, stages),
		"affinity": int(rec["affinity"]), "places": rec["places"].size()}


func _gain(event_type: String, place: String = "") -> void:
	var pid := current_pet()
	if pid == "" or not _writable():
		return
	var stages := Content.pet_stages(pid)
	var res := PetRules.gain(Game.state.pets.growth(pid), event_type, place, stages)
	if int(res["added"]) <= 0:
		return
	Game.state.pets.set_growth(pid, res["rec"])
	Game.mark_dirty()
	EventBus.pets_changed.emit()
	if res["grew"]:
		var nm := String(Content.item(pid).get("name", "펫"))
		EventBus.toast.emit("%s 되었어요!" % _grew_text(nm, int(res["stage"])), "pet")
		EventBus.pet_grew.emit(pid, int(res["stage"]))
		Game.save_now()


static func _grew_text(pet_name: String, stage: int) -> String:
	# "작은 새가 어린이가 되었어요!" 형식(앞 조사만 이름에 맞춘다)
	return "%s %s" % [Josa.i(pet_name), "어린이가" if stage == 1 else "어른이"]


## 돌보기(무료). 친밀도만 오른다. 반환: 아이에게 보여 줄 한마디.
func care(action: String) -> String:
	var pid := current_pet()
	if pid == "" or not action in CARE_TEXT:
		return ""
	if _writable():
		Game.state.pets.set_growth(pid, PetRules.care(Game.state.pets.growth(pid), action, Content.pet_stages(pid)))
		Game.mark_dirty()
		EventBus.pets_changed.emit()
	var nm := String(Content.item(pid).get("name", "펫"))
	match action:
		"pat":
			return "%s 기분 좋아해요." % Josa.i(nm)
		"play":
			return "%s 신나게 뛰어놀아요." % Josa.i(nm)
		_:
			return "%s 맛있게 먹어요." % Josa.i(nm)


# ================================================================ 옷장

## 지금 모습(세트에 담는 칸만).
func look_now() -> Dictionary:
	var av := Game.avatar()
	var out := {}
	for k in WardrobeSlice.SET_KEYS:
		out[k] = String(av.get(k, SaveSchema.DEFAULT_AVATAR.get(k, AvatarLook.DEFAULTS.get(k, "none"))))
	return out


## i번째 세트(0~2). 비었으면 빈 사전.
func get_set(i: int) -> Dictionary:
	return Game.state.wardrobe.get_set(i).duplicate() if Game.has_profile() else {}


func save_set(i: int) -> bool:
	if not _writable() or i < 0 or i >= WardrobeSlice.SET_COUNT:
		return false
	Game.state.wardrobe.put_set(i, look_now())
	Game.mark_dirty()
	EventBus.wardrobe_changed.emit()
	Game.save_now()
	return true


## 세트 입기. 지금 쓸 수 없는 값(가지고 있지 않은 물건·모르는 색)은 건너뛴다. 하나라도 바꿨으면 true.
func wear_set(i: int) -> bool:
	var s := get_set(i)
	if s.is_empty() or not Game.has_profile():
		return false
	var changed := false
	for k in WardrobeSlice.SET_KEYS:
		if not s.has(k):
			continue
		var v := String(s[k])
		if v == String(Game.avatar().get(k, "")) or not can_wear(k, v):
			continue
		Game.state.profile.set_avatar_value(k, v)
		changed = true
	if changed:
		Game.mark_dirty()
		EventBus.avatar_changed.emit()
	return changed


## 그 칸에 그 값을 입을 수 있나(가방에서 고를 수 있는 값과 같은 규칙).
func can_wear(key: String, value: String) -> bool:
	match key:
		"hair", "outfit":
			return value in color_choices(key)
		"hat", "accessory", "shoes":
			if value == "none":
				return true
			var it := Content.item(value)
			return not it.is_empty() and String(it.get("kind", "")) == key and Game.has_item(value)
		"pattern":
			# V2: 옷 무늬는 상점 아이템
			if value == "none":
				return true
			var pt := Content.item(value)
			return not pt.is_empty() and String(pt.get("kind", "")) == "pattern" and Game.has_item(value)
		"acc_head", "acc_face", "acc_body":
			# V1: 장식 3칸. 가진 장식 아이템이고 모양이 그 칸에 맞아야 한다.
			if value == "none":
				return true
			var a := Content.item(value)
			return not a.is_empty() and String(a.get("kind", "")) == "accessory" and Game.has_item(value) \
				and AvatarLook.slot_for_model(String(a.get("params", {}).get("model", ""))) == key
	# 피부·머리 모양·얼굴·옷 모양 등 무료 부품(V1, 성별 구분 없음)
	return AvatarLook.can_choose(key, value)


## 머리·옷 색 고르기 목록(기본 색 + 가진 머리색·옷 아이템 색).
func color_choices(key: String) -> Array:
	# V2: 무료 기본 색은 머리 10·옷 16(AvatarLook). 상점 색(가진 것)은 뒤에 붙는다.
	var out: Array = (AvatarLook.HAIRS if key == "hair" else AvatarLook.OUTFITS).duplicate()
	for it in Content.items():
		if String(it.get("kind", "")) == key and Game.has_item(String(it["id"])):
			var c := String(it.get("params", {}).get("color", ""))
			if c != "" and not c in out:
				out.append(c)
	return out


# ================================================================ 탐험 도구

func has_tool(tool_id: String) -> bool:
	return Game.has_profile() and Game.has_item(tool_id)


## 가진 도구 아이템(콘텐츠 순서).
func owned_tools() -> Array:
	var out: Array = []
	for it in Content.items():
		if String(it.get("kind", "")) == "tool" and has_tool(String(it["id"])):
			out.append(it)
	return out


## 채집통: 배움터마다 모은 도감 카드 수 [{facility, name, have, total}] (주제 카드만 센다).
func jar_summary() -> Array:
	var out: Array = []
	for f in Content.core_facilities():
		var fid := String(f["id"])
		var have := 0
		var total := 0
		for t in f.get("topics", []):
			var c := Content.codex_for_topic(String(t["id"]))
			if c.is_empty():
				continue
			total += 1
			if Game.has_codex(String(c["id"])):
				have += 1
		out.append({"facility": fid, "name": String(f.get("name", fid)), "have": have, "total": total})
	return out
