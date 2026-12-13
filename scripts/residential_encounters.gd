extends RefCounted
## Finite Residential admissions. Actors own their harmless entrance and combat state.
const Entry = preload("res://scripts/monster_entry.gd")
const ACTOR_PATH := "res://scripts/plug_ugly.gd"
const Actor = preload("res://scripts/plug_ugly.gd")
const ResidentialActor = preload("res://scripts/residential_monster.gd")
const Works = preload("res://scripts/residential_works.gd")
const AIR_ACTOR_PATH := "res://scripts/residential_air_actor.gd"
const COBRA_PATH := "res://scripts/flying_cobra.gd"
const AIR_MODES := {"rattlerang":"wire","rainsnake":"branch","flying-cobra":"hover"}
const BODY := Actor.BODY
const ENTRY_VISUAL := Rect2(-48,-87,96,96)
const HERO_MARGIN := 100.0
const SLEEP_MARGIN := 320.0
const WAKE_MARGIN := 192.0
var actors: Array = []
var ledger: Dictionary = {}
var configuration_error := ""
var contract: Dictionary = {}
var difficulty := "normal"
var run_seed := 0
var _next_lock := 0.0
var elapsed := 0.0
var next_admission := 0.0
var car_destroyed := false
var _specs: Array[Dictionary] = []
var _records: Array[Dictionary] = []
var _checkpoint_order: Dictionary = {}
var _configured := false

func configure(data: Dictionary, mode: String, seed_value: int, checkpoint_id := "") -> bool:
	_configured = false
	configuration_error = ""
	actors.clear()
	_records.clear()
	ledger.clear()
	_specs.clear()
	_checkpoint_order.clear()
	contract = data.duplicate(true)
	difficulty = mode
	run_seed = seed_value
	if float(data.get("width",0)) < 960 or float(data.get("floor_y",0)) <= 0:
		return _invalid("Residential requires width >= 960 and positive floor_y")
	if not data.get("difficulty_caps",{}).has(mode): return _invalid("Missing difficulty caps")
	if int(data.difficulty_caps[mode].get("actors",0)) < 1: return _invalid("Invalid actor cap")
	for checkpoint: Dictionary in data.get("checkpoints",[]):
		var id: String = checkpoint.get("id","")
		if id.is_empty() or _checkpoint_order.has(id): return _invalid("Missing or duplicate checkpoint ID")
		_checkpoint_order[id] = int(checkpoint.get("order",_checkpoint_order.size()))
	if _checkpoint_order.is_empty(): return _invalid("Missing checkpoint ownership")
	var ids := {}
	for raw: Dictionary in data.get("encounters",[]):
		var id: String = raw.get("id","")
		if id.is_empty() or ids.has(id): return _invalid("Missing or duplicate encounter ID")
		ids[id] = true
		if raw.get("species","") not in ["plug-ugly","joint-viper","hose-beast"]+AIR_MODES.keys() or int(raw.get("count",1)) != 1:
			return _invalid("Unsupported Residential species or count")
		if not _checkpoint_order.has(raw.get("owner_checkpoint","")):
			return _invalid("Unknown encounter checkpoint: "+id)
		if float(raw.get("end",0)) <= float(raw.get("trigger",0)): return _invalid("Invalid trigger window: "+id)
		var arrival: Dictionary = raw.get("arrival",{})
		var allowed: Array = ["left","right"] if raw.species == "plug-ugly" else \
			(["floor"] if raw.species == "joint-viper" else ["background"])
		if raw.species in AIR_MODES: allowed = [AIR_MODES[raw.species]]
		if arrival.get("mode","") not in allowed: return _invalid("Unsupported species entrance")
		if not _pair(arrival.get("source")) or not _pair(arrival.get("home")) or not _pair(raw.get("patrol")):
			return _invalid("Missing source, home or patrol pair: "+id)
		if float(arrival.get("duration",0)) <= 0: return _invalid("Invalid arrival duration")
		var spec: Dictionary = raw.duplicate(true)
		spec.bounds = raw.patrol.duplicate()
		spec.seed = (str(run_seed)+":"+id).hash()
		if not _route_supported(spec): return _invalid("Unsupported or obstructed ground route: "+id)
		_specs.append(spec)
	if not checkpoint_id.is_empty() and not _checkpoint_order.has(checkpoint_id):
		return _invalid("Unknown retry checkpoint")
	_configured = true
	reset(checkpoint_id)
	return true

