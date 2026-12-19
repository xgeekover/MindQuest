extends "res://tests/test_case.gd"
## 상점 그림 모음판(E6, R-15): 그림이 한 페이지에 모여 같은 바탕 그림을 함께 쓰는지 확인한다.
## V2: 그림 256px·페이지 2048px(8×8=64칸)로 키웠고, 이웃 칸 색이 번지지 않게 칸 안쪽 1px을 뗀 영역을 쓴다.


func test_01_pack_into_pages() -> void:
	var before := ItemThumbStudio.page_count()
	var per_page := ItemThumbStudio.PER_ROW * ItemThumbStudio.PER_ROW
	eq(ItemThumbStudio.SIZE, 256, "V2 그림 256px(FHD에서 흐리지 않게)")
	eq(per_page, 64, "한 페이지에 그림 64칸(2048÷256=8줄)")
	var made: Array = []
	for i in per_page + 2:
		var img := Image.create_empty(ItemThumbStudio.SIZE, ItemThumbStudio.SIZE, false, Image.FORMAT_RGBA8)
		img.fill(Color(float(i) / 40.0, 0.5, 0.2, 1.0))
		made.append(ItemThumbStudio._pack(img))
	ok(made[0] is AtlasTexture, "칸 하나만 가리키는 그림")
	var a0: AtlasTexture = made[0]
	var a1: AtlasTexture = made[1]
	ok(a0.region != a1.region, "칸이 겹치지 않음")
	eq(Vector2(a0.region.size), Vector2(ItemThumbStudio.SIZE - 2, ItemThumbStudio.SIZE - 2), "칸 크기(가장자리 1px 뗌)")
	eq(int(a0.region.position.x) % ItemThumbStudio.SIZE, 1, "칸 안쪽에서 시작")
	ok(ItemThumbStudio.page_count() >= before + 2, "칸이 차면 새 페이지")
	var last: AtlasTexture = made[made.size() - 1]
	ok(last.atlas != a0.atlas or before > 0, "넘친 그림은 다른 페이지")
	# 같은 페이지 그림은 같은 바탕을 쓴다(한 번에 그려짐)
	var same := 0
	for t in made:
		if (t as AtlasTexture).atlas == (made[made.size() - 3] as AtlasTexture).atlas:
			same += 1
	ok(same >= 2, "같은 페이지 그림끼리 바탕 공유")
	# 화면 없는 테스트에서는 그림판(GPU)을 읽을 수 없어 페이지 원본 이미지로 확인한다.
	var page_img: Image = null
	for pg in ItemThumbStudio._pages:
		if pg["tex"] == a0.atlas:
			page_img = pg["img"]
	ok(page_img != null, "페이지 원본 이미지")
	if page_img:
		var px := page_img.get_pixelv(Vector2i(a0.region.position) + Vector2i(5, 5))
		ok(absf(px.g - 0.5) < 0.02, "붙인 그림이 페이지에 들어감")
