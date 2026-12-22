class_name FigureData
extends RefCounted
## X8(Joon 2026-12-20 "조그마한 미니 블록으로 캐릭터를 레고 블록처럼"): 블록 친구 작품 데이터.
## 판은 가로 W × 깊이 D × 높이 H 칸. 칸마다 0(빈 칸) 또는 1~16(색 번호 + 1).
## 저장 글자(vox): 칸 하나가 글자 하나("." 빈 칸, "0"~"f" 색). 순서는 x가 가장 빨리, 그다음 z, 그다음 y(바닥부터).
## 앞쪽은 +z(캐릭터가 보는 쪽). 순수 계산만 한다(파일·장면 트리 없음).

const W := 12
const D := 8
const H := 18
const COUNT := W * D * H
## 완성으로 칠 최소 블록 수
const MIN_BLOCKS := 20
const HEX := "0123456789abcdef"
## 16색: 흰색·회색·검정·빨강·주황·노랑·연두·초록·하늘·파랑·보라·분홍·살구 피부·갈색 피부·짙은 피부·밤색
const PALETTE := [
	"#ffffff", "#9aa3b2", "#2b2e36", "#e53935", "#fb8c00", "#fdd835", "#8bc34a", "#2e7d32",
	"#4fc3f7", "#1e5bd8", "#8e44ad", "#f48fb1", "#f6d2b4", "#d1a07a", "#8d5524", "#5d4037",
]
const PALETTE_NAMES := ["흰색", "회색", "검정", "빨강", "주황", "노랑", "연두", "초록",
	"하늘", "파랑", "보라", "분홍", "살구", "갈색", "짙은 갈색", "밤색"]
const TEMPLATES := ["person", "robot", "bear"]
const TEMPLATE_NAMES := {"person": "사람", "robot": "로봇", "bear": "곰"}


static func idx(x: int, y: int, z: int) -> int:
	return x + z * W + y * W * D


static func inside(x: int, y: int, z: int) -> bool:
	return x >= 0 and x < W and y >= 0 and y < H and z >= 0 and z < D


static func empty_cells() -> PackedByteArray:
	var c := PackedByteArray()
	c.resize(COUNT)
	return c


static func block_count(cells: PackedByteArray) -> int:
	var n := 0
	for v in cells:
		if v != 0:
			n += 1
	return n


static func color_of(v: int) -> Color:
	return Color(String(PALETTE[clampi(v - 1, 0, PALETTE.size() - 1)]))


## 칸 → 저장 글자
static func encode(cells: PackedByteArray) -> String:
	var parts := PackedStringArray()
	parts.resize(COUNT)
	for i in COUNT:
		var v := int(cells[i]) if i < cells.size() else 0
		parts[i] = "." if v <= 0 or v > 16 else HEX[v - 1]
	return "".join(parts)


## 저장 글자 → 칸(틀린 글자는 빈 칸)
static func decode(vox: String) -> PackedByteArray:
	var c := empty_cells()
	for i in mini(COUNT, vox.length()):
		var k := HEX.find(vox[i])
		c[i] = k + 1 if k >= 0 else 0
	return c


## 저장할 문서
static func to_doc(cells: PackedByteArray) -> Dictionary:
	return {"v": 1, "kind": "figure", "size": [W, D, H], "vox": encode(cells)}


## 문서 검사(CreationCodec.validate가 부른다)
static func check(doc: Dictionary, errs: Array) -> void:
	var sz = doc.get("size")
	if typeof(sz) != TYPE_ARRAY or sz.size() != 3 or int(CreationCodec._num(sz[0])) != W or int(CreationCodec._num(sz[1])) != D or int(CreationCodec._num(sz[2])) != H:
		errs.append("size")
	var vox = doc.get("vox")
	if typeof(vox) != TYPE_STRING or String(vox).length() != COUNT:
		errs.append("vox")
		return
	var n := 0
	for ch in String(vox):
		if ch == ".":
			continue
		if HEX.find(ch) < 0:
			errs.append("vox char")
			return
		n += 1
	if n == 0:
		errs.append("empty figure")


## 채운 칸의 범위 {min: Vector3i, max: Vector3i}. 비었으면 {}.
static func bounds(cells: PackedByteArray) -> Dictionary:
	var lo := Vector3i(W, H, D)
	var hi := Vector3i(-1, -1, -1)
	for y in H:
		for z in D:
			for x in W:
				if cells[idx(x, y, z)] != 0:
					lo = Vector3i(mini(lo.x, x), mini(lo.y, y), mini(lo.z, z))
					hi = Vector3i(maxi(hi.x, x), maxi(hi.y, y), maxi(hi.z, z))
	if hi.x < 0:
		return {}
	return {"min": lo, "max": hi}


