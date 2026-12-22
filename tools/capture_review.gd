extends SceneTree
## 검토용 촬영: 처음 화면부터 퀴즈(일부러 틀리기)·탐험·보스·내 땅·공방·고대비까지 저학년·고학년으로 찍는다.
## 3.3.0 검토(docs/quality/REVIEW_3.3.0.md)와 PLAN_Q 재검토가 같은 장면을 쓴다.
## xvfb-run -a -s "-screen 0 1920x1080x24" godot --rendering-driver opengl3 --resolution 1920x1080 --path . -s res://tools/capture_review.gd -- /tmp/reviewshots


func _initialize() -> void:
	call_deferred("_go")


func _go() -> void:
	var r: Node = load("res://tools/capture_review_runner.gd").new()
	root.add_child(r)
	r.run()
