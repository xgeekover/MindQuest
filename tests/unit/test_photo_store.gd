extends "res://tests/test_case.gd"
## W6 내 땅 사진 저장소(PhotoStore, docs/world3d/02 §6.4).
## 줄여서 JPG로 저장, 새것 먼저 목록, 24장 상한, 망가진 파일, 임시 파일 남지 않음, 지우기, 슬롯 지우기 때 폴더째 지움.

const BASE := "user://test_photo_store"
var store: PhotoStore


func before_all() -> void:
	store = PhotoStore.new(BASE)
	store.remove_all(1)
	store.remove_all(2)


func after_all() -> void:
	store.remove_all(1)
	store.remove_all(2)
	var repo := JsonFileRepository.new(BASE)
	for s in [1, 2, 3]:
		repo.delete_slot(s)
	DirAccess.remove_absolute(BASE)


static func _img(w: int = 1280, h: int = 720, col := Color(0.3, 0.6, 0.9)) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(col)
	img.fill_rect(Rect2i(w / 4, h / 4, w / 2, h / 2), Color(0.9, 0.5, 0.2))
	return img


func test_ids_and_titles() -> void:
	eq(PhotoStore.new_id(Time.get_unix_time_from_datetime_string("2026-12-19T17:30:12")), "p20261219_173012_0")
	eq(PhotoStore.new_id(0, 3).ends_with("_3"), true, "차례 번호")
	ok(PhotoStore.valid_id("p20261219_173012_0"))
	ok(not PhotoStore.valid_id("../p1"), "경로 문자 거부")
	ok(not PhotoStore.valid_id("P2026"), "대문자 거부")
	ok(not PhotoStore.valid_id("x2026_1"), "p로 시작해야 함")
	eq(PhotoStore.title_of("p20261219_173012_0"), "12월 19일 사진")
	eq(PhotoStore.title_of("p20260305_090000_1"), "3월 5일 사진", "앞의 0은 뺀다")
	eq(PhotoStore.title_of("pxx"), "내 땅 사진", "날짜를 못 읽으면")
	eq(store.dir_for(2), BASE + "/slot_2/photos")


func test_save_resizes_and_lists_newest_first() -> void:
	var a := store.save(1, _img(), 1_800_000_000)
	ok(a["ok"], "저장: %s" % a["reason"])
	var b := store.save(1, _img(1920, 1080, Color.DARK_GREEN), 1_800_000_100)
	ok(b["ok"])
	eq(store.list(1), [b["id"], a["id"]], "새것 먼저")
	eq(store.count(1), 2)
	var back := store.load_image(1, a["id"])
	ok(back != null, "다시 읽힘")
	eq(back.get_size(), Vector2i(PhotoStore.W, PhotoStore.H), "960×540으로 줄여 저장")
	ok(FileAccess.get_file_as_bytes(store.path_for(1, a["id"])).size() <= PhotoStore.MAX_BYTES, "0.5MB 이하")
	var c := store.save(1, _img(), 1_800_000_000)
	ok(c["ok"] and c["id"] != a["id"], "같은 초에 찍어도 다른 이름: %s" % c["id"])
	var d := DirAccess.open(store.dir_for(1))
	for f in d.get_files():
		ok(not f.ends_with(".tmp.jpg"), "임시 파일 남지 않음: %s" % f)


func test_rejects_bad_input() -> void:
	eq(store.save(1, null)["reason"], "bad_image", "그림 없음")
	eq(store.save(1, Image.new())["reason"], "bad_image", "빈 그림")
	eq(store.save(0, _img())["reason"], "cannot_write", "슬롯 0")
	ok(store.load_image(1, "../x") == null, "잘못된 id로는 읽지 않음")
	ok(not store.delete(1, "../x"), "잘못된 id로는 지우지 않음")


func test_limit() -> void:
	store.remove_all(2)
	for i in PhotoStore.MAX:
		ok(store.save(2, _img(64, 36), 1_800_000_000 + i)["ok"], "%d번째" % (i + 1))
	eq(store.count(2), PhotoStore.MAX)
	eq(store.save(2, _img())["reason"], "full", "24장이면 더 저장하지 않음")
	ok(store.delete(2, String(store.list(2)[5])), "하나 지우면")
	ok(store.save(2, _img())["ok"], "다시 저장 가능")
	ok(not store.delete(2, "p20000101_000000_0"), "없는 사진 지우기는 false")


func test_broken_file_only_that_photo() -> void:
	store.remove_all(1)
	var good := store.save(1, _img(), 1_800_000_000)
	var broken_id := "p20261219_000000_0"
	var f := FileAccess.open(store.path_for(1, broken_id), FileAccess.WRITE)
	f.store_string("not a jpg")
	f.close()
	var stray := FileAccess.open(store.dir_for(1) + "/notes.txt", FileAccess.WRITE)
	stray.store_string("x")
	stray.close()
	eq(store.count(1), 2, "망가진 파일도 목록에 남는다(지우기만 된다), 모르는 파일은 셈하지 않음")
	ok(store.load_image(1, broken_id) == null, "망가진 사진은 null")
	ok(store.load_image(1, good["id"]) != null, "다른 사진은 그대로")
	ok(store.delete(1, broken_id), "망가진 사진 지우기")
	eq(store.list(1), [good["id"]])


