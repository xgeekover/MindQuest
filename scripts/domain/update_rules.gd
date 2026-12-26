class_name UpdateRules
extends RefCounted
## 시작할 때 업데이트(3.14.0, ADR-027)의 순수 규칙: 버전 비교, GitHub Release 답에서 받을 파일 고르기, 안내 글 다듬기.
## 파일·네트워크는 UpdateService(infra)가 맡는다. 답이 조금이라도 이상하면 "새 버전 없음"으로 본다.

const EXE_NAME := "MindQuest.exe"
const MIN_SIZE := 1024 * 1024
const MAX_SIZE := 1024 * 1024 * 1024
const NOTES_MAX := 700


## "v3.14.0"·"3.14.0" → [3, 14, 0]. 그 밖의 글(시험판 꼬리표 포함)은 [].
static func parse_version(text: String) -> Array:
	var rx := RegEx.create_from_string("^v?(\\d{1,4})\\.(\\d{1,4})\\.(\\d{1,4})\\z")
	var m := rx.search(text)
	return [int(m.get_string(1)), int(m.get_string(2)), int(m.get_string(3))] if m else []


static func is_newer(candidate: String, current: String) -> bool:
	var a := parse_version(candidate)
	var b := parse_version(current)
	if a.is_empty() or b.is_empty():
		return false
	for i in 3:
		if a[i] != b[i]:
			return a[i] > b[i]
	return false


static func zip_name(version: String) -> String:
	return "MindQuest-%s-windows-x64.zip" % version


## releases/latest 답 → {"version", "url", "size", "sha256", "notes"}. 받을 것이 없으면 {}.
## 주소는 download_prefix(이 저장소의 Release 파일)로 시작해야 하고, GitHub가 준 SHA-256이 꼭 있어야 한다.
static func pick(release, current: String, download_prefix: String) -> Dictionary:
	if typeof(release) != TYPE_DICTIONARY:
		return {}
	for k in ["draft", "prerelease"]:
		var v = release.get(k, false)
		if typeof(v) != TYPE_BOOL or v:
			return {}
	var tag = release.get("tag_name")
	if typeof(tag) != TYPE_STRING or not is_newer(tag, current) or typeof(release.get("assets")) != TYPE_ARRAY:
		return {}
	var version := String(tag).trim_prefix("v")
	for a in release["assets"]:
		if typeof(a) != TYPE_DICTIONARY or typeof(a.get("name")) != TYPE_STRING or a["name"] != zip_name(version):
			continue
		var url = a.get("browser_download_url")
		var digest = a.get("digest")
		var size = a.get("size")
		if typeof(url) != TYPE_STRING or typeof(digest) != TYPE_STRING or not typeof(size) in [TYPE_INT, TYPE_FLOAT]:
			return {}
		if not String(url).to_lower().begins_with(download_prefix.to_lower()):
			return {}
		if RegEx.create_from_string("^sha256:[0-9a-f]{64}\\z").search(digest) == null:
			return {}
		if size < MIN_SIZE or size > MAX_SIZE:
			return {}
		var body = release.get("body")
		return {"version": version, "url": url, "size": int(size), "sha256": String(digest).trim_prefix("sha256:"),
			"notes": notes_text(body if typeof(body) == TYPE_STRING else "")}
	return {}


## 릴리스 설명(Markdown)에서 첫 "## " 묶음의 글만 뽑아 창에 그대로 보일 글로 다듬는다.
static func notes_text(body: String) -> String:
	var out: Array = []
	var seen := false
	for raw in body.replace("\r", "").split("\n"):
		var line := String(raw).strip_edges()
		if line.begins_with("## "):
			if seen:
				break
			seen = true
			continue
		if not seen or line == "":
			continue
		line = line.replace("**", "").replace("`", "")
		if line.begins_with("- ") or line.begins_with("* "):
			line = "• " + line.substr(2)
		out.append(line)
	var text := "\n".join(PackedStringArray(out))
	return text if text.length() <= NOTES_MAX else text.left(NOTES_MAX).strip_edges() + "…"