## 앞에서 본 그림(가로 W × 세로 H 픽셀, 위가 0). 칸마다 가장 앞(z가 큰) 블록의 색.
static func front_image(cells: PackedByteArray) -> Image:
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in H:
		for x in W:
			for z in range(D - 1, -1, -1):
				var v := int(cells[idx(x, y, z)])
				if v != 0:
					img.set_pixel(x, H - 1 - y, color_of(v))
					break
	return img


static func _box(c: PackedByteArray, a: Vector3i, b: Vector3i, color: int) -> void:
	for y in range(a.y, b.y + 1):
		for z in range(a.z, b.z + 1):
			for x in range(a.x, b.x + 1):
				if inside(x, y, z):
					c[idx(x, y, z)] = color


static func _put(c: PackedByteArray, x: int, y: int, z: int, color: int) -> void:
	if inside(x, y, z):
		c[idx(x, y, z)] = color


## 시작본(사람·로봇·곰). 색 번호는 PALETTE 순서 + 1.
static func template(name: String) -> PackedByteArray:
	var c := empty_cells()
	match name:
		"person":
			_box(c, Vector3i(4, 0, 3), Vector3i(5, 5, 4), 10)    # 왼다리 파랑
			_box(c, Vector3i(6, 0, 3), Vector3i(7, 5, 4), 10)    # 오른다리
			_box(c, Vector3i(4, 0, 3), Vector3i(7, 0, 5), 3)     # 신발 검정
			_box(c, Vector3i(3, 6, 2), Vector3i(8, 11, 5), 8)    # 몸 초록
			_box(c, Vector3i(1, 7, 3), Vector3i(2, 11, 4), 13)   # 팔 살구
			_box(c, Vector3i(9, 7, 3), Vector3i(10, 11, 4), 13)
			_box(c, Vector3i(3, 12, 2), Vector3i(8, 15, 5), 13)  # 머리(6칸)
			_box(c, Vector3i(3, 16, 2), Vector3i(8, 16, 5), 16)  # 머리카락 밤색
			_box(c, Vector3i(3, 13, 2), Vector3i(8, 15, 2), 16)  # 뒷머리
			_put(c, 3, 15, 5, 16)                                # 옆머리
			_put(c, 8, 15, 5, 16)
			_put(c, 4, 14, 5, 3)                                 # 눈
			_put(c, 7, 14, 5, 3)
			_put(c, 5, 12, 5, 4)                                 # 입 빨강
			_put(c, 6, 12, 5, 4)
		"robot":
			_box(c, Vector3i(4, 0, 3), Vector3i(5, 4, 4), 2)
			_box(c, Vector3i(6, 0, 3), Vector3i(7, 4, 4), 2)
			_box(c, Vector3i(3, 5, 2), Vector3i(8, 11, 5), 2)    # 몸 회색
			_box(c, Vector3i(5, 8, 5), Vector3i(6, 9, 5), 9)     # 가슴 하늘 불빛
			_box(c, Vector3i(1, 6, 3), Vector3i(2, 11, 4), 3)    # 팔 검정
			_box(c, Vector3i(9, 6, 3), Vector3i(10, 11, 4), 3)
			_box(c, Vector3i(3, 12, 2), Vector3i(8, 15, 5), 2)   # 머리
			_put(c, 4, 14, 5, 6)                                 # 눈 노랑
			_put(c, 7, 14, 5, 6)
			_box(c, Vector3i(4, 13, 5), Vector3i(7, 13, 5), 3)   # 입
			_box(c, Vector3i(5, 16, 3), Vector3i(6, 17, 4), 4)   # 안테나 빨강
		"bear":
			_box(c, Vector3i(3, 0, 3), Vector3i(4, 3, 4), 16)    # 다리 밤색
			_box(c, Vector3i(7, 0, 3), Vector3i(8, 3, 4), 16)
			_box(c, Vector3i(2, 4, 2), Vector3i(9, 10, 5), 16)   # 몸
			_box(c, Vector3i(4, 5, 5), Vector3i(7, 9, 5), 13)    # 배 살구
			_box(c, Vector3i(0, 6, 3), Vector3i(1, 9, 4), 16)    # 팔
			_box(c, Vector3i(10, 6, 3), Vector3i(11, 9, 4), 16)
			_box(c, Vector3i(3, 11, 2), Vector3i(8, 15, 5), 16)  # 머리
			_box(c, Vector3i(3, 16, 3), Vector3i(4, 17, 4), 16)  # 귀
			_box(c, Vector3i(7, 16, 3), Vector3i(8, 17, 4), 16)
			_box(c, Vector3i(5, 11, 6), Vector3i(6, 12, 6), 13)  # 주둥이
			_put(c, 5, 12, 7, 3)                                 # 코
			_put(c, 4, 14, 5, 3)                                 # 눈
			_put(c, 7, 14, 5, 3)
	return c
