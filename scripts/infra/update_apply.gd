class_name UpdateApply
extends Node
## 바꿔 끼우기(3.14.0, ADR-027). 새 실행 파일이 받은 자리(user://update)에서 `-- --apply-update=<게임 실행 파일>`로 켜졌을 때만 쓴다.
## 1. 자기 자신을 게임 폴더에 "이름.mq-new"로 복사하고 똑같은지 본다.
## 2. 게임이 모두 꺼질 때까지 기다린 뒤, 지금 게임을 "이름.mq-old"로 옮기고 새 파일을 그 이름으로 옮긴다.
##    두 번째가 안 되면 예전 파일을 되돌린다. 게임 실행 파일이 없는 채로 끝나지 않게 한다.
## 3. 그 자리의 게임을 다시 켜고 끝난다. 실패하면 예전 게임을 다시 켠다.
## 이 인자 이름과 쓰는 법은 바꾸지 않는다: 예전 버전이 새 버전을 이 인자로 켠다.

const ARG := "--apply-update="
const DONE_ARG := "--updated"
const FAILED_ARG := "--update-failed"
const NEW := ".mq-new"
const OLD := ".mq-old"
const REOPEN := "게임을 다시 켜지 못했어요.\n이 창을 닫고 게임을 다시 켜 주세요."
const WAIT := 0.5
const TRIES_CLOSE := 60    # 30초: 앞 게임이 끝날 때까지
const TRIES_MOVE := 10     # 5초: 백신 검사가 풀릴 때까지(이름이 비어 있는 시간을 짧게)

var target := ""
var wait := WAIT
var me := OS.get_executable_path()
var work_dir := UpdateService.WORK_DIR
## 시험에서 바꿔 끼우는 것들
var mover := func(from: String, to: String) -> bool:
	return DirAccess.rename_absolute(from, to) == OK and FileAccess.file_exists(to)
var copier := func(from: String, to: String) -> bool:
	return DirAccess.copy_absolute(from, to) == OK and FileAccess.get_sha256(from) == FileAccess.get_sha256(to)
var launcher := func(path: String, args: PackedStringArray) -> int: return OS.create_process(path, args)
## 게임이 꺼졌는가. Windows는 켜져 있는 실행 파일을 쓰기로 열 수 없다(다른 창에서 켜 둔 게임도 여기서 걸린다).
var idle := func(path: String) -> bool: return FileAccess.open(path, FileAccess.READ_WRITE) != null
var finish := func(code: int) -> void: get_tree().quit(code)
var _label: Label


## 이 실행이 바꿔 끼우기라면 게임 실행 파일 경로, 아니면 "".
static func target_from(args: PackedStringArray) -> String:
	for a in args:
		if a.begins_with(ARG):
			return a.trim_prefix(ARG)
	return ""


## 우리가 켠 것이 맞는지: 나는 받은 자리에 있고, 대상은 다른 곳에 있는 Windows 실행 파일이어야 한다.
static func allowed(me: String, dst: String, work_dir: String) -> bool:
	if me.simplify_path().get_base_dir() != ProjectSettings.globalize_path(work_dir).simplify_path():
		return false
	if not dst.is_absolute_path() or dst.get_extension().to_lower() != "exe" or not FileAccess.file_exists(dst):
		return false
	if dst.simplify_path().get_base_dir() == me.simplify_path().get_base_dir():
		return false
	var f := FileAccess.open(dst, FileAccess.READ)
	return f != null and f.get_length() > 2 and f.get_8() == 0x4D and f.get_8() == 0x5A


func _init(t: String = "") -> void:
	target = t


func _ready() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var bg := ColorRect.new()
	bg.color = UiTheme.c("bg")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)
	var center := CenterContainer.new()
	center.theme = UiTheme.build()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(center)
	_label = UiTheme.title("새 버전으로 바꾸고 있어요. 잠깐만 기다려 주세요!", 32)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(_label)
	_run.call_deferred()


