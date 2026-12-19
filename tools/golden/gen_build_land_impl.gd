extends RefCounted
## gen_build_land.gd 본체. 작은 집·판 구멍·물·묘목·먼 기둥(음수 자리)을 지어 기둥 파일로 쓴다.

const LAND_ID := "l20261219_w2fix"


func run(out_dir: String) -> void:
	var store := LandStore.new(out_dir + "/repo")
	store.remove_all(1)
	var t: BlockTypes = Content.block_types()
	var land := LandData.new(t)
	land.loader = store.loader_for(1)
	var placed := {}
	var put := func(p: Vector3i, id: String) -> void:
		land.set_block(p, t.num_of(id) if id != "" else 0)
		placed["%d,%d,%d" % [p.x, p.y, p.z]] = id
	for x in range(0, 6):
		for z in range(0, 5):
			put.call(Vector3i(x, 0, z), "plank")
			if x == 0 or x == 5 or z == 0 or z == 4:
				put.call(Vector3i(x, 1, z), "brick")
				put.call(Vector3i(x, 2, z), "glass" if (x + z) % 2 == 0 else "white")
	for x in range(0, 6):
		for z in range(0, 5):
			put.call(Vector3i(x, 3, z), "roof")
	for d in range(1, 5):
		put.call(Vector3i(10, -d, 3), "")
	put.call(Vector3i(10, -4, 3), "water")
	put.call(Vector3i(12, 0, 3), "sapling")
	put.call(Vector3i(13, 0, 3), "campfire")
	put.call(Vector3i(-70, 0, -130), "sunset_stone")
	put.call(Vector3i(-70, -1, -131), "")
	var r := store.save_dirty(1, land, LAND_ID)
	print("LAND written ", r)
	DirAccess.make_dir_recursive_absolute(out_dir + "/land")
	var d := DirAccess.open(store.dir_for(1))
	for f in d.get_files():
		DirAccess.copy_absolute(store.dir_for(1) + "/" + f, out_dir + "/land/" + f)
	var fo := FileAccess.open(out_dir + "/land_blocks.json", FileAccess.WRITE)
	fo.store_string(JSON.stringify({"land_id": LAND_ID, "placed_total": land.placed_total, "blocks": placed}, "\t"))
	fo.close()
	store.remove_all(1)
