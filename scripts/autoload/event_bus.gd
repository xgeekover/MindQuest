extends Node
## 전역 시그널 허브. UI와 월드는 서로를 직접 참조하지 않고 이 시그널로 통신한다.

signal profile_loaded
signal profile_changed
signal stats_changed
signal exp_gained(amount: int)
signal coins_changed(total: int, delta: int)
signal leveled_up(new_level: int)
signal answer_checked(result: Dictionary)
signal session_finished(summary: Dictionary)
signal topic_star_changed(topic_id: String, stars: int)
signal facility_stage_changed(facility_id: String, stage: int)
signal town_grade_changed(grade: Dictionary)
signal codex_unlocked(codex_id: String)
signal achievement_unlocked(achievement_id: String)
signal mission_updated
signal mission_completed(mission_id: String)
signal item_acquired(item_id: String)
signal avatar_changed
signal decor_changed
signal saved(ok: bool)
signal save_recovered(slot: int)
signal toast(text: String, kind: String)
signal settings_changed
signal interact_target_changed(info: Dictionary)
signal open_facility(facility_id: String)
signal talk_to_npc(npc_id: String)
signal ui_modal_changed(open: bool)
signal minigame_finished(result: Dictionary)
signal creation_finished(activity_id: String)
signal request_screen(screen: String)
