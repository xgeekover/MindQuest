class_name GameState
extends RefCounted
## 저장 문서(v2)를 소유하고 영역별 슬라이스로 나눠 읽고 쓰게 한다 (ADR-015).
## 저장 문서의 구조를 아는 곳은 이 폴더(state/)와 SaveSchema·SaveMigrations뿐이다.
## 슬라이스는 시그널을 내지 않는다. 시그널은 Game과 서비스가 낸다.

var doc: Dictionary = {}
var profile: ProfileSlice
var learning: LearningSlice
var inventory: InventorySlice
var missions: MissionsSlice
var quests: QuestSlice
var town: TownSlice
var world: WorldSlice
var studio: StudioSlice
var pets: PetSlice
var wardrobe: WardrobeSlice
var projects: ProjectSlice
var adventure: AdventureSlice
var build: BuildSlice
var explore3d: Explore3dSlice
var maker: MakerSlice
var review: ReviewSlice
var towns: TownsSlice


func _init(d: Dictionary = {}) -> void:
	profile = ProfileSlice.new(self)
	learning = LearningSlice.new(self)
	inventory = InventorySlice.new(self)
	missions = MissionsSlice.new(self)
	quests = QuestSlice.new(self)
	town = TownSlice.new(self)
	world = WorldSlice.new(self)
	studio = StudioSlice.new(self)
	pets = PetSlice.new(self)
	wardrobe = WardrobeSlice.new(self)
	projects = ProjectSlice.new(self)
	adventure = AdventureSlice.new(self)
	build = BuildSlice.new(self)
	explore3d = Explore3dSlice.new(self)
	maker = MakerSlice.new(self)
	review = ReviewSlice.new(self)
	towns = TownsSlice.new(self)
	apply(d)


func apply(d: Dictionary) -> void:
	doc = d


func is_empty() -> bool:
	return doc.is_empty()


## 깊은 복사본(테스트·비교용). 모르는 키도 그대로 들어 있다.
func snapshot() -> Dictionary:
	return doc.duplicate(true)


## 하위 사전을 돌려준다. 없거나 형식이 틀리면 새로 만든다(슬라이스 전용).
func section(key: String) -> Dictionary:
	if typeof(doc.get(key)) != TYPE_DICTIONARY:
		doc[key] = {}
	return doc[key]


## 조건 판정용 읽기 전용 요약(QuestContext, ADR-010). 복사본이라 바꿔도 저장 문서에 영향이 없다.
## 판정이 동작하는 상태 어휘(stars, flag, facility_stage, td_level, has_item, project_done, hearts, adv_stage, adv_boss)에
## 필요한 값만 담는다. 문서를 읽기만 하고 빈 키를 새로 만들지 않는다.
func quest_context() -> Dictionary:
	var stars := {}
	var topics: Dictionary = doc.get("topics", {}) if typeof(doc.get("topics")) == TYPE_DICTIONARY else {}
	for k in topics.keys():
		if typeof(topics[k]) == TYPE_DICTIONARY:
			stars[k] = int(topics[k].get("stars", 0))
	var flags: Dictionary = doc.get("flags", {}) if typeof(doc.get("flags")) == TYPE_DICTIONARY else {}
	var st: Dictionary = doc.get("facility_stage", {}) if typeof(doc.get("facility_stage")) == TYPE_DICTIONARY else {}
	var prof: Dictionary = doc.get("profile", {}) if typeof(doc.get("profile")) == TYPE_DICTIONARY else {}
	return {
		"band": int(prof.get("band", 0)) if typeof(prof.get("band", 0)) in [TYPE_INT, TYPE_FLOAT] else 0,
		"stars": stars,
		"flags": flags.duplicate(true),
		"facility_stage": st.duplicate(true),
		"td_level": TownDevRules.level_for(town.td_points()),
		"items": _ctx_items(),
		"projects": _dict_at(_dict_at(doc, "projects"), "done").keys(),
		"hearts": _ctx_hearts(),
		"adv_stages": adventure.cleared_ids(),
		"adv_bosses": adventure.bosses().duplicate(),
	}


static func _dict_at(d: Dictionary, key: String) -> Dictionary:
	return d[key] if typeof(d.get(key)) == TYPE_DICTIONARY else {}


func _ctx_items() -> Dictionary:
	var out := {}
	var inv := _dict_at(doc, "inventory")
	for k in inv.keys():
		if typeof(inv[k]) == TYPE_DICTIONARY:
			out[k] = int(inv[k].get("qty", 0))
	return out


func _ctx_hearts() -> Dictionary:
	var out := {}
	var h := _dict_at(_dict_at(doc, "town"), "hearts")
	for k in h.keys():
		if typeof(h[k]) == TYPE_DICTIONARY:
			out[k] = BondRules.hearts_for(int(h[k].get("pts", 0)))
	return out
