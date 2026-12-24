extends SceneTree
## 헤드리스 테스트 러너.
## godot --headless --path . -s res://tests/run_tests.gd [-- 필터]
## 결과를 user://test_report.txt 와 stdout에 남기고 실패 시 종료 코드 1.

const DIRS := ["res://tests/unit", "res://tests/integration"]


## 테스트 중 발생한 엔진·스크립트 오류를 실패로 집계한다(Godot 4.5+ Logger).
class ErrorCatcher extends Logger:
	var errors: Array = []
	var mutex := Mutex.new()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _script_backtraces: Array) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		mutex.lock()
		errors.append("%s (%s:%d %s)" % [rationale if rationale != "" else code, file.get_file(), line, function])
		mutex.unlock()

	func _log_message(_message: String, _error: bool) -> void:
		pass

	func take() -> Array:
		mutex.lock()
		var out := errors.duplicate()
		errors.clear()
		mutex.unlock()
		return out


var catcher := ErrorCatcher.new()
## 3.12.4: 시험은 이 PC에 저장된 설정(글자 크기·고대비·키 등)을 쓰지 않는다. 시작할 때 기본값으로, 끝나면 원래 값으로.
const TEST_SETTINGS_PATH := "user://test_run_settings.cfg"
var _saved_settings := {}


func _isolate_settings() -> void:
	var st := root.get_node_or_null("Settings")
	if st == null:
		return
	var fresh: Object = st.get_script().new()
	for p in st.get_property_list():
		if int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE == 0:
			continue
		var n := String(p["name"])
		_saved_settings[n] = st.get(n)
		if n != "config_path":
			var v = fresh.get(n)
			st.set(n, v.duplicate(true) if v is Dictionary or v is Array else v)
	fresh.free()
	st.config_path = TEST_SETTINGS_PATH
	st.apply_keys()
	st.apply_quality()


func _restore_settings() -> void:
	var st := root.get_node_or_null("Settings")
	if st == null or _saved_settings.is_empty():
		return
	for n in _saved_settings.keys():
		st.set(n, _saved_settings[n])
	st.apply_keys()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS_PATH))


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	OS.add_logger(catcher)
	await process_frame
	await process_frame
	_isolate_settings()
	var filter := ""
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		filter = args[0]
	var total_checks := 0
	var total_tests := 0
	var all_fail: Array = []
	var lines: Array = []
	for dir in DIRS:
		var files: Array = []
		var da := DirAccess.open(dir)
		if da == null:
			continue
		for f in da.get_files():
			if f.begins_with("test_") and f.ends_with(".gd"):
				files.append(f)
		files.sort()
		for f in files:
			var path: String = dir + "/" + f
			if filter != "" and not path.contains(filter):
				continue
			var script: GDScript = load(path)
			if script == null or not script.can_instantiate():
				all_fail.append("%s: 스크립트 로드 실패" % path)
				continue
			var inst = script.new()
			if inst.has_method("before_all"):
				await inst.before_all()
			var n := 0
			for m in inst.get_method_list():
				var name: String = m["name"]
				if not name.begins_with("test_"):
					continue
				n += 1
				inst._set_current("%s::%s" % [f, name])
				if inst.has_method("before_each"):
					await inst.before_each()
				catcher.take()
				await inst.call(name)
				for e in catcher.take():
					inst.fail("엔진 오류: " + String(e))
				if inst.has_method("after_each"):
					await inst.after_each()
			if inst.has_method("after_all"):
				await inst.after_all()
			total_tests += n
			total_checks += inst.checks
			var status := "PASS" if inst.failures.is_empty() else "FAIL"
			lines.append("%s %s (%d tests, %d checks)" % [status, f, n, inst.checks])
			all_fail.append_array(inst.failures)
	for l in lines:
		print(l)
	for e in all_fail:
		print("  ✗ ", e)
	var summary := "총 %d 테스트 · %d 검사 · 실패 %d" % [total_tests, total_checks, all_fail.size()]
	print(summary)
	_restore_settings()
	var fa := FileAccess.open("user://test_report.txt", FileAccess.WRITE)
	if fa:
		fa.store_string("\n".join(lines) + "\n" + "\n".join(all_fail) + "\n" + summary + "\n")
	# queue_free 된 노드·트윈이 정리되도록 몇 프레임 돌린 뒤 종료(종료 시 누수 경고 방지).
	for i in 5:
		await process_frame
	var audio := root.get_node_or_null("Audio")
	if audio and audio.has_method("shutdown"):
		audio.shutdown()
	# 오디오 믹스 스레드가 멈춘 재생 객체를 놓을 시간을 준다(실시간 기준).
	await create_timer(0.3).timeout
	for i in 2:
		await process_frame
	quit(0 if all_fail.is_empty() else 1)
