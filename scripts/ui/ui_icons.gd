class_name UiIcons
extends RefCounted
## Y1 디자인 바탕: 우리가 직접 그린 단색 둥근 아이콘(24×24 SVG, 둥근 선 끝).
## 다른 회사 아이콘 묶음을 쓰지 않는다(PLAN_Y 가정 A3, 07_ORIGINALITY_GUIDE).
## texture(name, px, color)로 원하는 크기·색의 그림을 만든다. 같은 이름·크기·색은 한 번만 굽는다.

const _HEAD := "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none' stroke='%s' stroke-width='2.2' stroke-linecap='round' stroke-linejoin='round'>"
const _TAIL := "</svg>"

## 이름 → SVG 안쪽. 색은 currentColor 대신 COLOR 자리표시를 쓴다(불러올 때 바꿈).
const ICONS := {
	"bag": "<path d='M5 8h14l-1 12H6z'/><path d='M9 8V6a3 3 0 0 1 6 0v2'/>",
	"shop": "<path d='M4 10h16v10H4z'/><path d='M3 10l2-5h14l2 5'/><path d='M9 20v-5h6v5'/>",
	"mission": "<path d='M6 21V4'/><path d='M6 5h11l-2 3.5L17 12H6'/>",
	"quest": "<path d='M7 3h9a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2z'/><path d='M9 8h6M9 12h6M9 16h3'/>",
	"codex": "<path d='M4 5a2 2 0 0 1 2-2h5v17H6a2 2 0 0 0-2 2z'/><path d='M20 5a2 2 0 0 0-2-2h-5v17h5a2 2 0 0 1 2 2z'/>",
	"trophy": "<path d='M8 4h8v5a4 4 0 0 1-8 0z'/><path d='M8 6H5a3 3 0 0 0 3 4M16 6h3a3 3 0 0 1-3 4'/><path d='M12 13v4M8 20h8M10 17h4'/>",
	"chart": "<path d='M4 20h16'/><path d='M7 20v-6M12 20V8M17 20v-9'/>",
	"gear": "<circle cx='12' cy='12' r='5.6'/><circle cx='12' cy='12' r='2.2'/><path d='M12 2.8v2.6M12 18.6v2.6M2.8 12h2.6M18.6 12h2.6M5.5 5.5l1.8 1.8M16.7 16.7l1.8 1.8M5.5 18.5l1.8-1.8M16.7 7.3l1.8-1.8' stroke-width='2.8'/>",
	"close": "<path d='M6 6l12 12M18 6L6 18'/>",
	"check": "<path d='M5 12.5l4.5 4.5L19 7'/>",
	"star": "<path d='M12 3.5l2.6 5.4 5.9.8-4.3 4.1 1 5.8L12 16.9l-5.2 2.7 1-5.8L3.5 9.7l5.9-.8z'/>",
	"star_fill": "<path fill='COLOR' d='M12 3.5l2.6 5.4 5.9.8-4.3 4.1 1 5.8L12 16.9l-5.2 2.7 1-5.8L3.5 9.7l5.9-.8z'/>",
	"coin": "<circle cx='12' cy='12' r='8'/><path d='M12 8v8M9.5 10.5h5M9.5 13.5h5'/>",
	"heart": "<path d='M12 20s-7-4.5-7-10a4 4 0 0 1 7-2.6A4 4 0 0 1 19 10c0 5.5-7 10-7 10z'/>",
	"lock": "<path d='M6 11h12v9H6z'/><path d='M8.5 11V8a3.5 3.5 0 0 1 7 0v3'/>",
	"home": "<path d='M4 11l8-7 8 7'/><path d='M6 10v10h12V10'/><path d='M10 20v-5h4v5'/>",
	"map": "<path d='M3 6l6-2 6 2 6-2v14l-6 2-6-2-6 2z'/><path d='M9 4v14M15 6v14'/>",
	"camera": "<path d='M4 8h4l2-3h4l2 3h4v11H4z'/><circle cx='12' cy='13' r='3.5'/>",
	"rotate_left": "<path d='M4 4v5h5'/><path d='M5 9a8 8 0 1 1-1 5'/>",
	"rotate_right": "<path d='M20 4v5h-5'/><path d='M19 9a8 8 0 1 0 1 5'/>",
	"zoom_in": "<circle cx='11' cy='11' r='6.5'/><path d='M16 16l4.5 4.5M8 11h6M11 8v6'/>",
	"zoom_out": "<circle cx='11' cy='11' r='6.5'/><path d='M16 16l4.5 4.5M8 11h6'/>",
	"sound": "<path d='M4 10h4l5-4v12l-5-4H4z'/><path d='M16 9a4 4 0 0 1 0 6M18.5 6.5a7.5 7.5 0 0 1 0 11'/>",
	"music": "<path d='M9 18V5l10-2v13'/><circle cx='6.5' cy='18' r='2.5'/><circle cx='16.5' cy='16' r='2.5'/>",
	"eye": "<path d='M2.5 12S6 5.5 12 5.5 21.5 12 21.5 12 18 18.5 12 18.5 2.5 12 2.5 12z'/><circle cx='12' cy='12' r='3'/>",
	"keyboard": "<path d='M3 7h18v11H3z'/><path d='M7 11h.01M11 11h.01M15 11h.01M7 14.5h10'/>",
	"hand": "<path d='M8 13V6.5a1.5 1.5 0 0 1 3 0V12M11 11V5a1.5 1.5 0 0 1 3 0v6M14 11V6.5a1.5 1.5 0 0 1 3 0V14a6 6 0 0 1-6 6h-1a5 5 0 0 1-4.3-2.5L4 14a1.5 1.5 0 0 1 2.6-1.5L8 14.5'/>",
	"pencil": "<path d='M4 20l1-4L16 5l3 3L8 19z'/><path d='M14 7l3 3'/>",
	"brush": "<path d='M14 4l6 6-7 7-6-6z'/><path d='M7 11l-3 3c-1 1 0 4-1 6 2-1 5 0 6-1l3-3'/>",
	"hammer": "<path d='M13 7l4-3 3 3-3 4z'/><path d='M14.5 9.5L5 19a1.5 1.5 0 0 0 2 2l9.5-9.5'/>",
	"block": "<path d='M12 3l8 4.5v9L12 21l-8-4.5v-9z'/><path d='M4 7.5l8 4.5 8-4.5M12 12v9'/>",
	"photo": "<path d='M4 5h16v14H4z'/><path d='M4 16l5-5 4 4 3-3 4 4'/><circle cx='15.5' cy='9' r='1.5'/>",
	"jump": "<path d='M12 20V5'/><path d='M6 11l6-6 6 6'/>",
	"back": "<path d='M19 12H5'/><path d='M11 6l-6 6 6 6'/>",
	"next": "<path d='M5 12h14'/><path d='M13 6l6 6-6 6'/>",
	"up": "<path d='M6 15l6-6 6 6'/>",
	"down": "<path d='M6 9l6 6 6-6'/>",
	"hint": "<path d='M9 18h6M10 21h4'/><path d='M12 3a6 6 0 0 0-3.5 10.9c.6.5 1 1.2 1 2.1h5c0-.9.4-1.6 1-2.1A6 6 0 0 0 12 3z'/>",
	"friend": "<circle cx='12' cy='8' r='3.5'/><path d='M5 20a7 7 0 0 1 14 0'/>",
	"people": "<circle cx='9' cy='8' r='3'/><path d='M3.5 19a5.5 5.5 0 0 1 11 0'/><circle cx='17' cy='9' r='2.5'/><path d='M15.5 14.2A5 5 0 0 1 21 19'/>",
	"save": "<path d='M5 4h11l3 3v13H5z'/><path d='M8 4v5h7V4M8 20v-6h8v6'/>",
	"door": "<path d='M5 21V4h10v17'/><path d='M3 21h18'/><path d='M12 12h.01'/><path d='M15 6h4v15'/>",
	"sparkle": "<path d='M12 3v5M12 16v5M3 12h5M16 12h5'/><path d='M7 7l2 2M15 15l2 2M17 7l-2 2M9 15l-2 2'/>",
	"flag": "<path d='M5 21V4'/><path d='M5 4h12l-2.5 4L17 12H5'/>",
	"globe": "<circle cx='12' cy='12' r='8.5'/><path d='M3.5 12h17'/><path d='M12 3.5c2.5 2.5 3.5 5.5 3.5 8.5s-1 6-3.5 8.5c-2.5-2.5-3.5-5.5-3.5-8.5s1-6 3.5-8.5z'/>",
	"learn": "<path d='M2.5 9L12 4.5 21.5 9 12 13.5z'/><path d='M6.5 11v4.5c1.5 1.5 3.5 2.2 5.5 2.2s4-.7 5.5-2.2V11'/><path d='M21.5 9v5'/>",
	"view": "<path d='M3 8V4h4M21 8V4h-4M3 16v4h4M21 16v4h-4'/><circle cx='12' cy='12' r='3'/>",
}

