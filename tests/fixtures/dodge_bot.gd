extends RefCounted
## 보스 방 피하기 구간을 대신 해 보는 단순한 봇(테스트 전용).
## 굴러오는 공은 제자리에서 알맞은 때 뛰어넘고, 떨어지는 공은 그림자에서 넓은 쪽으로 비킨다.
## "잘하는 아이라면 하나도 안 맞을 수 있다"(공정함)를 확인하는 데 쓴다.


static func bits(arena: BossArena, motor: PlatformerMotor) -> int:
	var out := 0
	var p: Vector2 = motor.pos
	# 떨어지는 공: 그림자에서 1.3칸 넘게 떨어질 때까지 넓은 쪽으로
	for b in arena.balls:
		if String(b["kind"]) != "drop":
			continue
		var dx := p.x - float(b["x"])
		if absf(dx) < 1.3:
			var room_left := float(b["x"]) - arena.left_x
			var room_right := arena.right_x - float(b["x"])
			if absf(dx) < 0.05:
				out |= PlatformerMotor.IN_RIGHT if room_right > room_left else PlatformerMotor.IN_LEFT
			else:
				out |= PlatformerMotor.IN_RIGHT if dx > 0.0 else PlatformerMotor.IN_LEFT
			if room_left < 1.6 and dx <= 0.0:
				out = (out & ~PlatformerMotor.IN_LEFT) | PlatformerMotor.IN_RIGHT
			if room_right < 1.6 and dx >= 0.0:
				out = (out & ~PlatformerMotor.IN_RIGHT) | PlatformerMotor.IN_LEFT
	# 굴러오는 공: 앞으로 1.2칸 안에 오면 제자리에서 뛴다
	for b in arena.balls:
		if String(b["kind"]) != "roll":
			continue
		var ahead := float(b["x"]) - p.x
		if ahead > 0.0 and ahead < 1.2 and motor.on_ground:
			out |= PlatformerMotor.IN_JUMP_PRESSED | PlatformerMotor.IN_JUMP_HELD
	if not motor.on_ground:
		out |= PlatformerMotor.IN_JUMP_HELD
	return out
