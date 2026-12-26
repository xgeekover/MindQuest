class_name UpdateService
extends Node
## 시작할 때 업데이트(3.14.0, ADR-027, Joon 2026-12-26 "최신 release가 나오면, 첫 시작 시 업데이트 선택해서 진행").
## - 이 게임에서 인터넷을 쓰는 곳은 이 파일뿐이다(CP-01의 좁은 예외, tests/unit/test_static_guards.gd가 지킨다).
## - 하는 일은 둘: ① 처음 화면에서 한 번, GitHub에 새 Release가 있는지 묻는다. ② 고른 때에만 그 zip을 받는다.
##   닉네임·기록 같은 것은 보내지 않는다(요청에는 게임 이름만 적는다).
## - 받은 zip은 크기와 SHA-256이 GitHub가 알려 준 값과 같을 때만 연다. 다르면 지우고 그만둔다.
## - 바꿔 끼우기는 새 실행 파일이 직접 한다(UpdateApply). 새 파일이 켜지지 않으면 지금 게임은 그대로 남는다.

signal found                        # 새 버전이 있다(info)
signal changed                      # state·ratio가 바뀌었다
signal restarting                   # 새 실행 파일을 켰다. 이제 이 게임을 끝낸다

const API_URL := "https://api.github.com/repos/xgeekover/MindQuest/releases/latest"
const DOWNLOAD_PREFIX := "https://github.com/xgeekover/MindQuest/releases/download/"
const WORK_DIR := "user://update"
const CHECK_TIMEOUT := 8.0
const STALL_SECONDS := 30.0        # 이만큼 한 바이트도 안 오면 연결이 멎은 것으로 본다
const MAX_ANSWER := 1024 * 1024
## 새 실행 파일 옆에 함께 바꿀 글 파일(이미 있을 때만 바꾼다)
const DOC_FILES := ["RELEASE_NOTES.md", "INSTALL_GUIDE.md", "THIRD_PARTY_NOTICES.md", "SHA256SUMS.txt"]
const FAIL_TEXTS := {
	"network": "인터넷에서 받지 못했어요. 연결을 확인하고 다시 해 보세요.",
	"verify": "받은 파일이 올바르지 않아서 쓰지 않았어요. 잠시 뒤 다시 해 보세요.",
	"space": "저장 공간이 모자라요. 자리를 비운 뒤 다시 해 보세요.",
	"folder": "게임이 있는 폴더에 새 파일을 쓸 수 없어요. 어른에게 새 버전을 직접 받아 달라고 부탁해 주세요.",
	"launch": "새 버전을 켜지 못했어요. 지금 버전은 그대로 쓸 수 있어요.",
}

var api_url := API_URL
var download_prefix := DOWNLOAD_PREFIX
var exe_path := OS.get_executable_path()
var work_dir := WORK_DIR
var stall_seconds := STALL_SECONDS
var current_version := String(ProjectSettings.get_setting("application/config/version", "0"))
## 내보낸 Windows 판에서만 동작한다(편집기·시험·Linux 점검 빌드는 묻지 않는다).
var supported := OS.has_feature("windows") and OS.has_feature("template")
## 실행 파일을 켜는 함수(시험에서 바꾼다): (경로, 인자) → 프로세스 번호(실패 -1)
var launcher := func(path: String, args: PackedStringArray) -> int: return OS.create_process(path, args)

## idle · checking · available · downloading · preparing · failed · done
var state := "idle"
var info := {}
var ratio := 0.0
var fail_reason := ""
var _asked := false
var _http: HTTPRequest
var _job := 0                       # 그만두면 늘어난다(기다리던 앞 작업은 결과를 버린다)
var _last_bytes := 0
var _stall := 0.0
var _thread: Thread


