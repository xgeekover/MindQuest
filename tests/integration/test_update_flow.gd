extends "res://tests/test_case.gd"
## 시작할 때 업데이트(3.14.0): 이 컴퓨터 안의 작은 HTTP 서버로 묻기 → 받기 → 확인 → 새 실행 파일 켜기까지, 그리고 바꿔 끼우기.

const DIR := "user://test_update"
var tree: SceneTree
var server: MiniServer
var svc: UpdateService
var launched: Array = []
var launch_result := 77
var _old_check := true


## 정해 둔 답만 주는 아주 작은 HTTP 서버(시험용)
class MiniServer extends Node:
	var tcp := TCPServer.new()
	var routes := {}          # 경로 → {code, body: PackedByteArray, stall: bool, head: String}
	var hits: Array = []      # 받은 요청 글
	var _open: Array = []

	func _init() -> void:
		tcp.listen(0, "127.0.0.1")

	func url(path: String) -> String:
		return "http://127.0.0.1:%d%s" % [tcp.get_local_port(), path]

	func _process(_d: float) -> void:
		while tcp.is_connection_available():
			_open.append({"s": tcp.take_connection(), "req": "", "out": PackedByteArray(), "sent": -1})
		for c in _open.duplicate():
			var s: StreamPeerTCP = c["s"]
			s.poll()
			if s.get_status() != StreamPeerTCP.STATUS_CONNECTED:
				_open.erase(c)
				continue
			if c["sent"] < 0:
				if s.get_available_bytes() > 0:
					c["req"] += s.get_utf8_string(s.get_available_bytes())
				if not String(c["req"]).contains("\r\n\r\n"):
					continue
				hits.append(c["req"])
				var r: Dictionary = routes.get(String(c["req"]).get_slice(" ", 1), {"code": 404, "body": PackedByteArray()})
				var b: PackedByteArray = r["body"]
				var head := "HTTP/1.1 %d X\r\nContent-Length: %d\r\n%sConnection: close\r\n\r\n" % [r["code"], b.size(), r.get("head", "")]
				c["out"] = head.to_utf8_buffer() + (b.slice(0, b.size() / 2) if r.get("stall", false) else b)
				c["stall"] = r.get("stall", false)
				c["sent"] = 0
			var out: PackedByteArray = c["out"]
			while c["sent"] < out.size():
				var n: Array = s.put_partial_data(out.slice(c["sent"], c["sent"] + 262144))
				if n[0] != OK or n[1] == 0:
					break
				c["sent"] += n[1]
			if c["sent"] >= out.size() and not c["stall"]:
				s.disconnect_from_host()
				_open.erase(c)


func before_all() -> void:
	tree = Engine.get_main_loop()
	_old_check = Settings.update_check


func before_each() -> void:
	Settings.update_check = true
	_wipe(DIR)
	DirAccess.make_dir_recursive_absolute(DIR + "/game")
	_put(DIR + "/game/MindQuest.exe", "예전 게임".to_utf8_buffer())
	server = MiniServer.new()
	tree.root.add_child(server)
	launched = []
	launch_result = 77
	svc = UpdateService.new()
	svc.supported = true
	svc.current_version = "3.14.0"
	svc.api_url = server.url("/latest")
	svc.download_prefix = server.url("/dl/")
	svc.work_dir = DIR + "/work"
	svc.exe_path = ProjectSettings.globalize_path(DIR + "/game/MindQuest.exe")
	svc.launcher = func(p: String, a: PackedStringArray) -> int:
		launched.append([p, a])
		return launch_result
	tree.root.add_child(svc)


func after_each() -> void:
	svc.queue_free()
	server.queue_free()
	await tree.process_frame
	await tree.process_frame
	_wipe(DIR)
	Settings.update_check = _old_check


func _wipe(dir: String) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	d.include_hidden = true
	for s in d.get_directories():
		_wipe(dir.path_join(s))
	for f in d.get_files():
		d.remove(f)
	DirAccess.remove_absolute(dir)


func _put(path: String, bytes: PackedByteArray) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()


func _text(path: String) -> String:
	return FileAccess.get_file_as_string(path)


func _exe_bytes(fill: int = 7) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(3 * 1024 * 1024)
	b.fill(fill)
	for i in range(0, b.size(), 97):
		b[i] = (i * 31 + fill) % 251   # 압축해도 1MB보다 크게
	b[0] = 0x4D
	b[1] = 0x5A
	return b


