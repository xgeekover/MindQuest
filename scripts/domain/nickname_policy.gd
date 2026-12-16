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
	var digits := 0
	var max_digits := 0
	for ch in name:
		if ch >= "0" and ch <= "9":
			digits += 1
			max_digits = max(max_digits, digits)
		else:
			digits = 0
	if max_digits >= 6:
		return "전화번호나 생일 같은 숫자는 쓰지 말아 주세요."
	for ch in name:
		if ch in ["<", ">", "\\", "/", "\"", "\n", "\t", "[", "]"]:
			return "별명에 쓸 수 없는 기호가 있어요."
	return ""


static func sanitize(raw: String) -> String:
	return raw.strip_edges().substr(0, MAX_LEN)
