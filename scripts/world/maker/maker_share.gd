class_name MakerShare
extends RefCounted
## 섬 파일 고르기 창(M5, docs/maker/PLAN_MAKER.md §6.1, OD-M03 A). OD-07(작품 내보내기 없음)의 좁은 예외:
## 완성한 공방 섬을 .mqisle 파일로 저장하고, 친구가 준 .mqisle 파일을 가져오는 데에만 파일 고르기 창을 쓴다.
## 파일 고르기 창은 이 스크립트에만 있다(정적 검사 test_no_creation_export가 이 파일 하나만 허용).
## 파일에는 번호만 있고(제목 낱말·표지판 문장도 번호), 아이 별명·이름이 들어가지 않는다(§6.3).

const FILTER := "*.mqisle ; 모험 섬 파일"


static func _dialog(parent: Node, mode: int, title: String) -> FileDialog:
	var d := FileDialog.new()
	d.name = "MakerFileDialog"
	d.title = title
	d.file_mode = mode
	d.access = FileDialog.ACCESS_FILESYSTEM
	d.filters = PackedStringArray([FILTER])
	d.use_native_dialog = true
	d.ok_button_text = "고르기"
	d.cancel_button_text = "그만두기"
	d.size = Vector2i(900, 600)
	parent.add_child(d)
	d.canceled.connect(func(): d.queue_free())
	return d


## 섬 파일 가져오기(여러 개 고를 수 있음). on_paths(PackedStringArray)
static func open_import(parent: Node, on_paths: Callable) -> FileDialog:
	var d := _dialog(parent, FileDialog.FILE_MODE_OPEN_FILES, "섬 파일 가져오기")
	d.files_selected.connect(func(paths: PackedStringArray):
		d.queue_free()
		on_paths.call(paths))
	d.popup_centered()
	return d


## 섬 파일로 저장하기. on_path(String)
static func open_export(parent: Node, file_name: String, on_path: Callable) -> FileDialog:
	var d := _dialog(parent, FileDialog.FILE_MODE_SAVE_FILE, "섬 파일로 저장하기")
	d.current_file = file_name
	d.file_selected.connect(func(path: String):
		d.queue_free()
		on_path.call(path))
	d.popup_centered()
	return d
