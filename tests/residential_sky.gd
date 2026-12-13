extends SceneTree
## Check the independent clocks and geometry without changing hero or actor stats.
const Cobra = preload("res://scripts/flying_cobra.gd")
const Spout = preload("res://scripts/downspout.gd")
const View = preload("res://scripts/residential_sky_view.gd")

var failures: Array[String] = []
var checks := 0

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition and message not in failures: failures.append(message)

func _initialize() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/residential.json"))
	var cobras: Array = data.encounters.filter(func(spec): return spec.species == "flying-cobra")
	check(cobras.size() == 8 and data.downspouts.size() == 2,"Authored airborne enemy and hazard counts")
	check(View.prepare(),"Complete registered sprite pairs")
	for site in data.downspouts.size():
		var spec: Dictionary = data.downspouts[site]
		var pipe := Spout.new(spec,data.floor_y)
		check(pipe.mount == ["red","blue"][site],"Corner mount matches porch")
		check(pipe.outlet == Vector2([1783,6210][site],320),"Unchanged outlet")
		var original := View.mount_rect(pipe)
		check(original.has_point(pipe.outlet),"Mouth inside mount")
		var shifted := spec.duplicate(true)
		shifted.outlet[0] += 4600 if site == 0 else -4600
		var moved := Spout.new(shifted,data.floor_y)
		check(moved.mount == pipe.mount and View.mount_rect(moved).position-moved.outlet ==
			original.position-pipe.outlet,"Registration independent of world position")
	for hz in [30,60,120]:
		for spec in cobras:
			for side in [-1,1]: flight(spec,hz,side)
		for spec in data.downspouts: water(spec,hz,data.floor_y)
	print("Residential sky checks ",checks," failures ",failures)
	quit(0 if failures.is_empty() else 1)

func flight(spec: Dictionary, hz: int, side: int) -> void:
	var actor := Cobra.new(spec)
	var limits := Vector2(spec.patrol[0],spec.patrol[1])
	var target := actor.home+Vector2(side*50,-23)
	var camera := target.x-320
	var dt := 1.0/hz
	check(actor.shot_rects().is_empty() and not actor.take_hit(999),"Harmless entry")
	for i in hz*3:
		actor.step(dt,target,limits,camera)
		if actor.state == "brace": break
	check(actor.locked_target == target and actor.facing == side,"Face target before lock")
	var crossed := actor.home+Vector2(-side*175,-23)
	var ticks := 0
	while actor.state == "brace" and ticks < 2*hz:
		actor.step(dt,crossed,limits,camera)
		ticks += 1
	check(absf(ticks*dt-.9) < dt and actor.state == "volley","Full brace duration")
	check(actor.locked_target == target and actor.facing == side,"No tracking on crossover")
	var origin := actor.mouth()
	var releases := 0
	var hits := 0
	var misses := 0
	for i in 2*hz:
		if actor.released > releases:
			var shot: Dictionary = actor.globs.back()
			check(shot.pos == actor.mouth(),"Mouth origin")
			check(absf(actor.age-releases*.26) < dt+.0001,"Release cadence")
			check(shot.velocity.is_equal_approx(shot.pos.direction_to(target)*360),"Committed heading")
			releases += 1
		for shot in actor.globs:
			check((shot.pos-origin).distance_to(shot.velocity*shot.age)<.01,"Linear flight")
		hits += int(actor.consume_hit(Rect2(target-Vector2(13,23),Vector2(26,46))))
		misses += int(actor.hurts(Rect2(crossed-Vector2(13,23),Vector2(26,46))))
		actor.step(dt,crossed,limits,camera)
		if actor.state == "turn" or actor.state == "hover": break
	check(hits == 3 and actor.released == 3,"Three shots at old target")
	check(misses == 0 and actor.globs.is_empty(),"Clear new position")
	var turned := actor.state == "turn"
	for i in 2*hz:
		actor.step(dt,crossed,limits,camera)
		if actor.state == "turn": turned = true
		if actor.state == "brace": break
	check(turned and actor.facing == -side and actor.locked_target == crossed,"Recoil, turn, relock")
	check(not actor.take_hit(12) and actor.hp == 60,"Damageable hover")
	actor.step(dt,crossed,limits,camera+1100)
	check(actor.state == "recoil" and actor.locked_target == Vector2.ZERO,"Clipping cancels")
	actor.set_suspended(true)
	var clock := actor.clock
	actor.step(3,crossed,limits,camera)
	check(actor.clock == clock and not actor.body_rect().has_area(),"Sleep freezes")
	actor.set_suspended(false)
	for i in 2*hz:
		actor.step(dt,crossed,limits,camera)
		if actor.state == "brace": break
	check(actor.age == 0 and actor.state == "brace" and actor.hp == 60,"Fresh warning, same health")
	check(actor.take_hit(60) and not actor.take_hit(1),"Single lethal hit")
	for i in hz: actor.step(dt,crossed,limits,camera)
	check(actor.state == "remains" and actor.feet.y == actor.home.y and actor.shot_rects().is_empty(),"Grounded wreck")

func water(spec: Dictionary, hz: int, lane: float) -> void:
	var spout := Spout.new(spec,lane)
	var camera := spout.outlet.x-320
	var seen := {}
	var bottom := Rect2(spout.outlet.x-13,lane-46,26,46)
	for i in hz*5:
		spout.step(1.0/hz,camera)
		seen[spout.state] = true
		for y in range(int(spout.outlet.y),int(lane),5):
			var touching := y+1 > spout.top_y and y < spout.tip_y and spout.state in ["pour","drain"]
			check(spout.hurts(Rect2(spout.outlet.x,y,1,1)) == touching,"Only visible water hurts")
		check(not spout.hurts(Rect2(spout.outlet.x+16,lane-46,26,46)),"Column outside edge safe")
		if spout.state == "drip": check(not spout.hurts(bottom),"Warning harmless")
		if spout.state == "pour" and spout.age > spout.FALL: check(spout.hurts(bottom),"Full column hurts")
	check(seen.size() == 4,"All water phases")
	spout.step(1.0/hz,camera+1200)
	check(spout.age == 0 and spout.state == "dry" and not spout.hurts(bottom),"Offscreen dry")
