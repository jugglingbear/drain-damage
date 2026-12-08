extends RefCounted
## Each set bit is one bank, from the far wall towards the camera.
const DURATION := 10.0
const PERIOD := .70
const FLIGHT := .65
const TARGET_X := 840.0
const EDGES := [205.0,295.0,365.0,455.0]
const CENTERS := [263.0,330.0,397.0]

static func schedule(rng: RandomNumberGenerator) -> Array[int]:
	var heavy: Array[int] = [1,2,3,4,5,6,7]
	for i in range(heavy.size()-1,0,-1):
		var j := rng.randi_range(0,i)
		var swap := heavy[i]
		heavy[i] = heavy[j]
		heavy[j] = swap
	var columns: Array[int] = []
	for i in heavy.size():
		columns.append(heavy[i])
		# Never put a floater in the only clear lane of either neighboring bite.
		var lanes := [1,2,4]
		for j in range(i,mini(i+2,heavy.size())):
			lanes.erase(7 ^ heavy[j])
		columns.append(lanes[rng.randi_range(0,lanes.size()-1)])
	return columns

static func launch(boss: RefCounted) -> void:
	var column: int = boss.spawned
	var mask: int = boss.barrage_columns[column]
	var heavy := column%2 == 0
	var lane := 0
	while lane < 3:
		if not (mask & (1 << lane)):
			lane += 1
			continue
		# Adjacent punctures share a single floor cutout and support test. Otherwise
		# straddling the join would leave the rider standing over empty space.
		var first := lane
		var run := 0
		while lane < 3 and (mask & (1 << lane)):
			run |= 1 << lane
			lane += 1
		var rect := Rect2(TARGET_X-74,EDGES[first],148,EDGES[lane]-EDGES[first])
		if not heavy: rect = Rect2(TARGET_X-28,CENTERS[first]-17,56,34)
		boss.emit_hazard("incoming",rect,Vector2.ZERO,0,(column/2)%6)
		var item: Dictionary = boss.hazards.back()
		item.barrage_mask = run
		item.heavy = heavy
		item.flight_age = 0.0
		item.first_piece = (run & -run) == (mask & -mask)

static func advance(boss: RefCounted, item: Dictionary, speed: float, dt: float) -> void:
	var before := float(item.flight_age)
	item.flight_age = before+dt
	if item.kind == "incoming":
		if item.flight_age+1e-8 < FLIGHT: return
		item.kind = "hole" if item.heavy else "float"
		item.velocity = Vector2(-speed,0)
		if item.heavy: item.front_bite = true
		if item.first_piece:
			boss.barrage_impacts += 1
			boss.barrage_heavy = item.heavy
	var travel := maxf(0,item.flight_age-FLIGHT)-maxf(0,before-FLIGHT)
	item.rect.position += item.velocity*travel