## 새 판 zip을 만들고 서버에 올린다. zip 바이트를 돌려준다.
func _publish(version: String, exe: PackedByteArray, over := {}) -> PackedByteArray:
	var p := DIR + "/make.zip"
	var z := ZIPPacker.new()
	z.open(p)
	z.compression_level = 0
	var top := "MindQuest-%s-windows-x64/" % version
	for e in [["MindQuest.exe", exe], ["RELEASE_NOTES.md", "새 글".to_utf8_buffer()], ["../밖.txt", "나쁨".to_utf8_buffer()]]:
		z.start_file(top + String(e[0]))
		z.write_file(e[1])
		z.close_file()
	z.close()
	var bytes := FileAccess.get_file_as_bytes(p)
	var asset := {"name": UpdateRules.zip_name(version), "size": bytes.size(), "digest": "sha256:" + FileAccess.get_sha256(p),
		"browser_download_url": server.url("/dl/" + UpdateRules.zip_name(version))}
	asset.merge(over, true)
	server.routes["/latest"] = {"code": 200, "body": JSON.stringify({"tag_name": "v" + version, "draft": false, "prerelease": false,
		"body": "## 새로워진 것\n- **이것:** 저것", "assets": [asset]}).to_utf8_buffer()}
	server.routes["/dl/" + UpdateRules.zip_name(version)] = {"code": 200, "body": bytes}
	return bytes


func _until(states: Array, seconds: float = 20.0) -> void:
	var end := Time.get_ticks_msec() + int(seconds * 1000)
	while not svc.state in states and Time.get_ticks_msec() < end:
		await tree.process_frame
	ok(svc.state in states, "상태 %s 기대 %s" % [svc.state, states])


func test_01_ask_then_update_launches_new_exe() -> void:
	var exe := _exe_bytes()
	_publish("3.15.0", exe)
	var got := []
	svc.found.connect(func(): got.append("found"))
	svc.restarting.connect(func(): got.append("restarting"))
	svc.check_once()
	await _until(["available"])
	eq(svc.info["version"], "3.15.0")
	eq(svc.info["notes"], "• 이것: 저것")
	eq(server.hits.size(), 1)
	var asked := String(server.hits[0]).to_lower()
	ok(asked.contains("user-agent: mindquest-updater"), "게임 이름만 보냄")
	ok(not asked.contains("cookie") and not asked.contains("3.14"), "그 밖의 것은 보내지 않음: " + asked)
	eq(launched, [], "고르기 전에는 아무것도 켜지 않음")
	svc.start()
	eq(svc.state, "downloading")
	await _until(["done", "failed"])
	eq(got, ["found", "restarting"])
	eq(launched.size(), 1)
	eq(launched[0][0], ProjectSettings.globalize_path(DIR + "/work/MindQuest.exe"))
	eq(Array(launched[0][1]), ["--", "--apply-update=" + svc.exe_path])
	eq(FileAccess.get_file_as_bytes(DIR + "/work/MindQuest.exe"), exe, "받은 실행 파일 그대로")
	eq(_text(DIR + "/work/RELEASE_NOTES.md"), "새 글")
	ok(not FileAccess.file_exists(DIR + "/밖.txt") and not FileAccess.file_exists(DIR + "/work/밖.txt"), "정해 둔 이름만 꺼냄")
	eq(_text(svc.exe_path), "예전 게임", "바꿔 끼우기는 새 실행 파일이 한다")
	svc.check_once()
	eq(server.hits.size(), 2, "한 번만 물음(묻기 1 + 받기 1)")


func test_02_quiet_when_nothing_new_or_offline() -> void:
	_publish("3.14.0", _exe_bytes())
	svc.check_once()
	await _until(["idle"])
	eq(svc.info, {}, "같은 버전")
	for r in [{"code": 404, "body": PackedByteArray()}, {"code": 403, "body": "{}".to_utf8_buffer()},
			{"code": 200, "body": "이건 JSON이 아님{".to_utf8_buffer()}, {"code": 200, "body": "[]".to_utf8_buffer()}]:
		server.routes["/latest"] = r
		svc._asked = false
		svc.check_once()
		await _until(["idle"])
		eq(svc.info, {})
	svc.api_url = "http://127.0.0.1:1/latest"   # 닫힌 자리 = 인터넷 없음
	svc._asked = false
	svc.check_once()
	await _until(["idle"])
	# 설정에서 끄거나 Windows 판이 아니면 묻지 않는다
	var before := server.hits.size()
	svc.api_url = server.url("/latest")
	svc._asked = false
	Settings.update_check = false
	svc.check_once()
	Settings.update_check = true
	svc.supported = false
	svc.check_once()
	for i in 20:
		await tree.process_frame
	eq(server.hits.size(), before, "요청 없음")


