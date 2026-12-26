extends "res://tests/test_case.gd"
## 시작할 때 업데이트(3.14.0)의 규칙: 버전 비교, Release 답 고르기, 안내 글.

const PREFIX := UpdateService.DOWNLOAD_PREFIX


static func release(version: String, over := {}, asset_over := {}) -> Dictionary:
	var a := {"name": UpdateRules.zip_name(version), "size": 61000000, "digest": "sha256:" + "ab".repeat(32),
		"browser_download_url": PREFIX + "v%s/%s" % [version, UpdateRules.zip_name(version)]}
	a.merge(asset_over, true)
	var r := {"tag_name": "v" + version, "draft": false, "prerelease": false, "body": "", "assets": [
		{"name": "SHA256SUMS.txt", "size": 99, "digest": "sha256:" + "cd".repeat(32), "browser_download_url": PREFIX + "x"}, a]}
	r.merge(over, true)
	return r


func test_versions() -> void:
	eq(UpdateRules.parse_version("v3.14.0"), [3, 14, 0])
	for bad in ["", "3.14", "v3.14.0-beta", "3.14.0.1", "a.b.c", "v3.14.x", "99999.0.0", " 3.1.0", "3.1.0\n"]:
		eq(UpdateRules.parse_version(bad), [], "버전 아님: " + bad)
	ok(UpdateRules.is_newer("v3.14.0", "3.13.0"))
	ok(UpdateRules.is_newer("3.13.10", "3.13.9"), "글자가 아니라 수로 비교")
	ok(UpdateRules.is_newer("v4.0.0", "3.99.99"))
	for same_or_old in ["v3.13.0", "v3.12.9", "v2.99.0", "이상한 글"]:
		ok(not UpdateRules.is_newer(same_or_old, "3.13.0"), "새 버전 아님: " + same_or_old)


func test_pick_good_release() -> void:
	var r := UpdateRules.pick(release("3.15.2"), "3.14.0", PREFIX)
	eq(r["version"], "3.15.2")
	eq(r["size"], 61000000)
	eq(r["sha256"], "ab".repeat(32))
	ok(String(r["url"]).begins_with(PREFIX))
	eq(UpdateRules.pick(release("3.14.0"), "3.14.0", PREFIX), {}, "같은 버전")


func test_pick_rejects_odd_answers() -> void:
	for bad in [null, [], "글", {}, {"tag_name": 3}, {"tag_name": "v9.0.0"}, {"tag_name": "v9.0.0", "assets": "x"},
			release("9.0.0", {"draft": true}), release("9.0.0", {"prerelease": true}), release("9.0.0", {"assets": []}),
			release("9.0.0", {"assets": [1, null, {"name": 3}]}), release("9.0.0", {"tag_name": "v9.0.1"}),
			release("9.0.0", {}, {"digest": null}), release("9.0.0", {}, {"digest": "sha256:xyz"}),
			release("9.0.0", {}, {"digest": "md5:" + "ab".repeat(16)}),
			release("9.0.0", {}, {"browser_download_url": "https://example.com/" + UpdateRules.zip_name("9.0.0")}),
			release("9.0.0", {}, {"browser_download_url": "http://github.com/xgeekover/MindQuest/releases/download/v9/a.zip"}),
			release("9.0.0", {}, {"size": 10}), release("9.0.0", {}, {"size": "큰"}), release("9.0.0", {}, {"size": 9.0e12})]:
		eq(UpdateRules.pick(bad, "3.14.0", PREFIX), {}, "받지 않음: %s" % str(bad).left(120))


func test_notes_text() -> void:
	var body := "소개 글입니다.\r\n\r\n## 3.15.0에서 바뀐 것\r\n\r\n- **이어 하기:** 좋아요\r\n- `둘째`\r\n\r\n## 3.14.0에서 바뀐 것\r\n- 옛것"
	eq(UpdateRules.notes_text(body), "• 이어 하기: 좋아요\n• 둘째")
	eq(UpdateRules.notes_text("제목 없는 글"), "")
	ok(UpdateRules.notes_text("## 가\n" + "나".repeat(2000)).length() <= UpdateRules.NOTES_MAX + 1, "긴 글은 자름")
