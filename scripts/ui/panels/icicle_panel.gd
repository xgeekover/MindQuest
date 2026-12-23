class_name IciclePanel
extends ModalPanel
## S4: 고드름 실로폰. 역 옆에 매달린 고드름 여덟 개(도~높은 도)를 눌러 소리를 낸다. 고드름이 길수록 낮은 소리.
## 오르골 곡(예제 곡, 작품 보관함의 내 노래)을 고르면 고드름이 저절로 울리며 연주한다(MusicBoxPlayer 다시 씀).
## 소리 파일을 더하지 않는다. 범위 밖 음(낮은 솔 등)은 소리만 나고 빛나는 고드름은 없다.

const NOTES := ["도", "레", "미", "파", "솔", "라", "시", "높은 도"]
const COLORS := ["#e3f2fd", "#d6ecfb", "#c9e6f9", "#bde0f7", "#b0d9f5", "#a3d3f3", "#97cdf1", "#8ac6ef"]

var player: MusicBoxPlayer
var playing_name := ""
var _stopping := false


## 3.8.1: 고드름은 3D 무대(SnowStage, 눈 내리는 저녁) 위 IcicleRig로 보여 준다.
## 고드름을 누르면 나무 채가 톡 치고, 고드름이 흔들리며 환하게 빛나고 반짝이가 튄다.
## 창을 다시 그려도 무대는 떼어 두었다가 다시 붙인다(연주 중 빛이 끊기지 않게).
var stage: SnowStage
## IcicleRig 또는 같은 함수(strike·tip_of·index_at)를 가진 틀(D3 JarRig)
var rig: Node3D


func _ready() -> void:
	if title_text == "":   # D3 물항아리 연주(JarPanel)는 _init에서 제 이름을 정한다
		title_text = "고드름 실로폰"
		accent = Color("#4FC3F7")
	panel_size = Vector2(1180, 660)
	player = MusicBoxPlayer.new()
	add_child(player)
	player.step_played.connect(_on_step)
	player.finished.connect(func():
		playing_name = ""
		if is_inside_tree() and not _stopping:
			rebuild())
	super._ready()


func close() -> void:
	_stopping = true
	if player:
		player.stop()
	super.close()


func _build() -> void:
	body.add_child(UiTheme.label(_tip(), -2, "ink_soft"))
	if stage == null:
		_create_stage()
		stage.clicked.connect(_on_stage_click)
	body.add_child(stage)
	var songs := UiTheme.hbox(10)
	songs.name = "Songs"
	body.add_child(songs)
	songs.add_child(UiTheme.label("곡 연주:", 0, "ink", "bold"))
	for e in MusicBox.examples():
		var nm := String(e["name"])
		songs.add_child(UiTheme.button(nm, play_example.bind(String(e["id"])), -4) if playing_name == nm
				else UiTheme.ghost_button(nm, play_example.bind(String(e["id"])), -4))
	var mine := Studio.list("music") if Game.has_profile() else []
	if not mine.is_empty():
		var row2 := HFlowContainer.new()
		body.add_child(row2)
		row2.add_child(UiTheme.label("내 노래:", 0, "ink", "bold"))
		for e in mine:
			var t := Studio.title_of(e)
			row2.add_child(UiTheme.ghost_button(t, play_mine.bind(String(e["id"])), -4))
	var act := UiTheme.hbox(12)
	body.add_child(act)
	if playing_name != "":
		act.add_child(UiTheme.label("지금 연주: %s" % playing_name, -2, "primary", "bold"))
	act.add_child(UiTheme.spacer())
	if playing_name != "":
		act.add_child(UiTheme.ghost_button("멈추기", func(): player.stop(), 0))
	act.add_child(UiTheme.ghost_button("닫기", close, 0))


## 무대와 틀을 만든다(D3 JarPanel이 사막 무대·물항아리 틀로 바꾼다).
func _create_stage() -> void:
	stage = SnowStage.new(true)
	stage.name = "Icicles"
	stage.draggable = false
	stage.spin_mode = "none"
	stage.custom_minimum_size = Vector2(1100, 360)
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage.set_view(Vector3(0, 1.62, 0), 4.7, 0.35, 40.0)
	rig = IcicleRig.new()
	stage.pivot.add_child(rig)
	_add_lamp()