func _invalid(message: String) -> bool:
	configuration_error = message
	return false

func _pair(value: Variant) -> bool:
	return value is Array and value.size() == 2 and (value[0] is int or value[0] is float) \
		and (value[1] is int or value[1] is float) and is_finite(float(value[0])) and is_finite(float(value[1]))

func _point(values: Array) -> Vector2:
	return Vector2(values[0],values[1])

func _air_actor(spec: Dictionary) -> Script:
	return load(COBRA_PATH if spec.species == "flying-cobra" else AIR_ACTOR_PATH)

func _body(spec: Dictionary) -> Rect2:
	if spec.species in AIR_MODES: return _air_actor(spec).body_bounds(spec.species)
	return BODY if spec.species == "plug-ugly" else ResidentialActor.body_bounds(spec.species)

func _entry_bounds(spec: Dictionary) -> Rect2:
	if spec.species in AIR_MODES: return _air_actor(spec).entry_bounds(spec.species)
	return ENTRY_VISUAL if spec.species == "plug-ugly" else ResidentialActor.entry_bounds(spec.species)

func _threat(spec: Dictionary) -> Rect2:
	var body := _body(spec)
	var top := float(contract.floor_y)-120
	if spec.species in AIR_MODES: top = minf(top,float(spec.arrival.source[1])+_entry_bounds(spec).position.y)
	return Rect2(float(spec.bounds[0])+body.position.x,top,
		float(spec.bounds[1])-float(spec.bounds[0])+body.size.x,float(contract.floor_y)-top)

# Pursuers share the connected lane containing their authored home.
func _chase_limits(spec: Dictionary) -> Vector2:
	var body := _body(spec)
	var limits := Vector2(-body.position.x,float(contract.get("barrier_x",contract.width))-body.end.x)
	var home_x := float(spec.arrival.home[0])
	var geometry: Dictionary = contract.get("geometry",{})
	var barriers: Array = geometry.get("pits",[]).duplicate()
	if geometry.has("car_x") and not car_destroyed:
		barriers.append([float(geometry.car_x),float(geometry.car_x)+Works.CAR_WIDTH])
	for solid: Array in geometry.get("solids",[]):
		if solid[1] < contract.floor_y and solid[1]+solid[3] > contract.floor_y+body.position.y:
			barriers.append([solid[0],solid[0]+solid[2]])
	if spec.species == "flying-cobra":
		barriers.append_array(contract.get("quiet_ranges",[]))
	for barrier: Array in barriers:
		if barrier[1] <= home_x: limits.x = maxf(limits.x,barrier[1]-body.position.x)
		elif barrier[0] >= home_x: limits.y = minf(limits.y,barrier[0]-body.end.x)
	return limits

func _floor_at(x: float) -> float:
	return Works.floor_at(contract.get("geometry",{}),x,float(contract.floor_y))

func _follow_terrain(record: Dictionary) -> void:
	var actor: RefCounted = record.actor
	var ground: bool = record.spec.species not in AIR_MODES or _ground_chase(record)
	# Background attachment heights remain fixed until the actor reaches the sidewalk.
	if record.spec.species == "hose-beast" and actor.state == "entry": return
	var floor_y := _floor_at(actor.feet.x)
	if ground or actor.feet.y >= floor_y:
		actor.feet.y = floor_y

func _ground_chase(record: Dictionary) -> bool:
	if record.spec.species in ["hose-beast","joint-viper"]: return true
	return record.spec.species == "rainsnake" and record.actor.state in ["landing","pursue","turn"]

func _current_threat(record: Dictionary) -> Rect2:
	if record.spec.species == "flying-cobra" and record.actor.state != "entry":
		return record.actor.footprint_rect()
	return record.actor.footprint_rect() if _ground_chase(record) else _threat(record.spec)

# In the crowded street, patrol paths may cross. Budget the space actually
# occupied at arrival, including a committed Cobra strike, rather than reserving
# an entire block for a monster that has already moved away.
func _occupied(record: Dictionary) -> Rect2:
	var actor = record.actor
	var area: Rect2 = actor.footprint_rect()
	if record.spec.species == "flying-cobra" and actor.state in ["brace","volley"]:
		area = area.expand(actor.locked_target)
	return area

