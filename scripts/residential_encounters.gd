extends RefCounted
## Finite Residential admissions. Actors own their harmless entrance and combat state.
const Entry = preload("res://scripts/monster_entry.gd")
const ACTOR_PATH := "res://scripts/plug_ugly.gd"
const Actor = preload("res://scripts/plug_ugly.gd")
const BODY := Actor.BODY
const ENTRY_VISUAL := Rect2(-48,-87,96,96)
const HERO_MARGIN := 100.0
var actors: Array = []
var ledger: Dictionary = {}
var configuration_error := ""
var contract: Dictionary = {}
var difficulty := "normal"
var run_seed := 0
var elapsed := 0.0
var next_admission := 0.0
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
		if raw.get("species","") != "plug-ugly" or int(raw.get("count",1)) != 1:
			return _invalid("First slice supports individual Plug Ugly encounters only")
		if not _checkpoint_order.has(raw.get("owner_checkpoint","")):
			return _invalid("Unknown encounter checkpoint: "+id)
		if float(raw.get("end",0)) <= float(raw.get("trigger",0)): return _invalid("Invalid trigger window: "+id)
		var arrival: Dictionary = raw.get("arrival",{})
		if arrival.get("mode","") not in ["left","right"]: return _invalid("First slice requires horizontal arrivals")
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

func _route_supported(spec: Dictionary) -> bool:
	var source := _point(spec.arrival.source)
	var home := _point(spec.arrival.home)
	var low := float(spec.bounds[0])
	var high := float(spec.bounds[1])
	if low > high or home.x < low or home.x > high: return false
	if not is_equal_approx(source.y,float(contract.floor_y)) or not is_equal_approx(home.y,source.y): return false
	if spec.arrival.mode == "left" and source.x >= home.x: return false
	if spec.arrival.mode == "right" and source.x <= home.x: return false
	var start := minf(minf(source.x,home.x),low)+BODY.position.x
	var finish := maxf(maxf(source.x,home.x),high)+BODY.end.x
	if start < 0 or finish > float(contract.get("spill_x",contract.width)): return false
	var swept := Rect2(start,source.y+BODY.position.y,finish-start,BODY.size.y).grow(-0.01)
	var geometry: Dictionary = contract.get("geometry",{})
	for values: Array in geometry.get("solids",[])+geometry.get("one_way",[]):
		if swept.intersects(Rect2(values[0],values[1],values[2],values[3])): return false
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
	next_admission = 0
	var order := int(_checkpoint_order.get(checkpoint_id,-1))
	for spec in _specs:
		var enabled: bool = difficulty in spec.get("enabled_difficulties",["easy","normal","hard"])
		ledger[spec.id] = "pending" if enabled and int(_checkpoint_order[spec.owner_checkpoint]) >= order else "excluded"

func retire(id: String) -> void:
	if ledger.get(id,"") == "active": ledger[id] = "retired"

func tick(dt: float, hero_rect: Rect2, camera_left: float, paused := false) -> void:
	if not _configured or paused or dt <= 0: return
	elapsed += dt
	for record in _records:
		var actor: RefCounted = record.actor
		actor.step(dt,hero_rect.get_center(),_point(record.spec.bounds),camera_left)
		if actor.dead: retire(record.spec.id)
	var alive := 0
	for actor in actors:
		if not actor.dead: alive += 1
	for spec in _specs:
		if ledger[spec.id] == "pending" and hero_rect.get_center().x >= float(spec.end): ledger[spec.id] = "expired"
	if alive >= int(contract.difficulty_caps[difficulty].actors) or elapsed < next_admission: return
	for interval: Array in contract.get("quiet_ranges",[]):
		if hero_rect.get_center().x >= float(interval[0]) and hero_rect.get_center().x <= float(interval[1]): return
	for spec in _specs:
		if ledger[spec.id] != "pending" or hero_rect.get_center().x < float(spec.trigger): continue
		if not _safe_arrival(spec,hero_rect,camera_left): continue
		var home := _point(spec.arrival.home)
		var source := _point(spec.arrival.source)
		var spawn: Dictionary = spec.duplicate(true)
		spawn.entry = Entry.create(home,42,float(spec.arrival.duration),spec.arrival.mode,
			Vector2.ZERO,camera_left,hero_rect.get_center(),source)
		var actor: RefCounted = load(ACTOR_PATH).new(spawn)
		actors.append(actor)
		_records.append({"actor":actor,"spec":spawn})
		ledger[spec.id] = "active"
		next_admission = elapsed+float(contract.get("admission_interval_seconds",0.6))
		return

func _safe_arrival(spec: Dictionary, hero_rect: Rect2, camera_left: float) -> bool:
	var source := Rect2(_point(spec.arrival.source)+ENTRY_VISUAL.position,ENTRY_VISUAL.size)
	var home := Rect2(_point(spec.arrival.home)+ENTRY_VISUAL.position,ENTRY_VISUAL.size)
	var screen := Rect2(camera_left,0,960,540)
	if not screen.encloses(home) or source.intersects(screen): return false
	if spec.arrival.mode == "left" and source.end.x > camera_left: return false
	if spec.arrival.mode == "right" and source.position.x < camera_left+960: return false
	if home.grow(HERO_MARGIN).intersects(hero_rect) or source.grow(HERO_MARGIN).intersects(hero_rect): return false
	for actor in actors:
		if not actor.dead and home.grow(12).intersects(actor.footprint_rect()): return false
	return true
