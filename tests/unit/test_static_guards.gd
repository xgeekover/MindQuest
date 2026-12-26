extends "res://tests/test_case.gd"
## 정적 안전 검사 (T-E1-16, ADR-015, CP-01). 코드 글자를 직접 읽어 금지된 사용을 찾는다.
## 주석 줄(#로 시작)은 보지 않는다.

## CP-01: 네트워크·외부 연결 API 금지(오프라인 전용, 아이 개인정보 보호).
const NETWORK_APIS := ["HTTPRequest", "HTTPClient", "StreamPeerTCP", "StreamPeerTLS", "TCPServer",
	"PacketPeerUDP", "UDPServer", "WebSocketPeer", "WebSocketMultiplayerPeer", "WebRTCPeerConnection",
	"WebRTCMultiplayerPeer", "ENetMultiplayerPeer", "ENetConnection", "MultiplayerPeer", "DTLSServer",
	"OS.shell_open", "JavaScriptBridge", "IP.resolve_hostname"]
## Domain 계층(순수 규칙)이 쓰면 안 되는 것: 장면 트리·자동 로드·파일 입출력.
const DOMAIN_BANNED := ["get_tree(", "Engine.get_singleton", "Engine.get_main_loop", "FileAccess", "DirAccess",
	"ResourceLoader", "extends Node", "extends Control", "extends Resource", "ProjectSettings"]
const AUTOLOADS := ["EventBus", "Settings", "Content", "Game", "Progression", "Learning", "Missions",
	"Achievements", "Audio", "Tts", "TownLife", "Quests", "Projects", "Studio", "Character"]


func _files(dir: String, out: Array = []) -> Array:
	var d := DirAccess.open(dir)
	if d == null:
		return out
	for sub in d.get_directories():
		_files(dir.path_join(sub), out)
	for f in d.get_files():
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	return out


## [줄 번호, 줄] 목록. 주석 줄은 뺀다.
func _code_lines(path: String) -> Array:
	var out: Array = []
	var lines := FileAccess.get_file_as_string(path).split("\n")
	for i in lines.size():
		var t := lines[i].strip_edges()
		if t.is_empty() or t.begins_with("#"):
			continue
		out.append([i + 1, lines[i]])
	return out


func test_no_network_apis() -> void:
	var hits: Array = []
	var files := _files("res://scripts")
	ok(files.size() > 50, "검사한 스크립트 %d개" % files.size())
	for f in files:
		for pair in _code_lines(f):
			# 예외 하나(3.14.0, ADR-027): 새 버전 묻기와 받기는 이 스크립트에서 HTTPRequest로만 한다.
			if f == "res://scripts/infra/update_service.gd" and (pair[1] as String).contains("HTTPRequest"):
				continue
			for api in NETWORK_APIS:
				if (pair[1] as String).contains(api):
					hits.append("%s:%d %s" % [f, pair[0], api])
	eq(hits, [], "네트워크 API 없음(CP-01)")


## 3.14.0(ADR-027): 업데이트가 말을 거는 곳은 이 저장소의 GitHub 주소뿐이고, 시험용 주소는 디버그 빌드에서만 고를 수 있다.
func test_update_talks_only_to_our_releases() -> void:
	ok(UpdateService.API_URL == "https://api.github.com/repos/xgeekover/MindQuest/releases/latest", UpdateService.API_URL)
	ok(UpdateService.DOWNLOAD_PREFIX == "https://github.com/xgeekover/MindQuest/releases/download/", UpdateService.DOWNLOAD_PREFIX)
	var src := FileAccess.get_file_as_string("res://scripts/infra/update_service.gd")
	var gate := src.find("	if OS.is_debug_build():\n		for a in OS.get_cmdline_user_args():\n			if a.begins_with(\"--update-test=\"):")
	ok(gate > 0, "시험용 주소는 is_debug_build 안에서만")
	eq(src.count("--update-test="), 2, "그 밖에는 쓰지 않음")
	ok(not src.contains("set_tls_options") and not src.contains("client_unsafe"), "TLS 인증서 확인을 끄지 않음")


func test_no_game_data_outside_game() -> void:
	var hits: Array = []
	for f in _files("res://scripts"):
		if f == "res://scripts/autoload/game.gd":
			continue
		for pair in _code_lines(f):
			if (pair[1] as String).contains("Game.data"):
				hits.append("%s:%d" % [f, pair[0]])
	eq(hits, [], "Game.data는 game.gd 밖에서 쓰지 않음(ADR-015, 상태는 슬라이스로)")