func test_03_bad_download_is_thrown_away() -> void:
	# 내용이 바뀐 파일(크기는 같음)
	var bytes := _publish("3.15.0", _exe_bytes())
	svc.check_once()
	await _until(["available"])
	var bad := bytes.duplicate()
	bad[bad.size() / 2] = bad[bad.size() / 2] ^ 0xFF
	var path := "/dl/" + UpdateRules.zip_name("3.15.0")
	for r in [[bad, "verify"], [bytes.slice(0, bytes.size() - 5), "verify"], [PackedByteArray(), "verify"]]:
		server.routes[path] = {"code": 200, "body": r[0]}
		svc.start()
		await _until(["failed", "done"])
		eq(svc.fail_reason, r[1])
		ok(not FileAccess.file_exists(DIR + "/work/download.zip") and not FileAccess.file_exists(DIR + "/work/MindQuest.exe"), "지움")
	server.routes[path] = {"code": 500, "body": PackedByteArray()}
	svc.start()
	await _until(["failed", "done"])
	eq(svc.fail_reason, "network")
	# 약속보다 큰 파일은 다 받기 전에 끊는다
	server.routes[path] = {"code": 200, "body": bytes + bytes}
	svc.start()
	await _until(["failed", "done"])
	eq(svc.fail_reason, "network")
	# 크기까지 같은 멀쩡한 다른 zip(누가 바꿔치기한 파일)도 해시가 다르면 버린다
	var want := svc.info.duplicate()
	var other := _publish("3.15.0", _exe_bytes(9))
	eq(other.size(), bytes.size(), "크기가 같은 다른 zip")
	eq(svc.info, want)
	svc.start()
	await _until(["failed", "done"])
	eq(svc.fail_reason, "verify")
	eq(launched, [], "한 번도 켜지 않음")
	eq(_text(svc.exe_path), "예전 게임")
	# 다시 해 보기는 된다
	server.routes[path] = {"code": 200, "body": bytes}
	svc.start()
	await _until(["failed", "done"])
	eq(svc.state, "done")


func test_04_zip_without_real_exe_is_rejected() -> void:
	var junk := _exe_bytes()
	junk[0] = 0
	_publish("3.15.0", junk)
	svc.check_once()
	await _until(["available"])
	svc.start()
	await _until(["failed", "done"])
	eq(svc.fail_reason, "verify")
	eq(launched, [])


func test_05_cancel_stall_folder_and_launch_failure() -> void:
	var bytes := _publish("3.15.0", _exe_bytes())
	var path := "/dl/" + UpdateRules.zip_name("3.15.0")
	svc.check_once()
	await _until(["available"])
	server.routes[path] = {"code": 200, "body": bytes, "stall": true}
	svc.start()
	for i in 600:
		if svc.ratio > 0.2:
			break
		await tree.process_frame
	ok(svc.ratio > 0.2 and svc.ratio < 0.9, "받는 만큼 막대가 참 %.2f" % svc.ratio)
	svc.cancel()
	eq(svc.state, "available")
	ok(not FileAccess.file_exists(DIR + "/work/download.zip"), "그만두면 지움")
	svc.stall_seconds = 0.3
	svc.start()
	await _until(["failed"])
	eq(svc.fail_reason, "network", "멎은 연결은 스스로 그만둠")
	svc.stall_seconds = UpdateService.STALL_SECONDS
	# 자리가 모자람
	var size: int = svc.info["size"]
	svc.info["size"] = 1 << 50
	svc.start()
	await _until(["failed", "done"])
	eq(svc.fail_reason, "space")
	svc.info["size"] = size
	# 새 실행 파일이 켜지지 않으면 그대로
	server.routes[path] = {"code": 200, "body": bytes}
	launch_result = -1
	svc.start()
	await _until(["failed", "done"])
	eq(svc.fail_reason, "launch")
	# 쓸 수 없는 폴더
	svc.exe_path = "/없는/폴더/MindQuest.exe"
	svc.start()
	await _until(["failed", "done"])
	eq(svc.fail_reason, "folder")
	ok(svc.fail_text().contains("어른"), "어른에게 부탁하라고 알려 줌")