func _room_for(spec: Dictionary, hero_rect: Rect2, hero_facing: int) -> bool:
	var mixed: bool = contract.get("mixed_pressure",false)
	var area := _threat(spec)
	if mixed:
		var anchor := _point(spec.arrival.source)
		if spec.species == "joint-viper":
			anchor.x = hero_rect.get_center().x-hero_facing*ResidentialActor.REAR_OFFSET
		var size := _body(spec)
		area = Rect2(anchor+size.position,size.size)
	var nearby := 0
	for record in _records:
		if ledger[record.spec.id] != "active": continue
		var occupied := _occupied(record) if mixed else _threat(record.spec)
		# The travelling fissure is harmless until emergence. Two Vipers
		# must never begin their warning on the same patch of pavement.
		var crack: bool = mixed and spec.species == "joint-viper"
		if mixed and spec.species == "hose-beast" and record.spec.species != "hose-beast": continue
		if (not crack or record.spec.species == "joint-viper") and area.grow(12).intersects(occupied):
			return false
		if area.grow(48 if mixed else HERO_MARGIN).intersects(occupied): nearby += 1
	return nearby < int(contract.difficulty_caps[difficulty].actors)

func _route_supported(spec: Dictionary) -> bool:
	var source := _point(spec.arrival.source)
	var home := _point(spec.arrival.home)
	var low := float(spec.bounds[0])
	var high := float(spec.bounds[1])
	if low > high or home.x < low or home.x > high: return false
	if not is_equal_approx(home.y,float(contract.floor_y)): return false
	if spec.species in AIR_MODES:
		var entry := _entry_bounds(spec)
		if source.y+entry.position.y < 0 or source.y >= home.y-42: return false
		if source.x < low or source.x > high: return false
	elif spec.arrival.mode == "background":
		if not is_equal_approx(source.y,float(contract.floor_y)-30.0): return false
	elif not is_equal_approx(home.y,source.y): return false
	if spec.arrival.mode == "left" and source.x >= home.x: return false
	if spec.arrival.mode == "right" and source.x <= home.x: return false
	if spec.species == "joint-viper" and (source != home or low > home.x-160 or high < home.x+160): return false
	var body := _body(spec)
	var start := minf(minf(source.x,home.x),low)+body.position.x
	var finish := maxf(maxf(source.x,home.x),high)+body.end.x
	if start < 0 or finish > float(contract.get("barrier_x",contract.width)): return false
	var swept := Rect2(start,source.y+body.position.y,finish-start,home.y-source.y+body.size.y).grow(-0.01)
	var geometry: Dictionary = contract.get("geometry",{})
	# Scaffold decks are one-way support above the lane, not solid walls for street monsters.
	for values: Array in geometry.get("solids",[]):
		if swept.intersects(Rect2(values[0],values[1],values[2],values[3])): return false
	if geometry.has("car_x"):
		var car := Rect2(float(geometry.car_x),float(contract.floor_y)-Works.CAR_HEIGHT,Works.CAR_WIDTH,Works.CAR_HEIGHT)
		if swept.intersects(car): return false
	for pit: Array in geometry.get("pits",[]):
		if start < float(pit[1]) and finish > float(pit[0]): return false
	return true

func reset(checkpoint_id := "") -> void:
	if not _configured: return
	if not checkpoint_id.is_empty() and not _checkpoint_order.has(checkpoint_id):
		configuration_error = "Unknown retry checkpoint"
		return
	actors.clear()
	_records.clear()
	ledger.clear()
	elapsed = 0
	_next_lock = 0
	next_admission = 0
	car_destroyed = false
	var order := int(_checkpoint_order.get(checkpoint_id,-1))
	for spec in _specs:
		var enabled: bool = difficulty in spec.get("enabled_difficulties",["easy","normal","hard"])
		ledger[spec.id] = "pending" if enabled and int(_checkpoint_order[spec.owner_checkpoint]) >= order else "excluded"

func retire(id: String) -> void:
	if ledger.get(id,"") == "active": ledger[id] = "retired"

