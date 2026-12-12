extends SceneTree
const Scheduler = preload("res://scripts/residential_encounters.gd")
var world_width := 960.0
var floor_y := 456.0
var checks := 0
var failures: Array[String] = []
func _initialize() -> void: call_deferred("run")
func require(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		push_error(message)
func hero(x: float) -> Rect2: return Rect2(x-13,floor_y-46,26,46)
func camera(x: float) -> float: return clampf(x-320,0,world_width-960)
func run() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/residential.json"))
	world_width = float(data.width)
	floor_y = float(data.floor_y)
	require(Scheduler.new().configure(data,"normal",42),"Authored mixed layout rejected")
	# Historical single-actor lifecycle fixtures stay independent of later authored encounters.
	data.encounters = [data.encounters[0].duplicate(true)]
	var home_x := float(data.encounters[0].arrival.home[0])
	var safe_x := float(data.encounters[0].trigger)+20
	for difficulty in ["easy","normal","hard"]:
		for hz in [30,60,120]:
			var scheduler = Scheduler.new()
			require(scheduler.configure(data,difficulty,42),"Actual layout rejected: "+scheduler.configuration_error)
			scheduler.tick(1,hero(180),camera(180))
			require(scheduler.actors.is_empty(),"Arrival quiet zone admitted actor")
			scheduler.tick(1,hero(safe_x),0)
			require(scheduler.actors.is_empty(),"Offscreen home admitted actor")
			scheduler.tick(1,hero(home_x-50),camera(home_x-50))
			require(scheduler.actors.is_empty(),"Unsafe hero proximity admitted actor")
			scheduler.tick(1,hero(1800),camera(1800))
			require(scheduler.actors.is_empty(),"Visible source admitted actor")
			scheduler.tick(1,hero(safe_x),camera(safe_x),true)
			require(scheduler.actors.is_empty(),"Pause admitted actor")
			scheduler.tick(1.0/hz,hero(safe_x),camera(safe_x))
			require(scheduler.actors.size() == 1,"Safe entry failed")
			if scheduler.actors.is_empty(): continue
			var actor = scheduler.actors[0]
			require(actor.feet == Vector2(data.encounters[0].arrival.source[0],data.encounters[0].arrival.source[1]) and not actor.active,"Entry teleported or armed early")
			var before: Vector2 = actor.feet
			scheduler.tick(1,hero(safe_x),camera(safe_x),true)
			require(actor.feet == before,"Pause advanced entry")
			for frame in ceili(hz*(float(data.encounters[0].arrival.duration)+1)): scheduler.tick(1.0/hz,hero(safe_x),camera(safe_x))
			require(actor.active and scheduler.actors.size() == 1,"Entry failed or duplicated")
			require(actor.feet.x >= 1080 and actor.feet.x <= 1920,"Actor escaped patrol")
			var seeded_feet: Vector2 = actor.feet
			require(actor.take_hit(1000),"Lethal hit failed")
			scheduler.tick(1,hero(safe_x),camera(safe_x))
			require(scheduler.ledger[actor.id] == "retired" and scheduler.actors.size() == 1,"Death lost remains or budget")
			for frame in 3: scheduler.tick(1,hero(800),camera(800))
			require(scheduler.actors.size() == 1 and actor.dead,"Backtrack resurrected slot")
			scheduler.reset("residential-start")
			require(scheduler.actors.is_empty(),"Retry retained remains")
			scheduler.tick(1.0/hz,hero(safe_x),camera(safe_x))
			for frame in ceili(hz*(float(data.encounters[0].arrival.duration)+1)): scheduler.tick(1.0/hz,hero(safe_x),camera(safe_x))
			require(scheduler.actors[0].feet.is_equal_approx(seeded_feet),"Retry changed seeded movement")
			# Expiry only retires unissued slots; an active visible actor is never timed out.
			scheduler.tick(1,hero(2300),camera(2300))
			require(scheduler.actors.size() == 1 and not scheduler.actors[0].dead,"End window removed living actor")
			scheduler.reset()
			scheduler.tick(1,hero(2300),camera(2300))
			scheduler.tick(1,hero(safe_x),camera(safe_x))
			require(scheduler.actors.is_empty(),"Expired pending slot returned on backtrack")
	var guarded = Scheduler.new()
	require(guarded.configure(data,"normal",42),"Guard fixture configure failed")
	guarded.tick(0.01,hero(safe_x),camera(safe_x))
	guarded.tick(float(data.encounters[0].arrival.duration)+1,hero(home_x),camera(home_x))
	require(not guarded.actors[0].active and not guarded.actors[0].hurts(hero(home_x)),
		"Hero arriving during entrance was damaged by activation")
	var held_feet: Vector2 = guarded.actors[0].feet
	guarded.tick(0.1,hero(home_x),camera(home_x))
	require(guarded.actors[0].feet == held_feet,"Blocked entrance teleported")
	guarded.tick(0.01,hero(safe_x),camera(safe_x))
	require(guarded.actors[0].active,"Clear entrance never activated")
	var capped: Dictionary = data.duplicate(true)
	var second: Dictionary = capped.encounters[0].duplicate(true)
	second.id = "second"
	capped.encounters.append(second)
	var budgeted = Scheduler.new()
	require(budgeted.configure(capped,"normal",42),"Two-slot budget fixture rejected")
	budgeted.tick(0.01,hero(safe_x),camera(safe_x))
	budgeted.tick(10,hero(safe_x),camera(safe_x))
	require(budgeted.actors.size() == 1 and budgeted.ledger.second == "pending","Entry or living actor exceeded cap")
	budgeted.actors[0].take_hit(1000)
	budgeted.tick(0.01,hero(safe_x),camera(safe_x))
	require(budgeted.actors.size() == 2 and budgeted.actors[0].dead,"Dead remains incorrectly consumed actor cap")
	var warning = Scheduler.new()
	require(warning.configure(data,"normal",42),"Warning fixture configure failed")
	warning.tick(.01,hero(safe_x),camera(safe_x))
	warning.tick(3,hero(safe_x),camera(safe_x))
	var challenger = warning.actors[0]
	for frame in 120:
		warning.tick(1.0/60,hero(challenger.feet.x-120),camera(challenger.feet.x-120))
		if challenger.state == "brace": break
	require(challenger.state == "brace","Visible actor did not warn")
	warning.tick(.5,hero(challenger.feet.x-120),camera(challenger.feet.x-120))
	var warning_age: float = challenger.age
	warning.tick(.5,hero(challenger.feet.x-120),camera(challenger.feet.x-120),true)
	require(challenger.age == warning_age,"Pause consumed warning")
	warning.tick(.1,hero(challenger.feet.x-120),challenger.feet.x+100)
	require(challenger.state != "burst","Offscreen brace became burst")
	for frame in 120:
		warning.tick(1.0/60,hero(challenger.feet.x-120),camera(challenger.feet.x-120))
		if challenger.state == "brace": break
	require(challenger.state == "brace" and challenger.age < .02,"Reentry retained partial warning")
	warning.tick(1.1,hero(challenger.feet.x-120),camera(challenger.feet.x-120))
	require(challenger.state == "brace","Rearmed warning shorter than full interval")
	var end_zone = Scheduler.new()
	require(end_zone.configure(data,"normal",42),"Extended endpoint configuration")
	var endpoint := float(data.door_x)
	end_zone.tick(1,hero(endpoint),camera(endpoint))
	require(end_zone.actors.is_empty(),"Endpoint spawned an expired encounter")
	require(is_equal_approx(camera(world_width),world_width-960),"Camera retained old street clamp")
	end_zone.tick(1,hero(safe_x),camera(safe_x))
	require(end_zone.actors.is_empty(),"Endpoint backtracking reactivated expired entry")
	var invalid: Dictionary = data.duplicate(true)
	invalid.geometry.pits = [[1600,1650]]
	require(not Scheduler.new().configure(invalid,"normal",42),"Ground entrance crossed pit")
	invalid = data.duplicate(true)
	invalid.geometry.solids = [[1700,400,30,40]]
	require(not Scheduler.new().configure(invalid,"normal",42),"Ground entrance crossed solid")
	invalid = data.duplicate(true)
	invalid.encounters[0].arrival.mode = "background"
	require(not Scheduler.new().configure(invalid,"normal",42),"Unsupported depth mode silently accepted")
	invalid = data.duplicate(true)
	invalid.encounters.append(invalid.encounters[0].duplicate(true))
	require(not Scheduler.new().configure(invalid,"normal",42),"Duplicate ID accepted")
	var later: Dictionary = data.duplicate(true)
	later.checkpoints.append({"id":"later","order":1,"x":2000})
	var scheduler = Scheduler.new()
	require(scheduler.configure(later,"normal",42,"later"),"Later checkpoint invalid")
	require(scheduler.ledger.values() == ["excluded"],"Prior checkpoint actors resurrected")
	print(JSON.stringify({"checks":checks,"failures":failures}))
	quit(0 if failures.is_empty() else 1)
