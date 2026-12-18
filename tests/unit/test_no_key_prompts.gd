extends "res://tests/test_case.gd"
## 1.1.0부터 단축키가 없다. 화면 문구·대사에 "E 키", "Q·R 키" 같은 키 안내가 다시 생기지 않는지 검사한다(1.1.1, R-09).
## 이동(WASD·방향키) 안내와 교육 내용("엔터 키" 같은 한글 표기)은 허용한다.

const PATTERN := "(?<![A-Za-z])(?:[A-Z]|Esc|Tab|Enter|Space)(?:\\s?[·/]\\s?(?:[A-Z]|Esc|Tab|Enter))*\\s?키"


func _collect(dir: String, exts: Array, out: Array) -> void:
	var da := DirAccess.open(dir)
	if da == null:
		return
	for f in da.get_files():
		if f.get_extension() in exts:
			out.append(dir + "/" + f)
	for d in da.get_directories():
		_collect(dir + "/" + d, exts, out)


func test_no_shortcut_key_prompts() -> void:
	var re := RegEx.new()
	ok(re.compile(PATTERN) == OK, "정규식 컴파일")
	# 정규식이 실제로 예전 문구를 잡는지 먼저 확인한다.
	for bad in ["E 키를 누르면", "Q·R 키로 카메라", "E/Enter 키", "Esc키"]:
		ok(re.search(bad) != null, "검출되어야 함: " + bad)
	for fine in ["WASD/방향키", "W·A·S·D나 방향키", "엔터 키를 누르면"]:
		ok(re.search(fine) == null, "허용되어야 함: " + fine)
	var files: Array = []
	_collect("res://scripts", ["gd"], files)
	_collect("res://content", ["json"], files)
	ok(files.size() > 20, "검사 파일 수집")
	var hits: Array = []
	for p in files:
		var text := FileAccess.get_file_as_string(p)
		var n := 0
		for line in text.split("\n"):
			n += 1
			var m := re.search(line)
			if m != null:
				hits.append("%s:%d %s" % [p, n, m.get_string()])
	eq(hits.size(), 0, "키 안내 문구: " + ", ".join(hits))
