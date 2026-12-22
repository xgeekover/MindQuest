class_name SaveRepository
extends RefCounted
## 저장소 인터페이스 (ADR-003, ADR-007). 구현체는 이 메서드를 모두 재정의한다.

const SLOT_COUNT := 3


## {ok, data, recovered, migrated, read_only, legacy_newer, error}
## - migrated: 이번에 옛 v1 기록을 v2로 옮겼다(첫 진입 안내용)
## - read_only: 더 새로운 버전이 쓴 기록이라 저장하면 안 된다
## - legacy_newer: v2를 만든 뒤 옛 버전에서 더 플레이한 v1 기록이 있다(OD-03: 합치지 않고 안내만)
func load_slot(_slot: int) -> Dictionary:
	push_error("SaveRepository.load_slot not implemented")
	return {"ok": false, "data": {}, "recovered": false, "migrated": false, "read_only": false,
		"legacy_newer": false, "error": "not implemented"}


## 성공하면 true
func save_slot(_slot: int, _data: Dictionary) -> bool:
	push_error("SaveRepository.save_slot not implemented")
	return false


func slot_exists(_slot: int) -> bool:
	return false


## 슬롯 요약 [{slot, exists, nickname, level, band, updated_at, pending_migration, read_only, legacy_newer}]
func list_slots() -> Array:
	return []


func delete_slot(_slot: int) -> bool:
	return false


## 창작물 저장소(E5). 파일을 쓰지 않는 저장소는 null.
func creation_store() -> CreationStore:
	return null


## 내 땅 사진 저장소(W6). 파일을 쓰지 않는 저장소는 null.
func photo_store() -> PhotoStore:
	return null


## 공방 섬 저장소(M1). 파일을 쓰지 않는 저장소는 null.
func maker_store() -> MakerStore:
	return null
