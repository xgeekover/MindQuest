extends RefCounted
## 3D 보스 마당 피하기 구간을 대신 해 보는 단순한 봇(테스트 전용, W5).
## 떨어지는 공은 그림자에서 마당 가운데 쪽으로 비키고, 굴러오는 공은 오는 길에서 옆으로 비킨다(가까우면 뛴다).
## "잘하는 아이라면 거의 안 맞을 수 있다"(공정함)를 확인하는 데 쓴다. 돌려주는 값 {wish: Vector3, jump: bool}


static func input(arena: BossYardArena, motor: VoxelMotor) -> Dictionary:
	var p := Vector2(motor.pos.x, motor.pos.z)
	var wish := Vector2.ZERO
	var jump := false
	for b in arena.balls:
		var bp := Vector2((b["p"] as Vector3).x, (b["p"] as Vector3).z)
		if String(b["kind"]) == "drop":
			var d := p - bp
			if d.length() < 1.5:
				var away := d.normalized() if d.length() > 0.05 else (arena.center - p).normalized().orthogonal()
				# 둘레에 붙으면 가운데 쪽으로 돌려 비킨다
				if p.distance_to(arena.center) > arena.radius - 2.5:
					away = (away + (arena.center - p).normalized()).normalized()
				wish += away
		else:
			var dir: Vector2 = b["dir"]
			var rel := p - bp
			var along := rel.dot(dir)
			var side := rel.dot(dir.orthogonal())
			if along > -0.5 and along < 4.0 and absf(side) < 1.2:
				var s := 1.0 if side >= 0.0 else -1.0
				if p.distance_to(arena.center) > arena.radius - 2.5:
					s = 1.0 if (arena.center - p).dot(dir.orthogonal()) >= 0.0 else -1.0
				wish += dir.orthogonal() * s
				if along < 1.0 and motor.on_floor:
					jump = true
	if wish.length() > 1.0:
		wish = wish.normalized()
	return {"wish": Vector3(wish.x, 0, wish.y), "jump": jump}
