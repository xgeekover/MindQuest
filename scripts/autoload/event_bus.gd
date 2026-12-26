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
## 저장 직전(W3): 세이브 문서 밖에 따로 두는 것(내 땅 블록 파일)을 함께 쓰라는 알림
signal saving
signal save_recovered(slot: int)
signal toast(text: String, kind: String)
## Q7(재검토 2회차): 퀴즈를 푸는 동안 알림을 모아 두었다가(true) 결과 화면·창 닫기에서 차례로 보인다(false)
signal toast_hold(on: bool)
signal settings_changed
signal interact_target_changed(info: Dictionary)
signal open_facility(facility_id: String)
signal talk_to_npc(npc_id: String)
signal ui_modal_changed(open: bool)
signal minigame_finished(result: Dictionary)
signal creation_finished(activity_id: String)
signal request_screen(screen: String)
## 지역 전환 (ADR-011). 문이 요청하고 RegionHost가 처리한다.
signal region_travel_requested(region_id: String, gate: String)
signal region_changed(region_id: String)
## 시설 복구 단계가 오른 폭(마을 발전도 계산용). facility_stage_changed와 함께 낸다.
signal facility_stage_raised(facility_id: String, from_stage: int, to_stage: int)
## 살아있는 마을 (E2, TownLife가 낸다)
signal td_changed(points: int, level: int)
signal td_level_up(level: int)
signal hearts_changed(npc_id: String, hearts: int)
signal requests_changed
signal facility_upgraded(facility_id: String, level: int)
## 퀘스트 (E3, Quests가 낸다)
signal quest_started(quest_id: String)
signal quest_step_done(quest_id: String, step_id: String)
signal quest_completed(quest_id: String)
## 퀘스트 목록·진행·추적이 바뀌었다(화면 새로 그리기용).
signal quests_changed
## 보여 줄 퀘스트 이야기(시작·완료 대사)가 생겼다. 화면은 Quests.take_story()로 꺼낸다.
signal quest_story_ready
## 배움터 창을 열었다(퀘스트 "가 보기" 조건용). 건물 클릭·대화 버튼 어느 쪽으로 들어와도 낸다.
signal facility_entered(facility_id: String)
## 진행 사건(E4). Quests가 받은 사건(대화·공부·미니게임·만들기·방문, 상태 변화는 {})을 정리해 다시 낸다.
## Projects처럼 같은 사건으로 진행하는 서비스가 받는다(사건 해석을 한곳에 둔다).
signal progress_event(event: Dictionary)
## 통합 프로젝트 (E4, Projects가 낸다)
signal project_started(project_id: String)
signal project_step_done(project_id: String, step_id: String)
signal project_completed(project_id: String)
## 프로젝트 목록·진행·기록이 바뀌었다(화면 새로 그리기용).
signal projects_changed
## 발표를 끝낸 프로젝트가 생겼다. 화면은 Projects.take_result()로 꺼내 자기 평가 창을 띄운다.
signal project_result_ready
## 창작 스튜디오 (E5, Studio가 낸다)
signal creation_saved(creation_id: String)
## 작품 목록(이름·지우기 포함)이 바뀌었다.
signal creations_changed
## X8: 같이 다니는 블록 친구가 바뀌었다(id가 ""이면 혼자 다님).
signal companion_changed(creation_id: String)
## 내 집 배치가 바뀌었다.
signal home_changed
## 마을 작품 게시판에 건 작품이 바뀌었다.
signal gallery_changed
## 캐릭터 생활 (E6, Character가 낸다)
## 데리고 다니는 펫이 한 단계 자랐다(0 아기 · 1 어린이 · 2 어른).
signal pet_grew(item_id: String, stage: int)
## 펫 성장 점수·친밀도가 바뀌었다(화면 새로 그리기용).
signal pets_changed
## 옷장 세트가 바뀌었다.
signal wardrobe_changed
## 지식 세계 (E7, Explore가 낸다)
## 탐험 지역이 새로 열렸다(마을 발전 단계 조건).
signal region_unlocked(region_id: String)
## 지역의 숨은 표식을 처음 찾았다.
signal marker_found(region_id: String, marker_id: String)
## 표식 카드를 열어 달라(지역의 표식을 눌렀을 때).
signal open_marker(region_id: String, marker_id: String)
## S1: 기차역에서 "어디로 갈까요?" 창을 연다(지금 마을 id).
signal open_station(town_id: String)
## O1: 마인드 타운 잠수함 항구를 눌렀다(같은 "어디로 갈까요?" 창, 제목만 "잠수함 항구").
signal open_harbor(town_id: String)
## J1: 마인드 타운 타임머신 정류장(TimeMachineDock)을 눌렀다. 같은 "어디로 갈까요?" 창(제목만 다르다).
signal open_timeport(town_id: String)
## 3.12.1: 마인드 타운 열기구 정류장(BalloonPad "meadow")을 눌렀다(같은 TravelPanel, 열기구로 가는 마을만)
signal open_balloonport(town_id: String)
## U1(3.15.0): 마인드 타운 지하철역(TunnelDock "meadow")을 눌렀다(같은 TravelPanel, 지하터널 열차로 가는 마을만)
signal open_tunnelport(town_id: String)
## S4: 다른 마을 놀이 창 열기(kind: "snowman" 눈사람 꾸미기, "icicle" 고드름 실로폰)
signal open_town_play(town_id: String, kind: String)
## S4: 다른 마을 광장에 눈사람을 새로 세웠다
signal snowman_changed(town_id: String)
## D3: 사막 마을 놀이 결과가 바뀜(모래 병을 선반에 놓음 등). kind = "bottle"·"waterway"
signal town_play_changed(town_id: String, kind: String)
## S5: 다른 마을 사람의 이야기(처음 온 날·축제)를 들려준다
signal town_story(town_id: String, person_id: String, key: String)
## S2: 다른 마을 사람(towns.json people)과 이야기.
signal talk_to_resident(town_id: String, person_id: String)
## 모험 모드(A2): 흐림이가 반짝이가 됨, 스테이지 끝(별 수)
signal adventure_enemy_cleared(stage_id: String, enemy_id: String)
signal adventure_stage_cleared(stage_id: String, stars: int)
## 모험 모드(A3): 보스를 이김(보스가 친구가 됨). 보상 연결은 A4.
signal adventure_boss_cleared(world_id: String)
## A4: 모험 세계가 처음 열림(마을 모험 문, adv_open 깃발)
signal adventure_world_opened(world_id: String)