func test_no_creation_export() -> void:
	# OD-07 A: 창작물은 게임 안 보관함에만 둔다. PC로 내보내기(파일 대화상자·이미지/소리 파일 쓰기)를 하지 않는다.
	# 예외 하나(W6): 내 땅 사진 저장소는 사진을 메모리에서 JPG 바이트로 만들어 세이브 폴더 안(slot_N/photos)에만 쓴다.
	var hits: Array = []
	for f in _files("res://scripts"):
		for pair in _code_lines(f):
			if f == "res://scripts/infra/photo_store.gd" and (pair[1] as String).contains("save_jpg_to_buffer("):
				continue
			# 예외 둘(공방 M5, OD-M03 A): 완성한 공방 섬(.mqisle, 번호만 있는 형식)을 파일로 주고받는 고르기 창은 이 스크립트에만.
			if f == "res://scripts/world/maker/maker_share.gd" and (pair[1] as String).contains("FileDialog"):
				continue
			for api in ["FileDialog", "save_png", "save_jpg", "save_webp", "save_to_wav", "OS.shell_open"]:
				if (pair[1] as String).contains(api):
					hits.append("%s:%d %s" % [f, pair[0], api])
	eq(hits, [], "작품 내보내기 API 없음(OD-07 A)")


func test_domain_is_pure() -> void:
	var hits: Array = []
	var files := _files("res://scripts/domain")
	ok(files.size() >= 15, "Domain 스크립트 %d개" % files.size())
	var rx := RegEx.new()
	rx.compile("\\b(" + "|".join(PackedStringArray(AUTOLOADS)) + ")\\.")
	for f in files:
		for pair in _code_lines(f):
			var line: String = pair[1]
			for b in DOMAIN_BANNED:
				if line.contains(b):
					hits.append("%s:%d %s" % [f, pair[0], b])
			var m := rx.search(line)
			if m:
				hits.append("%s:%d 자동 로드 %s" % [f, pair[0], m.get_string(1)])
	eq(hits, [], "Domain은 트리·자동 로드·파일을 쓰지 않음")


func test_guard_catches_violations() -> void:
	# 검사 자체가 동작하는지: 일부러 어긴 글을 임시 파일로 만들어 본다.
	var dir := "user://test_guard"
	DirAccess.make_dir_recursive_absolute(dir)
	var p := dir.path_join("bad.gd")
	var fa := FileAccess.open(p, FileAccess.WRITE)
	fa.store_string("# HTTPRequest 주석은 괜찮다\nvar h := HTTPRequest.new()\nvar x = Game.data\n")
	fa.close()
	var lines := _code_lines(p)
	eq(lines.size(), 2, "주석 줄은 뺌")
	ok((lines[0][1] as String).contains("HTTPRequest"), "네트워크 사용 잡음")
	ok((lines[1][1] as String).contains("Game.data"), "Game.data 사용 잡음")
	DirAccess.remove_absolute(p)
	DirAccess.remove_absolute(dir)


## 3.1.0: .gitignore의 이름만 쓴 폴더 규칙(예: "build/")은 그 이름의 모든 폴더를 뺀다.
## 3.0.0을 올릴 때 scripts/world/build 등 소스 37개가 저장소에서 빠졌다. 소스 폴더 이름과 겹치는 규칙이 없어야 한다.
func _dirs(dir: String, out: Array = []) -> Array:
	var d := DirAccess.open(dir)
	if d == null:
		return out
	for sub in d.get_directories():
		out.append(String(sub))
		_dirs(dir.path_join(sub), out)
	return out


## 어디에 있든 빼는 것이 맞는 캐시 폴더(소스가 아님)
const EVERYWHERE_IGNORED := ["__pycache__", ".godot"]


func test_gitignore_keeps_source_dirs() -> void:
	var f := FileAccess.open("res://.gitignore", FileAccess.READ)
	if f == null:
		ok(true, ".gitignore 없음(내보낸 판)")
		return
	var names: Array = []
	for root in ["res://scripts", "res://content", "res://assets", "res://tools", "res://tests", "res://scenes"]:
		_dirs(root, names)
	ok(names.has("build"), "소스 안에 build 폴더가 있음(이 검사가 의미 있음)")
	for raw in f.get_as_text().split("\n"):
		var line := String(raw).strip_edges()
		if line == "" or line.begins_with("#") or line.begins_with("!"):
			continue
		var bare := line.trim_suffix("/")
		if line.begins_with("/") or bare.contains("/") or bare.contains("*"):
			continue
		if bare in EVERYWHERE_IGNORED:
			continue
		ok(not names.has(bare), ".gitignore 규칙 '%s'가 소스 폴더를 빼지 않음(맨 위만이면 '/%s')" % [line, line])
