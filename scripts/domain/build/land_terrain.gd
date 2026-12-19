class_name LandTerrain
extends RefCounted
## 처음 땅(W2, docs/world3d/02 §2). 저장하지 않고 계산한다. 모든 자리에서 같은 층:
## 0층 위 빈 칸 · −1 잔디 · −2~−4 흙 · −5~−31 돌 · −32 단단한 바닥.
## 블록 번호는 고정 번호표(tools/build_block_numbers.json)와 같다.

const GRASS := 1
const DIRT := 2
const STONE := 3
const BEDROCK := 4

const MIN_X := -2048
const MAX_X := 2047
const MIN_Y := -32
const MAX_Y := 127
const MIN_Z := -2048
const MAX_Z := 2047
const CH := 16
const MIN_CY := -2   # MIN_Y / 16
const MAX_CY := 7    # MAX_Y / 16

static var _templates := {}


static func block_at_y(y: int) -> int:
	if y >= 0:
		return 0
	if y == -1:
		return GRASS
	if y >= -4:
		return DIRT
	if y >= -31:
		return STONE
	if y == -32:
		return BEDROCK
	return 0


static func in_bounds(p: Vector3i) -> bool:
	return p.x >= MIN_X and p.x <= MAX_X and p.z >= MIN_Z and p.z <= MAX_Z and p.y >= MIN_Y and p.y <= MAX_Y


static func chunk_in_bounds(c: Vector3i) -> bool:
	return c.y >= MIN_CY and c.y <= MAX_CY and c.x >= MIN_X / CH and c.x <= MAX_X / CH and c.z >= MIN_Z / CH and c.z <= MAX_Z / CH


## 덩어리 높이(cy)의 처음 땅 바이트(4,096, 순서 x + z*16 + y*256). 같은 cy면 같은 내용이라 한 번 만들고 복사해 쓴다.
static func template(cy: int) -> PackedByteArray:
	if _templates.has(cy):
		return _templates[cy]
	var b := PackedByteArray()
	b.resize(4096)
	b.fill(0)
	for ly in CH:
		var v := block_at_y(cy * CH + ly)
		if v != 0:
			for i in 256:
				b[ly * 256 + i] = v
	_templates[cy] = b
	return b


## 처음 땅에서 이 덩어리가 모두 빈 칸인가(0층 위).
static func chunk_empty(cy: int) -> bool:
	return cy >= 0