## 화면·실행 없이 바꿔 끼우기만 시험할 노드(트리에는 있어야 기다릴 수 있다)
class QuietApply extends UpdateApply:
	func _run() -> void:
		pass


func _setup(a: UpdateApply) -> void:
	tree.root.add_child(a)
	a.wait = 0.01
	a.launcher = func(p: String, args: PackedStringArray) -> int:
		launched.append([p, args[1], _text(p)])
		return launch_result


func _game() -> String:
	return ProjectSettings.globalize_path(DIR + "/game/MindQuest.exe")


func test_06_swap_replaces() -> void:
	var a := QuietApply.new()
	_setup(a)
	var game := _game()
	var fresh := ProjectSettings.globalize_path(DIR + "/새 판.exe")
	_put(fresh, "새 게임".to_utf8_buffer())
	eq(await a.apply(fresh, game), "")
	eq(_text(game), "새 게임")
	eq(launched, [[game, "--updated", "새 게임"]], "새 게임을 켬")
	eq(_text(game + UpdateApply.OLD), "예전 게임", "예전 것은 잠시 남겨 둠")
	ok(not FileAccess.file_exists(game + UpdateApply.NEW))
	# 두 번째 업데이트: 지난번에 남은 것이 있어도 된다
	_put(fresh, "더 새 게임".to_utf8_buffer())
	ok(await a.swap(fresh, game))
	eq(_text(game), "더 새 게임")
	eq(_text(game + UpdateApply.OLD), "새 게임")
	# 없는 게임, 자기 자신
	ok(not await a.swap(fresh, game + "없음"), "없는 자리에는 만들지 않음")
	ok(not await a.swap(game, game), "자기 자신")
	eq(_text(game), "더 새 게임")
	# 안내 글은 있던 것만
	_put(DIR + "/game/RELEASE_NOTES.md", "옛 글".to_utf8_buffer())
	DirAccess.make_dir_recursive_absolute(DIR + "/work")
	for f in ["RELEASE_NOTES.md", "INSTALL_GUIDE.md"]:
		_put(DIR + "/work/" + f, "새 글".to_utf8_buffer())
	UpdateApply.copy_docs(DIR + "/work", DIR + "/game")
	eq(_text(DIR + "/game/RELEASE_NOTES.md"), "새 글")
	ok(not FileAccess.file_exists(DIR + "/game/INSTALL_GUIDE.md"), "없던 글은 만들지 않음")
	# 치우기
	svc.clean_leftovers()
	ok(not FileAccess.file_exists(game + UpdateApply.OLD) and not FileAccess.file_exists(DIR + "/work/RELEASE_NOTES.md"), "남은 것 치움")
	eq(_text(game), "더 새 게임", "게임은 그대로")
	a.queue_free()