static var _cache := {}


static func has(icon_name: String) -> bool:
	return ICONS.has(icon_name)


static func names() -> Array:
	return ICONS.keys()


## 아이콘 그림. 없는 이름이면 null. px는 실제 화면 픽셀(글자 크기에 맞춰 부른다).
static func texture(icon_name: String, px: int = 24, color: Color = Color.BLACK) -> Texture2D:
	if not ICONS.has(icon_name):
		return null
	px = clampi(px, 8, 256)
	var key := "%s|%d|%s" % [icon_name, px, color.to_html(true)]
	if _cache.has(key):
		return _cache[key]
	var hex := "#" + color.to_html(false)
	var svg := (_HEAD % hex) + String(ICONS[icon_name]).replace("COLOR", hex) + _TAIL
	var img := Image.new()
	var err := img.load_svg_from_string(svg, float(px) / 24.0)
	if err != OK or img.is_empty():
		push_warning("아이콘을 그리지 못함: %s" % icon_name)
		return null
	if color.a < 1.0:
		# 반투명 색은 픽셀 알파에 곱한다(SVG 색에는 알파를 넣지 않음).
		for y in img.get_height():
			for x in img.get_width():
				var p := img.get_pixel(x, y)
				p.a *= color.a
				img.set_pixel(x, y, p)
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


## 설정(글자 크기·고대비)이 바뀌면 색이 달라지므로 굽는 그림을 비운다.
static func clear_cache() -> void:
	_cache.clear()
