class_name SaveRepository
extends RefCounted
## 저장소 인터페이스 (ADR-003). 구현체는 이 메서드를 모두 재정의한다.

const SLOT_COUNT := 3


## {ok: bool, data: Dictionary, recovered: bool, error: String}
func load_slot(_slot: int) -> Dictionary:
	push_error("SaveRepository.load_slot not implemented")
	return {"ok": false, "data": {}, "recovered": false, "error": "not implemented"}


## 성공하면 true
func save_slot(_slot: int, _data: Dictionary) -> bool:
	push_error("SaveRepository.save_slot not implemented")
	return false


func slot_exists(_slot: int) -> bool:
	return false


## 슬롯 요약 [{slot, exists, nickname, level, band, updated_at}]
func list_slots() -> Array:
	return []


func delete_slot(_slot: int) -> bool:
	return false