func _init() -> void:
	name = "UpdateService"
	# 시험용 서버는 디버그 빌드에서만 고를 수 있다(배포 빌드는 주소가 고정).
	if OS.is_debug_build():
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--update-test="):
				api_url = a.trim_prefix("--update-test=")
				download_prefix = api_url.get_base_dir() + "/"
				supported = true


func _exit_tree() -> void:
	_job += 1
	if _thread:
		_thread.wait_to_finish()
		_thread = null


func fail_text() -> String:
	return String(FAIL_TEXTS.get(fail_reason, FAIL_TEXTS["network"]))


func busy() -> bool:
	return state in ["downloading", "preparing", "done"]


func _set_state(s: String) -> void:
	state = s
	changed.emit()


# ------------------------------------------------------------------ 새 버전 묻기

## 실행마다 한 번만 묻는다. 인터넷이 없거나 답이 이상하면 조용히 넘어간다.
func check_once() -> void:
	if _asked or not supported or not Settings.update_check:
		return
	_asked = true
	_set_state("checking")
	var http := _new_http()
	http.timeout = CHECK_TIMEOUT
	http.body_size_limit = MAX_ANSWER
	var answer := []
	if http.request(api_url, _headers()) == OK:
		answer = await http.request_completed
	http.queue_free()
	if answer.size() == 4 and answer[0] == HTTPRequest.RESULT_SUCCESS and answer[1] == 200:
		var json := JSON.new()
		if json.parse((answer[3] as PackedByteArray).get_string_from_utf8()) == OK:
			info = UpdateRules.pick(json.data, current_version, download_prefix)
	_set_state("idle" if info.is_empty() else "available")
	if not info.is_empty():
		found.emit()


func _headers() -> PackedStringArray:
	return PackedStringArray(["User-Agent: MindQuest-Updater", "Accept: application/vnd.github+json"])


## use_threads는 켜지 않는다: 연결이 멎었을 때 그만두면 읽기를 기다리는 스레드 때문에 게임이 멈춘다.
func _new_http() -> HTTPRequest:
	var h := HTTPRequest.new()
	add_child(h)
	return h


# ------------------------------------------------------------------ 받기

func start() -> void:
	if info.is_empty() or busy():
		return
	_job += 1
	var job := _job
	ratio = 0.0
	fail_reason = ""
	_set_state("downloading")
	if not _folder_writable(exe_path.get_base_dir()):
		return _fail("folder")
	clear_work()
	DirAccess.make_dir_recursive_absolute(work_dir)
	var need := int(info["size"]) * 6   # zip + 푼 실행 파일(약 2.2배) + 게임 폴더에 놓을 사본(약 2.2배)과 여유
	for d in [ProjectSettings.globalize_path(work_dir), exe_path.get_base_dir()]:
		var da := DirAccess.open(d)
		if da and da.get_space_left() > 0 and da.get_space_left() < need:
			return _fail("space")
	var zip := work_dir.path_join("download.zip")
	_http = _new_http()
	_http.download_file = zip
	_http.download_chunk_size = 1024 * 1024   # 한 프레임에 이만큼까지
	_http.body_size_limit = int(info["size"])
	_last_bytes = 0
	_stall = 0.0
	var answer := []
	if _http.request(String(info["url"]), PackedStringArray(["User-Agent: MindQuest-Updater"])) == OK:
		answer = await _http.request_completed
	if job != _job:
		return   # 그만두었다
	_drop_http()
	if answer.size() == 4 and answer[0] in [HTTPRequest.RESULT_DOWNLOAD_FILE_CANT_OPEN, HTTPRequest.RESULT_DOWNLOAD_FILE_WRITE_ERROR]:
		return _fail("space")
	if answer.size() != 4 or answer[0] != HTTPRequest.RESULT_SUCCESS or answer[1] != 200:
		return _fail("network")
	ratio = 1.0
	_set_state("preparing")
	# 해시와 압축 풀기는 몇 초 걸려서 따로 돌린다(화면이 멈추지 않게).
	_thread = Thread.new()
	_thread.start(unpack.bind(zip, info.duplicate(), work_dir))


