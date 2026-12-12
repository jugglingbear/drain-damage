extends SceneTree
## Public-step regression for the initial authored dive and subsequent target reacquisition.
const Actor = preload("res://scripts/residential_air_actor.gd")
var checks := 0
var failures: Array[String] = []

func _initialize() -> void: call_deferred("run")
func require(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		push_error(message)

func hero(center: Vector2) -> Rect2: return Rect2(center-Vector2(13,23),Vector2(26,46))

func cycle(actor: RefCounted, target: Vector2, bounds: Vector2, camera: float, hz: int,
		initial := false, move_after_lock := false) -> Dictionary:
	var dt := 1.0/hz
	var phases := {}
	var hit := false
	var moved_hit := false
	var started := false
	var complete := false
	var elapsed := 0.0
	var moved := target+Vector2(350,-120)
	for frame in hz*7:
		var sample := target
		if move_after_lock and started and (actor.state != "warning" or actor.age >= .6): sample = moved
		var previous: String = actor.state
		actor.step(dt,sample,bounds,camera)
		if actor.state == "warning": started = true
		if started:
			elapsed += dt
			phases[previous] = float(phases.get(previous,0))+dt
			hit = hit or actor.hurts(hero(target))
			moved_hit = moved_hit or actor.hurts(hero(moved))
			if initial:
				require(actor.feet.x >= bounds.x and actor.feet.x <= bounds.y,"Initial attack escaped authored patrol")
		if started and actor.state == "recuperate":
			complete = true
			break
	require(started and complete,"Attack failed to complete at "+str(target))
	for phase in ["warning","outbound","returning"]:
		var expected: float = {"warning":1.2,"outbound":.72,"returning":.85}[phase]
		require(absf(float(phases.get(phase,0))-expected) <= dt*1.1,"Changed "+phase+" duration at "+str(hz))
	require(hit,"Attack missed stationary target "+str(target)+" at "+str(hz))
	if move_after_lock: require(not moved_hit,"Attack tracked target after warning snapshot")
	return {"hit":hit,"complete":complete,"elapsed":elapsed}

func exercise(spec: Dictionary, hz: int) -> void:
	var actor = Actor.new(spec)
	var bounds := Vector2(spec.patrol[0],spec.patrol[1])
	var center := Vector2(spec.arrival.home[0],spec.arrival.home[1]-23)
	var camera: float = actor.source.x-480
	var dt := 1.0/hz
	require(not actor.repeat_attacks,"Fresh actor retained repeat mode")
	require(actor.WARNING == 1.2 and actor.OUT == .72 and actor.RETURN == .85 and actor.REST == .8,
		"Initial timing constants changed")
	for frame in hz*2: actor.step(dt,center+Vector2(250,0),bounds,camera)
	require(actor.state == "perch","First attack ignored patrol trigger")
	# A fresh actor removes the intentional movement prediction from the stationary trigger fixture.
	actor = Actor.new(spec)
	cycle(actor,center,bounds,camera,hz,true)
	require(actor.repeat_attacks,"First completed return did not enable repeats")
	for side in [-1,1]:
		for elevation in [0,-150]:
			var target := center+Vector2(side*250,elevation)
			cycle(actor,target,bounds,camera,hz)
			require(actor.repeat_attacks,"Repeat cycle lost reacquisition")
	cycle(actor,center+Vector2(-250,-100),bounds,camera,hz,false,true)
	# Only part of the source sprite remains visible; repeats must not require full warning enclosure.
	cycle(actor,center+Vector2(250,-80),bounds,actor.source.x+20,hz)
	actor.step(dt,center+Vector2(250,0),bounds,actor.source.x+1500)
	require(not actor.repeat_attacks,"Fully offscreen encounter retained repeat mode")
	for frame in hz*3: actor.step(dt,center+Vector2(250,0),bounds,camera)
	require(actor.state == "perch" and not actor.repeat_attacks,"Reentry bypassed ordinary detection")
	for frame in hz*4:
		actor.step(dt,center,bounds,camera)
		if actor.state == "outbound": break
	require(actor.state == "outbound","Reentry no longer accepts ordinary patrol target")
	for frame in ceili(hz*.25): actor.step(dt,center,bounds,camera)
	var flight_position: Vector2 = actor.feet
	actor.step(dt,center,bounds,actor.source.x+1500)
	require(actor.state == "returning" and not actor.repeat_attacks,"Offscreen flight did not abort targeting")
	require(actor.feet.distance_to(flight_position) < 80,"Offscreen flight snapped to perch")
	require(not actor.hurts(hero(actor.feet)),"Aborted return remained dangerous")
	for frame in hz*2: actor.step(dt,center+Vector2(250,0),bounds,actor.source.x+1500)
	require(actor.feet == actor.source and not actor.repeat_attacks,"Aborted flight failed to return harmlessly")
	for frame in hz*3: actor.step(dt,center+Vector2(250,0),bounds,camera)
	require(actor.state == "perch","Aborted-flight reentry ignored ordinary detection")
	require(actor.take_hit(10000),"Lethal hit failed")
	for frame in hz*4: actor.step(dt,center,bounds,camera)
	require(actor.dead and not actor.hurts(hero(actor.feet)) and not actor.body_rect().has_area(),
		"Dead actor reacquired or caused contact")
	var reset = Actor.new(spec)
	require(not reset.repeat_attacks and reset.hp == reset.max_hp and reset.feet == reset.source,
		"Reset retained encounter state")

func run() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/residential.json"))
	var found := false
	for spec: Dictionary in data.encounters:
		if spec.species != "rattlerang": continue
		found = true
		for hz in [30,60,120]: exercise(spec,hz)
	require(found,"No authored Rattlerang fixture")
	print(JSON.stringify({"checks":checks,"failures":failures}))
	quit(0 if failures.is_empty() else 1)
