class_name TownLayout
## 3.11.1(docs/expansion/PLAN_P.md §2) 마인드 타운 배치: 광장 → 배움터 일곱 곳(바퀴살 길) → 둘레길 →
## 바깥 일곱 곳(나들이 길). 배움터와 바깥 장소가 번갈아 놓여 서로 가리지 않고, 장소마다 땅 색과 길 표지가 있다.
## 각도는 나침반 각도(북쪽 0°, 시계 방향, 북쪽은 -z)이고, 자리는 at(각도, 거리)로 구한다.

const HALL_R := 23.0
const RING_R := 17.6
const RING_HALF := 1.0
const TRAIL_HALF := 1.1
const COURT_R := 6.6
const CLEAR_R := 4.6
const HALLS := ["math", "digital", "science", "library", "museum", "workshop", "english"]
## 바깥 장소: id -> [각도, 땅 색, 공터 중심 거리, 길 끝 거리]. 문 넷은 30m(탐험 길 입구 규칙 20~30m), 내 집·항구·기차역·타임머신 정류장은 크기에 맞춰 더 바깥.
const PLACES := {
	"adventure": [25.714, "#d9cdee", 30.0, 27.2],
	"home": [77.143, "#efcfb4", 33.2, 30.0],
	"harbor": [128.571, "#ecdfb2", 30.6, 29.6],
	"seashore": [180.0, "#f1e4b5", 30.0, 27.2],
	"maker": [231.429, "#c7e8de", 30.0, 27.2],
	"station": [282.857, "#cfd0c9", 31.4, 30.4],
	"forest": [334.286, "#bcd98f", 30.0, 27.2],
	# 3.12.0(J1): 역사 박물관 뒤 남남서쪽 바깥. 바닷가 문(180°)과 10m쯤 떨어지게 195°·34.5m에 둔다(울타리 40.5m 안).
	# 일곱 배움터 사이 빈 자리는 모두 차서, 둘레길에서 나오는 나들이 길 앞쪽은 박물관 앞마당 가장자리를 지난다(BEHIND_HALL).
	"timeport": [195.0, "#d7e3de", 34.5, 31.0],
	# 3.12.1: 수학 회관 뒤 북북서쪽 바깥(박물관 뒤 타임머신 정류장과 같은 꼴). 숲길 문(334°)과 9m쯤 떨어진다(울타리 40.5m 안).
	# 구름 마을 열기구는 여기서만 떠난다. 나들이 길 앞쪽은 수학 회관 앞마당 가장자리를 지난다(BEHIND_HALL).
	"balloonport": [349.3, "#e3dcf7", 34.5, 31.0],
	# 3.15.0(U1): 디지털 센터 뒤 북동쪽 바깥(다른 뒤편 정류장과 같은 꼴). 모험 문(25.7°)과 9m쯤 떨어진다(울타리 40.5m 안).
	"tunnelport": [40.714, "#d8cdbb", 34.5, 31.0],
}
## 배움터 뒤에 있어 나들이 길 앞쪽이 그 배움터 앞마당을 지나는 바깥 장소(시험이 이 장소는 앞마당 밖 길을 본다)
const BEHIND_HALL := {
	"timeport": "museum",
	"balloonport": "math",
	"tunnelport": "digital",
}


## 나침반 각도의 바깥쪽 방향(땅 위 단위 벡터).
static func dir(theta_deg: float) -> Vector3:
	var t := deg_to_rad(theta_deg)
	return Vector3(sin(t), 0, -cos(t))


## 바깥쪽을 볼 때 오른쪽 방향.
static func side(theta_deg: float) -> Vector3:
	var t := deg_to_rad(theta_deg)
	return Vector3(cos(t), 0, sin(t))


static func at(theta_deg: float, r: float, lateral := 0.0) -> Vector3:
	return dir(theta_deg) * r + side(theta_deg) * lateral


static func angle_of(p: Vector3) -> float:
	return fposmod(rad_to_deg(atan2(p.x, -p.z)), 360.0)


## 배움터 각도(일곱 곳을 같은 간격으로).
static func hall_angle(fid: String) -> float:
	var i := HALLS.find(fid)
	return 360.0 * float(maxi(i, 0)) / float(HALLS.size())


static func place_angle(id: String) -> float:
	return float(PLACES[id][0])