## 확인과 압축 풀기가 끝나면 새 실행 파일을 켠다.
func _unpacked() -> void:
	var exe := String(_thread.wait_to_finish())
	_thread = null
	if exe == "":
		return _fail("verify")
	if int(launcher.call(ProjectSettings.globalize_path(exe), PackedStringArray(["--", UpdateApply.ARG + exe_path]))) <= 0:
		return _fail("launch")
	_set_state("done")
	restarting.emit()


## 받는 중이면 그만둔다(준비가 시작된 뒤에는 끝까지 간다).
func cancel() -> void:
	if state != "downloading":
		return
	_job += 1
	_drop_http()
	clear_work()
	_set_state("available")


func _process(delta: float) -> void:
	if _thread and not _thread.is_alive():
		_unpacked()
		return
	if state != "downloading" or _http == null:
		return
	var got := _http.get_downloaded_bytes()
	if got != _last_bytes:
		_last_bytes = got
		_stall = 0.0
		ratio = clampf(float(got) / float(info["size"]), 0.0, 1.0)
		changed.emit()
		return
	_stall += delta
	if _stall >= stall_seconds:
		_job += 1
		_fail("network")


func _drop_http() -> void:
	if _http:
		_http.cancel_request()
		_http.queue_free()
		_http = null


func _fail(reason: String) -> void:
	_drop_http()
	clear_work()
	fail_reason = reason
	_set_state("failed")


## zip을 확인하고 새 실행 파일을 꺼낸다. 돌려줌: 새 실행 파일 경로, 문제가 있으면 "".
## 이름을 정해 둔 파일만 정해 둔 자리에 쓴다(zip 안의 경로는 쓰지 않는다).
static func unpack(zip: String, want: Dictionary, dir: String) -> String:
	if not FileAccess.file_exists(zip) or FileAccess.get_size(zip) != int(want["size"]) or FileAccess.get_sha256(zip) != String(want["sha256"]):
		return ""
	var z := ZIPReader.new()
	if z.open(zip) != OK:
		return ""
	var top := UpdateRules.zip_name(String(want["version"])).trim_suffix(".zip") + "/"
	var exe := z.read_file(top + UpdateRules.EXE_NAME)
	if exe.size() < UpdateRules.MIN_SIZE or exe[0] != 0x4D or exe[1] != 0x5A:   # "MZ"
		z.close()
		return ""
	var out := dir.path_join(UpdateRules.EXE_NAME)
	var wrote := _write(out, exe)
	for f in DOC_FILES:
		if z.file_exists(top + f):
			_write(dir.path_join(f), z.read_file(top + f))
	z.close()
	return out if wrote else ""


static func _write(path: String, bytes: PackedByteArray) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	var good := f.store_buffer(bytes)
	f.close()
	return good and FileAccess.get_size(path) == bytes.size()


static func _folder_writable(dir: String) -> bool:
	var p := dir.path_join(".mindquest-write-test")
	var f := FileAccess.open(p, FileAccess.WRITE)
	if f == null:
		return false
	f.close()
	DirAccess.remove_absolute(p)
	return true


# ------------------------------------------------------------------ 치우기

## 받아 둔 파일을 지운다(우리가 이름을 정한 것만).
func clear_work() -> void:
	for f in ["download.zip", UpdateRules.EXE_NAME] + DOC_FILES:
		var p := work_dir.path_join(f)
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


## 지난 업데이트가 남긴 것을 치운다. 게임이 잘 켜진 뒤에 부른다. 아직 쓰는 중이라 못 지우면 다음에 켤 때 지운다.
func clean_leftovers() -> void:
	if not supported or busy():
		return
	clear_work()
	for tail in [UpdateApply.OLD, UpdateApply.NEW]:
		if FileAccess.file_exists(exe_path + tail):
			DirAccess.remove_absolute(exe_path + tail)