func test_09_failed_swap_always_leaves_a_game() -> void:
	var a := QuietApply.new()
	_setup(a)
	var game := _game()
	var fresh := ProjectSettings.globalize_path(DIR + "/새 판.exe")
	_put(fresh, "새 게임".to_utf8_buffer())
	var move: Callable = a.mover
	# 새 파일을 제자리로 못 옮김(백신이 잡고 있음) → 예전 게임으로 되돌리고 다시 켬
	a.mover = func(from: String, to: String) -> bool: return false if from.ends_with(UpdateApply.NEW) else move.call(from, to)
	eq(await a.apply(fresh, game), "")
	eq(launched, [[game, "--update-failed", "예전 게임"]])
	ok(not FileAccess.file_exists(game + UpdateApply.NEW) and not FileAccess.file_exists(game + UpdateApply.OLD), "남긴 것 없음")
	# 되돌리는 옮기기까지 안 됨 → 복사로 되돌림
	a.mover = func(from: String, to: String) -> bool: return move.call(from, to) if from == game else false
	launched = []
	eq(await a.apply(fresh, game), "")
	eq(launched, [[game, "--update-failed", "예전 게임"]])
	DirAccess.remove_absolute(game + UpdateApply.OLD)
	# 아무것도 안 됨 → 예전 파일을 지우지 않고 무엇을 하면 되는지 알려 줌
	var copy: Callable = a.copier
	a.copier = func(from: String, to: String) -> bool: return false if from.ends_with(UpdateApply.OLD) else copy.call(from, to)
	launched = []
	var text: String = await a.apply(fresh, game)
	ok(text.contains("MindQuest.exe.mq-old") and text.contains("어른"), text)
	eq(_text(game + UpdateApply.OLD), "예전 게임")
	eq(launched, [])
	move.call(game + UpdateApply.OLD, game)
	# 되돌리는 복사가 쓰다 말았음(디스크가 참) → 깨진 파일을 켜지 않는다
	a.copier = func(from: String, to: String) -> bool:
		if not from.ends_with(UpdateApply.OLD):
			return copy.call(from, to)
		_put(to, "예전".to_utf8_buffer())
		return false
	launched = []
	text = await a.apply(fresh, game)
	ok(text.contains("MindQuest.exe.mq-old"), text)
	ok(not FileAccess.file_exists(game), "쓰다 만 실행 파일은 치움")
	eq(launched, [])
	move.call(game + UpdateApply.OLD, game)
	# 다른 창에 게임이 켜져 있음 → 바꾸지 않음
	a.mover = move
	a.copier = copy
	a.idle = func(_p: String) -> bool: return false
	eq(await a.apply(fresh, game), "")
	eq(launched, [[game, "--update-failed", "예전 게임"]])
	ok(not FileAccess.file_exists(game + UpdateApply.OLD) and not FileAccess.file_exists(game + UpdateApply.NEW), "손대지 않음")
	a.idle = func(_p: String) -> bool: return true
	launched = []
	# 복사가 깨짐 → 건드리지 않음
	a.mover = move
	a.copier = func(from: String, to: String) -> bool:
		copy.call(from, to)
		return false
	eq(await a.apply(fresh, game), "")
	eq(launched, [[game, "--update-failed", "예전 게임"]])
	# 새 게임이 켜지지 않음 → 예전 게임으로
	a.copier = copy
	launched = []
	a.launcher = func(p: String, args: PackedStringArray) -> int:
		launched.append([p, args[1], _text(p)])
		return -1 if args[1] == "--updated" else 5
	eq(await a.apply(fresh, game), "")
	eq(launched, [[game, "--updated", "새 게임"], [game, "--update-failed", "예전 게임"]])
	a.queue_free()


func test_10_apply_only_what_we_started() -> void:
	DirAccess.make_dir_recursive_absolute(DIR + "/work")
	var me := ProjectSettings.globalize_path(DIR + "/work/MindQuest.exe")
	var game := _game()
	_put(game, "MZ 게임".to_utf8_buffer())
	ok(UpdateApply.allowed(me, game, DIR + "/work"))
	ok(not UpdateApply.allowed(game, game, DIR + "/work"), "받은 자리에서 켠 것이 아님")
	ok(not UpdateApply.allowed(me, me, DIR + "/work"), "자기 자신")
	ok(not UpdateApply.allowed(me, "game/MindQuest.exe", DIR + "/work"), "절대 경로가 아님")
	var save := ProjectSettings.globalize_path(DIR + "/game/slot_1.json")
	_put(save, "MZ{}".to_utf8_buffer())
	ok(not UpdateApply.allowed(me, save, DIR + "/work"), "실행 파일이 아님")
	_put(game, "그냥 글".to_utf8_buffer())
	ok(not UpdateApply.allowed(me, game, DIR + "/work"), "Windows 실행 파일 내용이 아님")
	ok(not UpdateApply.allowed(me, game + "x.exe", DIR + "/work"), "없는 파일")
	# 실제로 켜지는 차례대로: 막히면 글만 남기고, 되면 바꾸는 동안 창 닫기를 미루고 끝낸다
	_put(me, "MZ 새 게임".to_utf8_buffer())
	for dst in [save, game]:
		if dst == game:
			_put(game, "MZ 게임".to_utf8_buffer())
		var a := UpdateApply.new(dst)
		a.me = me
		a.work_dir = DIR + "/work"
		a.wait = 0.01
		var held := []
		a.launcher = func(p: String, args: PackedStringArray) -> int:
			launched.append([p, args[1], _text(p)])
			held.append(Game.hold_close)
			return 1
		var codes := []
		a.finish = func(c: int) -> void: codes.append(c)
		tree.root.add_child(a)
		for i in 60:
			await tree.process_frame
		eq(Game.hold_close, false)
		if dst == save:
			eq(a._label.text, UpdateApply.REOPEN)
			eq([launched, codes, _text(save)], [[], [], "MZ{}"])
		else:
			eq([launched, held, codes], [[[game, "--updated", "MZ 새 게임"]], [true], [0]])
		a.queue_free()
	# 바꾸는 동안에는 창 닫기를 미룬다
	Game.hold_close = true
	Game.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	eq(Game._quitting, false)
	Game.hold_close = false


