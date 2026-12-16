extends "res://tests/test_case.gd"
## 모든 GDScript가 컴파일되는지 확인한다(파싱 오류 조기 발견).


func _collect(dir: String, out: Array) -> void:
	var da := DirAccess.open(dir)
	if da == null:
		return
	for f in da.get_files():
		if f.ends_with(".gd"):
			out.append(dir + "/" + f)
	for d in da.get_directories():
		_collect(dir + "/" + d, out)


func test_all_scripts_compile() -> void:
	var files: Array = []
	_collect("res://scripts", files)
	ok(files.size() > 10, "스크립트 수집")
	for p in files:
		var s = ResourceLoader.load(p, "", ResourceLoader.CACHE_MODE_REUSE)
		ok(s != null and s is GDScript and s.can_instantiate(), "컴파일 실패: " + p)
