extends SceneTree
const Scheduler = preload("res://scripts/residential_encounters.gd")
var checks := 0
var failures: Array[String] = []

func _initialize() -> void: call_deferred("run")
func require(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		push_error(message)

func exercise(data: Dictionary, spec: Dictionary, hz: int) -> void:
	var layout: Dictionary = data.duplicate(true)
	layout.encounters = [spec]
	var scheduler = Scheduler.new()
	var label: String = spec.species+"/"+str(hz)
	require(scheduler.configure(layout,"normal",42),label+" configure")
	var x := float(spec.trigger)+60
	var hero := Rect2(x-13,float(data.floor_y)-46,26,46)
	var camera := x-320
	scheduler.tick(.1,hero,0)
	require(scheduler.actors.is_empty(),label+" offscreen perch admitted")
	scheduler.tick(.1,hero,camera)
	require(scheduler.actors.size() == 1,label+" visible admission")
	if scheduler.actors.is_empty(): return
	var actor = scheduler.actors[0]
	require(actor.feet == Vector2(spec.arrival.source[0],spec.arrival.source[1]),label+" perch teleported")
	require(not actor.hurts(actor.footprint_rect()),label+" dormant perch causes contact")
	hero.position.x = float(spec.arrival.home[0])-13
	camera = hero.get_center().x-320
	var phases := {}
	var early_contact := false
	var lane_contact := false
	var return_contact := false
	var minimum_scale: float = actor.scale_factor
	var maximum_scale := minimum_scale
	for frame in hz*4:
		scheduler.tick(1.0/hz,hero,camera)
		phases[actor.state] = true
		if spec.species != "rainsnake" or actor.state not in ["pursue","turn"]:
			require(actor.feet.x >= float(spec.patrol[0]) and actor.feet.x <= float(spec.patrol[1]),label+" escaped patrol")
		minimum_scale = minf(minimum_scale,actor.scale_factor)
		maximum_scale = maxf(maximum_scale,actor.scale_factor)
		if actor.state == "warning": early_contact = early_contact or actor.hurts(actor.footprint_rect())
		if actor.state == "launch" and actor.age < actor.LANE_ENTRY:
			early_contact = early_contact or actor.hurts(actor.footprint_rect())
		if actor.state in ["outbound","landing","pursue"]: lane_contact = lane_contact or actor.hurts(hero)
		if actor.state == "returning": return_contact = return_contact or actor.hurts(actor.footprint_rect())
		if frame == hz:
			var age: float = actor.age
			var feet: Vector2 = actor.feet
			scheduler.tick(1,hero,camera,true)
			require(actor.age == age and actor.feet == feet,label+" pause advanced flight")
	require(phases.has("warning") and lane_contact and not early_contact,label+" warning/lane contact phases")
	if spec.species == "rattlerang":
		require(phases.has("outbound") and phases.has("returning") and phases.has("recuperate") and return_contact,
			label+" missing dangerous return or rest")
	else:
		require(phases.has("launch") and phases.has("landing") and phases.has("pursue") \
			and is_equal_approx(minimum_scale,actor.PERCH_SCALE) and maximum_scale == 1,
			label+" missing growth and pursuit")
	require(actor.take_hit(10000),label+" lethal hit")
	for frame in hz: scheduler.tick(1.0/hz,hero,camera)
	require(actor.dead and actor.feet.y == float(data.floor_y) and not actor.hurts(hero),label+" death support/contact")
	require(scheduler.ledger[actor.id] == "retired",label+" death ledger")
	scheduler.reset("residential-start")
	require(scheduler.actors.is_empty() and scheduler.ledger[spec.id] == "pending",label+" retry")
	var invalid: Dictionary = layout.duplicate(true)
	invalid.encounters[0].arrival.source[1] = 90
	require(not Scheduler.new().configure(invalid,"normal",42),label+" clipped perch accepted")
	invalid = layout.duplicate(true)
	invalid.encounters[0].arrival.source[0] = float(spec.patrol[1])+1
	require(not Scheduler.new().configure(invalid,"normal",42),label+" perch outside reserved flight accepted")

func run() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/residential.json"))
	for spec: Dictionary in data.encounters:
		if spec.species not in ["rattlerang","rainsnake"]: continue
		for hz in [30,60,120]: exercise(data,spec.duplicate(true),hz)
	print(JSON.stringify({"checks":checks,"failures":failures}))
	quit(0 if failures.is_empty() else 1)