## 울릴 때 튀는 반짝이 색
func _spark_color() -> Color:
	return Color("#e8f7ff")


func rebuild() -> void:
	if stage and stage.get_parent():
		stage.get_parent().remove_child(stage)
	super.rebuild()


func _exit_tree() -> void:
	if stage and not stage.is_inside_tree() and is_instance_valid(stage):
		stage.queue_free()


## 역 등불(따뜻한 빛): 차가운 얼음 옆에 노란 빛이 돌아 더 반짝여 보인다
func _add_lamp() -> void:
	var lx := float(IcicleRig.COUNT) * IcicleRig.SPACING * 0.5 + 1.5
	var post := MeshKit.cylinder(0.06, 2.6, Color("#37474f"), Vector3(lx, 1.3, -0.6), -1.0, 8)
	stage.world.add_child(post)
	var bulb := MeshKit.sphere(0.16, Color("#ffd27a"), Vector3(lx, 2.7, -0.6), 3.0, 12)
	stage.world.add_child(bulb)
	var light := OmniLight3D.new()
	light.position = Vector3(lx - 0.6, 2.5, 0.6)
	light.light_color = Color("#ffcf8a")
	light.light_energy = 1.6
	light.omni_range = 7.0
	stage.world.add_child(light)


func _on_stage_click(p: Vector2) -> void:
	var i: int = rig.index_at(stage, p)
	if i >= 0:
		strike(i)


func _tip() -> String:
	match Game.band() if Game.has_profile() else 1:
		1: return "고드름을 눌러 보세요. 긴 고드름은 낮은 소리, 짧은 고드름은 높은 소리가 나요."
		2: return "길이가 길수록 천천히 떨려서 낮은 소리가 나요. 도부터 높은 도까지 차례로 눌러 볼까요?"
	return "소리의 높낮이는 떨림의 빠르기에 따라 달라져요. 짧은 고드름일수록 빨리 떨려 높은 소리가 나요."


## 고드름 하나를 울린다.
func strike(i: int) -> void:
	if i < 0 or i >= NOTES.size():
		return
	player.strike(String(NOTES[i]))
	_light(i)


func play_example(id: String) -> void:
	var e := MusicBox.example(id)
	if e.is_empty():
		return
	var rows: Array = MusicBox.SCALE.duplicate()
	var steps := int(e["steps"])
	var grid: Array = []
	for r in rows.size():
		var line: Array = []
		line.resize(steps)
		line.fill(false)
		grid.append(line)
	for n in e["notes"]:
		var r := rows.find(String(n[1]))
		if r >= 0 and int(n[0]) < steps:
			grid[r][int(n[0])] = true
	_start(String(e["name"]), rows, grid, steps, float(MusicBox.TEMPO.get(String(e.get("tempo", "normal")), 0.32)))


func play_mine(cid: String) -> void:
	var res := Studio.load_creation(cid)
	if not res["ok"]:
		EventBus.toast.emit("이 노래를 열 수 없어요.", "info")
		return
	var doc: Dictionary = res["data"]
	var t := String(doc.get("tempo", "normal"))
	_start(Studio.title_of(Studio.entry(cid)), Array(doc.get("rows", [])), CreationCodec.music_grid(doc), int(doc.get("steps", 8)),
			float(MusicBox.TEMPO.get(t, MusicBox.TEMPO["normal"])))


func _start(nm: String, rows: Array, grid: Array, steps: int, step_sec: float) -> void:
	player.stop()
	playing_name = nm
	rebuild()
	player.play(rows, grid, steps, step_sec)


## 고드름 하나가 울린다: 빛·흔들림·반짝이
func _light(i: int) -> void:
	if rig == null:
		return
	rig.strike(i)
	if stage and stage.is_inside_tree():
		stage.burst(rig.tip_of(i), _spark_color(), 14)


func _on_step(step: int) -> void:
	if rig == null:
		return
	for r in player.rows.size():
		if r < player.grid.size() and step < Array(player.grid[r]).size() and player.grid[r][step]:
			var i := NOTES.find(String(player.rows[r]))
			if i >= 0:
				_light(i)