func tick(dt: float, hero_rect: Rect2, camera_left: float, paused := false, hero_facing := 1) -> void:
	if not _configured or paused or dt <= 0: return
	elapsed += dt
	for record in _records:
		var actor: RefCounted = record.actor
		var envelope := _current_threat(record)
		var margin := WAKE_MARGIN if record.get("sleeping",false) else SLEEP_MARGIN
		var nearby := Rect2(camera_left-margin,0,960+margin*2,540).intersects(envelope)
		if record.spec.species == "rattlerang":
			nearby = nearby or Rect2(camera_left,0,960,540).intersects(actor.footprint_rect())
		# A detached coil keeps rolling back into view. Only a visible coil can start a burnout.
		var sleeping: bool = not nearby and not actor.dead and record.spec.species not in ["hose-beast","joint-viper"]
		# A fully escaped pursuer stays at its last position until backtracking.
		if record.spec.species == "flying-cobra" and actor.active:
			sleeping = absf(actor.feet.x-camera_left-480) > 544
		if sleeping != record.get("sleeping",false):
			record.sleeping = sleeping
			actor.set_suspended(sleeping)
		if sleeping: continue
		if actor.state == "remains": continue
		if record.get("opened",false) != car_destroyed:
			record.opened = car_destroyed
			record.chase_limits = _chase_limits(record.spec)
		var bounds: Vector2 = record.chase_limits if _ground_chase(record) else _point(record.spec.bounds)
		bounds.x = maxf(bounds.x,record.chase_limits.x)
		bounds.y = minf(bounds.y,record.chase_limits.y)
		if record.spec.species in AIR_MODES:
			actor.terrain_limits = record.chase_limits
		if record.spec.species == "joint-viper": actor.hero_facing = hero_facing
		var cobra: bool = record.spec.species == "flying-cobra"
		if cobra: actor.can_lock = elapsed >= _next_lock
		actor.step(dt,hero_rect.get_center(),bounds,camera_left)
		_follow_terrain(record)
		if cobra and actor.state == "brace" and actor.age == 0: _next_lock = elapsed+.65
		if actor.dead or actor.state == "escaped": retire(record.spec.id)
	for spec in _specs:
		if ledger[spec.id] == "pending" and hero_rect.get_center().x >= float(spec.end): ledger[spec.id] = "expired"
	if elapsed < next_admission: return
	for interval: Array in contract.get("quiet_ranges",[]):
		if hero_rect.get_center().x >= float(interval[0]) and hero_rect.get_center().x <= float(interval[1]): return
	for spec in _specs:
		if ledger[spec.id] != "pending" or hero_rect.get_center().x < float(spec.trigger): continue
		if not _safe_arrival(spec,hero_rect,camera_left): continue
		if not _room_for(spec,hero_rect,hero_facing): continue
		var home := _point(spec.arrival.home)
		var source := _point(spec.arrival.source)
		var spawn: Dictionary = spec.duplicate(true)
		var actor: RefCounted
		if spec.species == "plug-ugly":
			spawn.entry = Entry.create(home,42,float(spec.arrival.duration),spec.arrival.mode,
				Vector2.ZERO,camera_left,hero_rect.get_center(),source)
			actor = load(ACTOR_PATH).new(spawn)
		elif spec.species in AIR_MODES:
			actor = _air_actor(spec).new(spawn)
		else:
			actor = ResidentialActor.new(spawn)
		var limits := _chase_limits(spawn)
		if spawn.species in AIR_MODES: actor.terrain_limits = limits
		if spawn.species == "joint-viper":
			limits.x = maxf(limits.x,64)
			limits.y = minf(limits.y,float(contract.width)-64)
			actor.start_ambush(hero_rect.get_center().x,hero_facing,limits)
		actors.append(actor)
		var record := {"actor":actor,"spec":spawn,"sleeping":false,"chase_limits":limits}
		_records.append(record)
		_follow_terrain(record)
		ledger[spec.id] = "active"
		next_admission = elapsed+float(contract.get("admission_interval_seconds",0.6))
		return

func _safe_arrival(spec: Dictionary, hero_rect: Rect2, camera_left: float) -> bool:
	var bounds := _entry_bounds(spec)
	var source := Rect2(_point(spec.arrival.source)+bounds.position,bounds.size)
	var home := Rect2(_point(spec.arrival.home)+bounds.position,bounds.size)
	var screen := Rect2(camera_left,0,960,540)
	if not screen.encloses(home): return false
	if spec.species == "plug-ugly":
		if source.intersects(screen): return false
	elif not screen.encloses(source): return false
	if spec.arrival.mode == "left" and source.end.x > camera_left: return false
	if spec.arrival.mode == "right" and source.position.x < camera_left+960: return false
	if home.grow(HERO_MARGIN).intersects(hero_rect) or source.grow(HERO_MARGIN).intersects(hero_rect): return false
	if not contract.get("mixed_pressure",false):
		for actor in actors:
			if not actor.dead and actor.state != "escaped" and home.grow(12).intersects(actor.footprint_rect()): return false
	return true