func test_delete_slot_removes_photos() -> void:
	var repo := JsonFileRepository.new(BASE)
	ok(repo.photo_store() is PhotoStore, "저장소가 사진 저장소를 준다")
	eq(repo.photo_store().dir_for(3), BASE + "/slot_3/photos", "같은 폴더")
	ok(store.save(3, _img())["ok"])
	ok(DirAccess.dir_exists_absolute(store.dir_for(3)))
	repo.delete_slot(3)
	ok(not DirAccess.dir_exists_absolute(store.dir_for(3)), "슬롯 지우기 = 사진 폴더도 지움")
	ok(not DirAccess.dir_exists_absolute(BASE + "/slot_3"), "빈 슬롯 폴더도 남지 않음")
	ok(SaveRepository.new().photo_store() == null, "파일을 쓰지 않는 저장소는 null")


func test_owner_and_stale_folder() -> void:
	store.remove_all(2)
	ok(store.claim(2, "lA")["ours"], "폴더가 없으면 내 것")
	ok(store.save(2, _img(), 1_800_000_000, "lA")["ok"])
	eq(store.owner_of(2), "lA", "처음 저장 때 주인 표시")
	eq(store.claim(2, "lA"), {"ours": true, "moved": ""}, "같은 주인")
	# 2.2.0에서 슬롯을 지우고 새 캐릭터(새 땅 id)를 만든 경우
	eq(store.claim(2, "", false)["ours"], false, "땅 id가 없는 새 캐릭터에게는 안 보임(옮기지 않음)")
	eq(store.claim(2, "lB", false)["ours"], false, "보기만 하는 중에는 옮기지 않고 안 보임")
	ok(DirAccess.dir_exists_absolute(store.dir_for(2)), "그대로 있음")
	var c := store.claim(2, "lB")
	ok(c["ours"] and String(c["moved"]).ends_with("photos.stale_1"), "남의 사진 폴더는 옆으로 옮김: %s" % c["moved"])
	eq(store.count(2), 0, "새 캐릭터는 빈 사진 칸")
	ok(DirAccess.dir_exists_absolute(BASE + "/slot_2/photos.stale_1"), "지우지 않고 남김")
	ok(store.save(2, _img(), 1_800_000_500, "lB")["ok"])
	eq(store.owner_of(2), "lB")
	# 주인 표시가 없는 폴더(쓰는 중 꺼짐 등)는 땅 id가 있으면 내 것으로 삼는다
	DirAccess.remove_absolute(store.dir_for(2) + "/owner.json")
	ok(store.claim(2, "lB")["ours"], "주인 표시 없음 → 내 것")
	eq(store.owner_of(2), "lB", "주인 표시를 다시 씀")
	ok(store.remove_all(2), "슬롯 지우기")
	ok(not DirAccess.dir_exists_absolute(BASE + "/slot_2/photos.stale_1"), "옮겨 둔 폴더도 지움")


func test_crop_corrupt_owner_tmp_and_not_ours() -> void:
	store.remove_all(1)
	# 4:3 그림: 가운데 16:9로 잘라 저장(가운데 주황 칸이 늘어나지 않음)
	var img := Image.create(800, 600, false, Image.FORMAT_RGBA8)
	img.fill(Color.BLACK)
	img.fill_rect(Rect2i(0, 75, 800, 450), Color(0.2, 0.8, 0.3))   # 16:9 띠만 초록
	var r := store.save(1, img, 1_800_000_000, "lA")
	ok(r["ok"])
	var back := store.load_image(1, r["id"])
	eq(back.get_size(), Vector2i(PhotoStore.W, PhotoStore.H))
	var top := back.get_pixel(480, 3)
	ok(top.g > 0.6 and top.r < 0.4, "위아래 검은 띠는 잘려 나감: %s" % top)
	# 21:9 그림도 늘어나지 않고 16:9
	ok(store.save(1, _img(2520, 1080), 1_800_000_001, "lA")["ok"])
	# 쓰다 꺼진 임시 파일은 다음 저장 때 치움
	var f := FileAccess.open(store.dir_for(1) + "/p20990101_000000_0.tmp.jpg", FileAccess.WRITE)
	f.store_string("x")
	f.close()
	ok(store.save(1, _img(), 1_800_000_002, "lA")["ok"])
	ok(not FileAccess.file_exists(store.dir_for(1) + "/p20990101_000000_0.tmp.jpg"), "남은 임시 파일 치움")
	# 주인이 다른 폴더에는 쓰지 않는다(옮기지 못한 경우)
	eq(store.save(1, _img(), 1_800_000_003, "lOther")["reason"], "not_ours", "남의 폴더에는 안 씀")
	# 망가진 주인 표시는 내 것으로 삼는다(땅 meta.json과 같음)
	var o := FileAccess.open(store.dir_for(1) + "/owner.json", FileAccess.WRITE)
	o.store_string("{broken")
	o.close()
	var c := store.claim(1, "lA")
	ok(c["ours"] and c["moved"] == "", "망가진 주인 표시: 옮기지 않고 내 것")
	eq(store.owner_of(1), "lA", "주인 표시를 다시 씀")
	eq(store.count(1), 3, "사진 그대로")
