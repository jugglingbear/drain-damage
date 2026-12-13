extends SceneTree
## Observe patrol, two locks beyond the old reservation, and a full reversal.
const Cobra = preload("res://scripts/flying_cobra.gd")
var failures: Array[String] = []

func check(ok: bool, reason: String) -> void:
	if not ok and reason not in failures: failures.append(reason)

func _initialize() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/residential.json"))
	var spec: Dictionary = data.encounters.filter(func(e): return e.id == "residential-flying-cobra-01")[0]
	for hz in [30,60,120]:
		exercise(spec,hz)
	print("Cobra pursuit failures ",failures)
	quit(0 if failures.is_empty() else 1)

func exercise(spec: Dictionary, hz: int) -> void:
	var actor := Cobra.new(spec)
	var bounds := Vector2(spec.patrol[0],spec.patrol[1])
	actor.terrain_limits = Vector2(932,6812)
	var dt := 1.0/hz
	var left := actor.source.x
	var right := left
	var rise := actor.source.y
	var fall := rise
	for tick in hz*4:
		actor.step(dt,actor.home-Vector2(490,23),bounds,actor.home.x-510)
		if not actor.active: continue
		left = minf(left,actor.feet.x)
		right = maxf(right,actor.feet.x)
		rise = minf(rise,actor.feet.y)
		fall = maxf(fall,actor.feet.y)
		check(not actor.alerted and actor.feet.x >= bounds.x and actor.feet.x <= bounds.y,"Early pursuit")
	check(right-left >= 50 and fall-rise >= 20,"No two-axis patrol")
	var target := actor.home+Vector2(100,-23)
	for side in [1,1,-1]:
		var struck := false
		var warned := 0
		var recovery := false
		for i in hz*12:
			actor.step(dt,target,bounds,target.x-320)
			if actor.state == "brace":
				warned += 1
				check(actor.locked_target == target,"Stale lock")
			if actor.state in ["volley","recoil"] and actor.hurts(Rect2(target-Vector2(13,23),Vector2(26,46))):
				struck = true
			if actor.state == "recoil" and struck and warned > 0:
				recovery = true
				break
		check(struck and recovery and absf(warned*dt-.9)<.001,"Pursuit/lock failed at "+str(hz))
		# Move the next target outside both the initial reservation and the previous reach.
		target.x += 370*side
	check(actor.feet.x > bounds.y+500,"Still leashed to spawn")
	for tick in hz*6:
		actor.step(dt,target,bounds,target.x-320)
		if actor.state == "brace": break
	check(actor.facing == -1 and actor.locked_target == target,"Did not reverse")
	check(Cobra.IDLE == .25*.75 and Cobra.WARNING == .9,"Wrong idle/windup duration")
