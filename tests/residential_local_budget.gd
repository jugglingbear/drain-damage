extends SceneTree
## Stage-two acceptance: separate from the street-only suite until local budgeting lands.
const Scheduler = preload("res://scripts/residential_encounters.gd")
var checks := 0
var failures: Array[String] = []
var width := 7880.0
var floor_y := 456.0

func _initialize() -> void: call_deferred("run")

func require(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		push_error(message)

func hero(x: float) -> Rect2: return Rect2(x-13,floor_y-46,26,46)
func camera(x: float) -> float: return clampf(x-320,0,width-960)

func advance(scheduler: RefCounted, seconds: float, x: float, hz: int) -> void:
	for frame in ceili(seconds*hz): scheduler.tick(1.0/hz,hero(x),camera(x))

func exercise(data: Dictionary, mode: String, hz: int) -> void:
	var label := mode+"/"+str(hz)
	var scheduler = Scheduler.new()
	require(scheduler.configure(data,mode,42),label+" configure")
	advance(scheduler,3,620,hz)
	require(scheduler.actors.size() == 1,label+" first admission")
	if scheduler.actors.size() != 1: return
	var first = scheduler.actors[0]
	first.take_hit(1)
	var health: int = first.hp
	for frame in hz*3:
		var x: float = first.feet.x-120
		scheduler.tick(1.0/hz,hero(x),camera(x))
		if first.state == "brace": break
	require(first.state == "brace",label+" initial warning")
	advance(scheduler,.5,first.feet.x-120,hz)
	# Walk past without killing. A distant living actor must not block the later entrance.
	advance(scheduler,3,4020,hz)
	require(scheduler.actors.size() == 2,label+" bypass blocked later admission")
	require(scheduler.actors[0] == first and not first.dead and first.hp == health,
		label+" bypass discarded identity or health")
	var sleeping_feet: Vector2 = first.feet
	advance(scheduler,2,4020,hz)
	require(first.feet == sleeping_feet,label+" distant actor moved while suspended")
	var ledger: Dictionary = scheduler.ledger.duplicate()
	var paused_feet: Vector2 = first.feet
	scheduler.tick(2,hero(620),camera(620),true)
	require(first.feet == paused_feet and scheduler.ledger == ledger,label+" pause changed activity")
	# Return to the same actor. A partially completed warning must not resume as an immediate attack.
	var return_x: float = first.feet.x-120
	var saw_warning := false
	var premature_burst := false
	for frame in hz*3:
		scheduler.tick(1.0/hz,hero(return_x),camera(return_x))
		if first.state == "burst": premature_burst = true
		if first.state == "brace":
			saw_warning = true
			break
	require(saw_warning and not premature_burst,label+" return skipped visible warning")
	if saw_warning:
		require(first.age <= 1.0/hz,label+" return reused partial warning")
		advance(scheduler,1.1,return_x,hz)
		require(first.state == "brace",label+" return warning shorter than 1.2 seconds")
	require(first.hp == health,label+" return restored damaged health")
	require(first.take_hit(1000),label+" returned actor lethal hit")
	advance(scheduler,1,return_x,hz)
	advance(scheduler,2,4020,hz)
	advance(scheduler,2,return_x,hz)
	require(first.dead and scheduler.ledger[first.id] == "retired",label+" backtrack resurrected defeated actor")
	require(scheduler.actors.size() == 2,label+" backtrack duplicated or deleted actors")
	scheduler.reset("residential-start")
	require(scheduler.actors.is_empty(),label+" retry kept old actors")
	advance(scheduler,3,620,hz)
	require(scheduler.actors.size() == 1 and scheduler.actors[0].hp == scheduler.actors[0].max_hp,
		label+" retry failed fresh admission")
	var restored = scheduler.actors[0]
	scheduler.tick(1.0/hz,hero(2620),2300)
	require(restored.suspended,label+" distant threat did not suspend")
	var held: Vector2 = restored.feet
	for frame in hz:
		scheduler.tick(1.0/hz,hero(2520),2200)
	require(restored.suspended and restored.feet == held,label+" hysteresis band woke actor")
	scheduler.tick(1.0/hz,hero(2420),2100)
	require(not restored.suspended,label+" wake margin did not restore actor")
	require(restored.state != "brace" and restored.state != "burst",label+" offscreen wake attacked")

func run() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/residential.json"))
	width = float(data.width)
	floor_y = float(data.floor_y)
	for spec: Dictionary in data.encounters:
		if spec.species not in ["joint-viper","hose-beast"]: continue
		var solo: Dictionary = data.duplicate(true)
		solo.encounters = [spec.duplicate(true)]
		var guarded = Scheduler.new()
		require(guarded.configure(solo,"normal",42),"New species safety fixture")
		var home_x := float(spec.arrival.home[0])
		guarded.tick(.1,hero(home_x),camera(home_x))
		require(guarded.actors.is_empty(),"New species admitted over hero")
		guarded.reset()
		var approach := float(spec.trigger)+(20 if home_x < float(spec.trigger) else 60)
		guarded.tick(.1,hero(approach),0)
		require(guarded.actors.is_empty(),"New species admitted outside visible source/home")
		guarded.tick(.1,hero(approach),camera(approach))
		require(guarded.actors.size() == 1,"Visible new species admission failed")
		if guarded.actors.size() == 1:
			advance(guarded,2,approach if spec.species == "joint-viper" else home_x,60)
			require(not guarded.actors[0].body_rect().has_area(),"Entrance armed through overlapping hero")
			if spec.species == "joint-viper":
				advance(guarded,1,approach,60)
			else:
				advance(guarded,.1,approach,60)
			require(guarded.actors[0].active,"Cleared entrance stayed harmless")
		solo.encounters[0].arrival.source[1] = 380
		require(not Scheduler.new().configure(solo,"normal",42),"Unsupported source elevation accepted")
	for spec: Dictionary in data.encounters:
		if spec.species != "hose-beast": continue
		var rear: bool = spec.id == "residential-hose-beast-02"
		var mount_x := float(spec.arrival.source[0])
		var observer := mount_x+200 if rear else float(spec.arrival.home[0])-220
		var single: Dictionary = data.duplicate(true)
		single.encounters = [spec]
		var scheduler = Scheduler.new()
		require(scheduler.configure(single,"normal",42),"Hose direction configuration")
		for attempt in 2:
			if rear:
				advance(scheduler,0.1,mount_x+20,120)
				require(scheduler.actors.is_empty(),"Later hose waits for player to pass the mount")
			advance(scheduler,0.01,observer,120)
			require(scheduler.actors.size() == 1,"Mounted encounter admitted on intended side")
			if scheduler.actors.is_empty(): break
			var hose = scheduler.actors[0]
			require((hose.feet.x < observer) == rear and not hose.active,"Harmless detach on intended side")
			advance(scheduler,2.1,observer,120)
			require(hose.state == "brace" and hose.hp == 144,"Visible windup before roll")
			var before: float = hose.feet.x
			advance(scheduler,0.25,observer,120)
			require(hose.state == "attack" and (hose.feet.x-before)*(1 if rear else -1) > 0,
				"Roll moves toward hero from the intended side")
			scheduler.reset()
	for mode in ["easy","normal","hard"]:
		for hz in [30,60,120]:
			var authored = Scheduler.new()
			require(authored.configure(data,mode,42),"Authored configure")
			var x := 180.0
			while x < float(data.door_x):
				authored.tick(1.0/hz,hero(x),camera(x))
				x += 240.0/hz
			require(authored.actors.size() == data.encounters.size(),mode+"/"+str(hz)+" missed authored admission")
			var identities: Array = authored.actors.duplicate()
			while x > 180:
				authored.tick(1.0/hz,hero(x),camera(x))
				x -= 240.0/hz
			require(authored.actors == identities,mode+"/"+str(hz)+" authored backtrack changed identities")
	# Use existing actors only: this test adds no dependency to the street-only production package.
	data.encounters = [data.encounters[0].duplicate(true)]
	var second: Dictionary = data.encounters[0].duplicate(true)
	second.id = "local-budget-second"
	second.trigger += 3400
	second.end += 3400
	second.arrival.source[0] += 3400
	second.arrival.home[0] += 3400
	second.patrol = [4380,4850]
	data.encounters.append(second)
	for mode in ["easy","normal","hard"]:
		for hz in [30,60,120]: exercise(data,mode,hz)
	print(JSON.stringify({"checks":checks,"failures":failures}))
	quit(0 if failures.is_empty() else 1)
