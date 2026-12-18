extends SceneTree
## v2 고정 샘플 생성(지금 코드의 변환기 사용). godot --headless --path . -s res://tools/golden/gen_v2_fixtures.gd
## v1_mid.json → v2 변환 뒤 모르는 키를 더한 것(v2_future_keys), 미래 스키마 표시를 단 것(v3_future).

const DIR := "res://tests/fixtures/saves"
const NOW := "2026-12-17T14:30:00"


func _initialize() -> void:
	var src = JSON.parse_string(FileAccess.get_file_as_string(DIR + "/v1_mid.json"))
	src = JsonUtil.normalize(src)
	var res := SaveMigrations.run(SaveSchema.fill_missing_v1(src), 1, 2, "2.0.0", NOW)
	assert(res["ok"], res["error"])
	var v2: Dictionary = res["doc"]
	var fk := v2.duplicate(true)
	fk["future_feature"] = {"garden": {"beds": 3, "note": "2.x 이후 버전이 넣은 키라고 가정"}}
	fk["town"]["future_sub"] = [1, 2, 3]
	fk["app"]["written_by"] = "2.3.0"
	_write("v2_future_keys.json", fk)
	var v3 := v2.duplicate(true)
	v3["schema_version"] = 3
	v3["app"]["min_reader"] = 3
	v3["app"]["written_by"] = "3.0.0"
	v3["v3_only"] = {"meaning_changed": true}
	_write("v3_future.json", v3)
	print("v2 fixtures written")
	quit(0)


func _write(name: String, d: Dictionary) -> void:
	var f := FileAccess.open(ProjectSettings.globalize_path(DIR + "/" + name), FileAccess.WRITE)
	f.store_string(JSON.stringify(d, "\t"))
	f.close()
