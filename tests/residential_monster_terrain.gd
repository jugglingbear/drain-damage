extends SceneTree
## Actual scheduler/actor motion across the authored street terrain.
const Scheduler = preload("res://scripts/residential_encounters.gd")
const Works = preload("res://scripts/residential_works.gd")
var checks := 0
var failures: Array[String] = []

func _initialize() -> void: call_deferred("run")

func require(ok: bool, message: String) -> void:
	checks += 1
	if not ok and message not in failures: failures.append(message)

func step(scheduler: RefCounted, x: float, hz: int) -> void:
	var floor_y := float(scheduler.contract.floor_y)
	scheduler.tick(1.0/hz,Rect2(x-13,floor_y-46,26,46),clampf(x-320,0,6920))
	for record: Dictionary in scheduler._records:
		var actor: RefCounted = record.actor
		if actor.dead or actor.suspended: continue
		var floor_at := Works.floor_at(scheduler.contract.geometry,actor.feet.x,floor_y)
		if actor.feet.y < floor_at-1: continue
		var body: Rect2 = actor.footprint_rect()
		for pit: Array in scheduler.contract.geometry.pits:
			require(body.end.x <= pit[0]+.01 or body.position.x >= pit[1]-.01,
				str(record.spec.species)+" crossed unsupported trench")
		if not scheduler.car_destroyed:
			var car_x := float(scheduler.contract.geometry.car_x)
			require(body.end.x <= car_x+.01 or body.position.x >= car_x+Works.CAR_WIDTH-.01,
				str(record.spec.species)+" entered intact car")

func run() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/residential.json"))
	for mode in ["easy","normal","hard"]:
		for hz in [30,60,120]:
			var scheduler = Scheduler.new()
			require(scheduler.configure(data,mode,42),"Authored terrain configuration")
			var x := 180.0
			while x < 7440:
				step(scheduler,x,hz)
				x += 240.0/hz
			require(scheduler.actors.size() == data.encounters.size(),"All terrain admissions "+mode+str(hz))
			while x > 180:
				step(scheduler,x,hz)
				x -= 240.0/hz
			var hose: Dictionary
			for spec: Dictionary in scheduler._specs:
				if spec.id == "residential-hose-beast-02": hose = spec
			var blocked: Vector2 = scheduler._chase_limits(hose)
			require(is_equal_approx(blocked.y,6840-28),"Car stops complete hose footprint")
			scheduler.car_destroyed = true
			require(scheduler._chase_limits(hose).y > 6840+Works.CAR_WIDTH,"Destroyed car opens pursuit")
			scheduler.reset()
			require(not scheduler.car_destroyed,"Retry restores car barrier")
	# Hold the hero across each barrier long enough for a real pursuer to reach its boundary.
	for hz in [30,60,120]:
		var single: Dictionary = data.duplicate(true)
		var hose_spec: Dictionary = data.encounters.filter(
			func(spec): return spec.id == "residential-hose-beast-02")[0].duplicate(true)
		single.encounters = [hose_spec]
		var chase = Scheduler.new()
		require(chase.configure(single,"normal",42),"Barrier chase configuration")
		for frame in hz*3: step(chase,6630,hz)
		require(chase.actors.size() == 1,"Barrier chase admission")
		if chase.actors.is_empty(): continue
		var pursuer = chase.actors[0]
		for frame in hz*15: step(chase,7100,hz)
		require(pursuer.feet.x > 6750,"Intact car boundary reached by actual pursuit")
		chase.car_destroyed = true
		for frame in hz*8: step(chase,7200,hz)
		require(pursuer.feet.x > 6840+Works.CAR_WIDTH+28,"Actual pursuit crosses destroyed car footprint")
		# Approach the early trench from the right with the same preserved actor.
		pursuer.feet.x = 1100
		for frame in hz*12: step(chase,700,hz)
		require(pursuer.feet.x >= 932-.01 and pursuer.feet.x < 1000,
			"Actual pursuit stops with full footprint at trench edge")
	# Move an actual admitted Plug over both slopes; authored patrol is unchanged in production.
	var solo: Dictionary = data.duplicate(true)
	solo.encounters = [data.encounters[0].duplicate(true)]
	solo.geometry.buckles = [1100]
	var slope = Scheduler.new()
	require(slope.configure(solo,"normal",42),"Buckle fixture")
	var lifted := false
	var moved := false
	var previous := 0.0
	for frame in 1200:
		step(slope,1500 if frame > 300 else 620,60)
		if slope.actors.is_empty(): continue
		var actor = slope.actors[0]
		var expected := Works.floor_at(solo.geometry,actor.feet.x,float(solo.floor_y))
		require(is_equal_approx(actor.feet.y,expected),"Plug feet follow triangular floor")
		lifted = lifted or expected < float(solo.floor_y)-10
		moved = moved or (previous != 0 and absf(actor.feet.x-previous) > .1)
		previous = actor.feet.x
	require(lifted and moved,"Actual moving buckle witness")
	print(JSON.stringify({"checks":checks,"failures":failures}))
	quit(0 if failures.is_empty() else 1)
