class_name FriendHelp
extends RefCounted
## X8 블록 친구 도움(Joon 2026-12-20 "탐험 시 도움을 줄 수 있으면"). 탐험 섬과 보스 마당에서만 돕는다.
## 내 집·마을·숲에서는 따라다니기만 한다. 도움마다 설정(설정 > 탐험 > 블록 친구 도움)으로 끌 수 있다.
## - shards: 3칸 안의 빛 조각을 친구가 달려가 주워 온다.
## - hint: 흐림이 문제 카드에서 구역마다 한 번, 틀린 보기 하나를 지운다(보기가 없는 문제는 힌트 하나를 연다).
##   힌트를 쓴 것으로 센다(힌트 깃털과 달리 보상 계산에 힌트 1개로 들어간다).
## - shield: 보스 피하기 구간마다 안개 공 한 번을 막아 준다.

const SHARD_REACH := 3.0
const SHARD_COOL := 0.8
const SHIELDS_PER_DODGE := 1


static func has_friend() -> bool:
	return Game.has_profile() and Studio.companion_id() != ""


static func on(kind: String) -> bool:
	if not has_friend():
		return false
	match kind:
		"shards":
			return Settings.friend_shards
		"hint":
			return Settings.friend_hint
		"shield":
			return Settings.friend_shield
	return false