func test_07_window_on_title_only() -> void:
	_publish("3.15.0", _exe_bytes())
	var old_repo = Game.repository
	Game.repository = JsonFileRepository.new("user://test_update_saves")
	var main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await tree.process_frame
	eq(main.updates.supported, false, "시험·편집기에서는 스스로 묻지 않음")
	main.show_title()
	ok(main.current_screen.find_child("UpdateButton", true, false) == null, "새 버전이 없으면 단추 없음")
	ok(main.updates.found.is_connected(main._on_update_found) and main.updates.restarting.is_connected(Game.request_quit), "알림과 끝내기를 이어 둠")
	# 이 시험의 서버를 쓰는 서비스로 바꿔 단다
	main.updates.queue_free()
	tree.root.remove_child(svc)
	main.add_child(svc)
	main.updates = svc
	svc.found.connect(main._on_update_found)
	_put(svc.exe_path + UpdateApply.OLD, "지난 것".to_utf8_buffer())
	var settings = main.open_modal(SettingsPanel.new())
	main._after_title(PackedStringArray(["--updated"]))
	ok(not FileAccess.file_exists(svc.exe_path + UpdateApply.OLD), "켜지면 지난 것을 치움")
	await _until(["available"])
	await tree.process_frame
	eq(main.top_modal(), settings, "다른 창을 보고 있으면 끼어들지 않음")
	settings.close()
	await tree.process_frame
	await tree.process_frame
	svc._asked = false
	svc.info = {}
	main._after_title(PackedStringArray(["--update-failed"]))
	await _until(["available"])
	await tree.process_frame
	eq(main.top_modal(), null, "방금 실패했으면 창을 또 띄우지 않음")
	main._update_quiet = false
	server.hits.clear()
	svc._asked = false
	svc.info = {}
	main._after_title(PackedStringArray())
	await _until(["available"])
	await tree.process_frame
	var p = main.top_modal()
	ok(p is UpdatePanel, "처음 화면에서 창이 열림")
	ok(main.current_screen.find_child("UpdateButton", true, false) != null, "처음 화면에 단추")
	var texts := []
	for b in p.find_children("*", "Button", true, false):
		texts.append((b as Button).text)
	ok(texts.has("업데이트하기") and texts.has("나중에"), str(texts))
	p.request_close()
	await tree.process_frame
	await tree.process_frame
	eq(main.top_modal(), null, "나중에")
	eq(server.hits.size(), 1, "나중에를 고르면 받지 않음")
	main.current_screen.update_pressed.emit()
	p = main.top_modal()
	ok(p is UpdatePanel, "단추로 다시 열기")
	svc.start()
	await _until(["done", "failed"])
	eq(svc.state, "done")
	p.request_close()
	ok(not p.is_queued_for_deletion(), "바꾸는 중에는 닫히지 않음")
	p.close()
	# 놀이 중에는 끼어들지 않는다
	Game.repository.delete_slot(1)
	Game.new_profile(1, "새판", 1, {})
	main.enter_town()
	main.close_all_modals()
	main._on_update_found()
	main.open_update()
	ok(not main.top_modal() is UpdatePanel, "마을에서는 안 뜸")
	main.show_title()
	main.remove_child(svc)
	tree.root.add_child(svc)
	main.queue_free()
	await tree.process_frame
	Game.repository.delete_slot(1)
	Game.repository = old_repo


func test_08_setting_is_saved() -> void:
	var old := Settings.config_path
	Settings.config_path = "user://test_update_settings.cfg"
	Settings.update_check = false
	Settings.save_settings()
	Settings.update_check = true
	Settings.load_settings()
	eq(Settings.update_check, false)
	DirAccess.remove_absolute(Settings.config_path)
	Settings.config_path = old
	eq(UpdateApply.target_from(PackedStringArray(["--x", "--apply-update=C:/게임 폴더/MindQuest.exe"])), "C:/게임 폴더/MindQuest.exe")
	eq(UpdateApply.target_from(PackedStringArray(["--updated"])), "")
