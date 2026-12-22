class_name Josa
extends RefCounted
## 한국어 조사 선택: 마지막 글자의 받침 유무로 고른다. 한글이 아니면 받침 없음으로 본다.


## 숫자 끝자리 읽기: 0(영·십·백…),1(일),3(삼),6(육),7(칠),8(팔)은 받침이 있다.
const DIGIT_BATCHIM := {"0": true, "1": true, "2": false, "3": true, "4": false, "5": false, "6": true, "7": true, "8": true, "9": false}


static func has_batchim(word: String) -> bool:
	var w := _core(word)
	if w.is_empty():
		return false
	# 분수 a/b는 "b분의 a"로 읽으므로 분자의 끝자리를 본다.
	if w.contains("/"):
		var num := w.get_slice("/", 0)
		if not num.is_empty() and num.is_valid_int():
			w = num
	var last := w.substr(w.length() - 1)
	if DIGIT_BATCHIM.has(last):
		return DIGIT_BATCHIM[last]
	var code := w.unicode_at(w.length() - 1) - 0xAC00
	if code < 0 or code >= 11172:
		return false
	return code % 28 != 0


## pick("미미", "과", "와") -> "미미와"
static func pick(word: String, with_batchim: String, without_batchim: String) -> String:
	return word + (with_batchim if has_batchim(word) else without_batchim)


static func wa(word: String) -> String:
	return pick(word, "과", "와")


static func eul(word: String) -> String:
	return pick(word, "을", "를")


static func i(word: String) -> String:
	return pick(word, "이", "가")


static func eun(word: String) -> String:
	return pick(word, "은", "는")


## "이에요/예요"
static func ieyo(word: String) -> String:
	return pick(word, "이에요", "예요")


static func ro(word: String) -> String:
	if not has_batchim(word):
		return word + "로"
	var w := _core(word)
	# 분수 a/b는 "b분의 a"로 읽으므로 분자의 끝자리를 본다(has_batchim과 같게).
	if w.contains("/") and w.get_slice("/", 0).is_valid_int():
		w = w.get_slice("/", 0)
	var code := w.unicode_at(w.length() - 1) - 0xAC00
	if code >= 0 and code < 11172 and code % 28 == 8:
		return word + "로"
	if w.ends_with("1") or w.ends_with("7") or w.ends_with("8"):
		return word + "로"
	return word + "으로"


## 끝의 닫는 괄호·따옴표·문장부호는 읽지 않으므로 떼고 본다. "곱셈(2단)" -> "곱셈(2단"
static func _core(word: String) -> String:
	var w := word.strip_edges()
	while not w.is_empty() and ")]}'\"!?.,~ 」』".contains(w.substr(w.length() - 1)):
		w = w.substr(0, w.length() - 1)
	return w
