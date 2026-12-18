extends Node
## region_switch_probe.gd가 autoload 준비 뒤 실행한다. 페이드 포함 전체 시간과 지역 생성 시간을 잰다.

const DIR := "user://region_probe"


func run() -> void:
	var game = get_node("/root/Game")
	var repo_script = load("res://scripts/infra/json_file_repository.gd")
	game.repository = repo_script.new(DIR)
	for s in [1, 2, 3]:
		game.repository.delete_slot(s)
	var main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(5)
	game.new_profile(1, "전환측정", 2, {})
	main.enter_town()
	await _frames(10)
	var host = main.regions
	for round_i in 3:
		for target in ["test_empty", "town"]:
			var t0 := Time.get_ticks_usec()
			host.switch_to(target, "")
			while host.busy:
				await get_tree().process_frame
			var total := (Time.get_ticks_usec() - t0) / 1000.0
			print("SWITCH %s round=%d total_ms=%.1f build_ms=%.1f" % [target, round_i, total, host.last_build_ms])
			await _frames(5)
	for s in [1, 2, 3]:
		game.repository.delete_slot(s)
	get_tree().quit(0)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
