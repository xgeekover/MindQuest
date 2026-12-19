extends SceneTree
## W6 내 땅 사진 캡처: 내 땅 패널의 사진 찍기 → 실제 찍힌 사진(글자 없음) → 작품 보관함 사진 칸 → 크게 보기.
## 찍힌 사진 파일도 <출력폴더>/photo_*.jpg로 복사한다.
## xvfb-run -a -s "-screen 0 1920x1080x24" godot --rendering-driver opengl3 --resolution 1920x1080 --path . -s res://tools/capture_w6.gd -- /tmp/w6shots


func _initialize() -> void:
	call_deferred("_go")


func _go() -> void:
	var s = load("res://tools/capture_w6_runner.gd")
	if s == null:
		quit(1)
		return
	var r: Node = s.new()
	root.add_child(r)
	r.run()
