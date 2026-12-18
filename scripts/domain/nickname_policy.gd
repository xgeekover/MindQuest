class_name NicknamePolicy
extends RefCounted
## 닉네임 규칙 (ADR-005): 실명 대신 별명, 개인정보 추정 패턴 거절.

const MAX_LEN := 10


## 문제가 없으면 빈 문자열, 있으면 아이에게 보여줄 안내 문구를 돌려준다.
static func validate(raw: String) -> String:
	var name := raw.strip_edges()
	if name.is_empty():
		return "별명을 입력해 주세요."
	if name.length() > MAX_LEN:
		return "별명은 %d글자까지 쓸 수 있어요." % MAX_LEN
	if name.contains("@"):
		return "이메일 주소는 쓰지 말아 주세요. 재미있는 별명을 지어 볼까요?"
	if has_long_number(name):
		return "전화번호나 생일 같은 숫자는 쓰지 말아 주세요."
	for ch in name:
		if ch in ["<", ">", "\\", "/", "\"", "\n", "\t", "[", "]"]:
			return "별명에 쓸 수 없는 기호가 있어요."
	return ""


## 숫자가 6개 이상 이어지면 참. 숫자 사이의 '-', '.', 공백은 이어진 숫자로 본다
## ("1234-5678", "2015.03.04"). 별명과 제목이 같은 규칙을 쓴다(2.0.0에서 별명에도 적용).
static func has_long_number(t: String) -> bool:
	var digits := 0
	for ch in t:
		if ch >= "0" and ch <= "9":
			digits += 1
			if digits >= 6:
				return true
		elif digits > 0 and ch in ["-", ".", " "]:
			continue
		else:
			digits = 0
	return false


static func sanitize(raw: String) -> String:
	return raw.strip_edges().substr(0, MAX_LEN)


## 창작물 제목 (CP-02, ADR-012 5항): 닉네임과 같은 수준으로 거른다. 비워 두면 기본 제목("그림 3")을 쓴다.
const TITLE_MAX_LEN := 16


static func validate_title(raw: String) -> String:
	var t := raw.strip_edges()
	if t.is_empty():
		return ""
	if t.length() > TITLE_MAX_LEN:
		return "제목은 %d글자까지 쓸 수 있어요." % TITLE_MAX_LEN
	if t.contains("@"):
		return "이메일 주소는 쓰지 말아 주세요."
	var lower := t.to_lower()
	for w in ["http", "www.", ".com", ".kr", ".net"]:
		if lower.contains(w):
			return "인터넷 주소는 쓰지 말아 주세요."
	if has_long_number(t):
		return "전화번호나 생일 같은 숫자는 쓰지 말아 주세요."
	for ch in t:
		if ch in ["<", ">", "\\", "/", "\"", "\n", "\t", "[", "]", "{", "}"]:
			return "제목에 쓸 수 없는 기호가 있어요."
	return ""


static func sanitize_title(raw: String) -> String:
	return raw.strip_edges().substr(0, TITLE_MAX_LEN)
