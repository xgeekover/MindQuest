extends SceneTree
## V3 마을 드로우콜 나눠 보기: 가장 무거운 마을(발전 10·프로젝트 결과물·다 입은 아바타·어른 펫)을
## 확대 값별로 띄우고, 마을 노드 묶음을 하나씩 숨겨 드로우콜이 얼마나 줄어드는지 잰다.
## xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --path . -s res://tools/v3_breakdown.gd -- --zoom=30


func _initialize() -> void:
	call_deferred("_go")


func _go() -> void:
	var r: Node = load("res://tools/v3_breakdown_runner.gd").new()
	root.add_child(r)
	r.run()