func _run() -> void:
	if not allowed(me, target, work_dir):
		_label.text = REOPEN
		return
	Game.hold_close = true   # 바꾸는 중에 창을 닫아도 끝까지 간다
	for i in 3:   # 안내 글이 한 번 그려진 뒤에
		await get_tree().process_frame
	var state := await apply(me, target)
	Game.hold_close = false
	if state == "":
		finish.call(0)
		return
	_label.text = state   # 다시 켜지 못했다: 글을 남기고 창을 닫을 때까지 기다린다


## 바꿔 끼우고 게임을 다시 켠다. 돌려줌: "" 또는 화면에 남길 글.
func apply(me: String, dst: String) -> String:
	if await swap(me, dst):
		copy_docs(me.get_base_dir(), dst.get_base_dir())
		if int(launcher.call(dst, PackedStringArray(["--", DONE_ARG]))) > 0:
			return ""
		# 새 게임이 켜지지 않는다: 예전 게임으로 되돌린다
		if await _move(dst, dst + NEW, TRIES_MOVE):
			await _put_back(dst)
	if FileAccess.file_exists(dst) and int(launcher.call(dst, PackedStringArray(["--", FAILED_ARG]))) > 0:
		return ""
	if FileAccess.file_exists(dst):
		return REOPEN
	return "새 버전으로 바꾸지 못했어요. 어른에게 보여 주세요.\n게임 폴더의 %s 이름을\n%s로 바꾸면 예전 게임이 다시 켜져요." % [(dst + OLD).get_file(), dst.get_file()]


## src(새 실행 파일)를 dst(게임 실행 파일) 자리에 넣는다. 실패하면 dst는 예전 그대로다.
func swap(src: String, dst: String) -> bool:
	if not FileAccess.file_exists(dst) or src.simplify_path() == dst.simplify_path():
		return false
	if not await _copy(src, dst + NEW) or not await _closed(dst):
		_remove(dst + NEW)
		return false
	_remove(dst + OLD)
	if await _move(dst, dst + OLD, TRIES_MOVE) and await _move(dst + NEW, dst, TRIES_MOVE):
		return true
	await _put_back(dst)
	return false


## 예전 게임을 제자리로. 옮기기가 안 되면 복사라도 한다. 되돌리지 못하면 예전 파일(.mq-old)을 그대로 남기고,
## 쓰다 만 실행 파일은 치운다(깨진 게임을 켜지 않게).
func _put_back(dst: String) -> void:
	_remove(dst + NEW)
	if FileAccess.file_exists(dst) or await _move(dst + OLD, dst, TRIES_MOVE):
		return
	if not await _copy(dst + OLD, dst):
		_remove(dst)


## 게임이 모두 꺼질 때까지 기다린다.
func _closed(dst: String) -> bool:
	for i in TRIES_CLOSE:
		if idle.call(dst):
			return true
		await get_tree().create_timer(wait).timeout
	return false


func _move(from: String, to: String, tries: int) -> bool:
	for i in tries:
		if mover.call(from, to):
			return true
		await get_tree().create_timer(wait).timeout
	return false


## 130MB쯤을 복사하고 견주는 동안 창이 멈추지 않게 따로 돌린다.
func _copy(from: String, to: String) -> bool:
	var t := Thread.new()
	t.start(copier.bind(from, to))
	while t.is_alive():
		await get_tree().process_frame
	return bool(t.wait_to_finish())


static func _remove(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


## 게임 폴더에 이미 있는 안내 글만 새것으로 바꾼다(다른 곳에 두고 쓰는 실행 파일 옆에 새 파일을 만들지 않게).
static func copy_docs(from_dir: String, to_dir: String) -> void:
	for f in UpdateService.DOC_FILES:
		if FileAccess.file_exists(from_dir.path_join(f)) and FileAccess.file_exists(to_dir.path_join(f)):
			DirAccess.copy_absolute(from_dir.path_join(f), to_dir.path_join(f))
