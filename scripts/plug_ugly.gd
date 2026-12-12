extends RefCounted
## Residential hydrant. World coordinates are the center of the feet on the authored sidewalk.
const Entry = preload("res://scripts/monster_entry.gd")
const MAX_HP := 144
const BODY := Rect2(-27,-63,54,63)
const CONTACT := Rect2(-21,-53,42,53)
const WARNING_BOUNDS := Rect2(-48,-116,96,125)
const HERO_HALF := Vector2(13,23)
const ARRIVAL_MARGIN := 45.0
const WALK_SPEED := 54.0
const NOTICE := 310.0
const REACH := 158.0
const BRACE := 1.2
const BURST := 0.28
const SPEED := 420.0
const SETTLE := 0.45
const SKID := 0.16
const DEATH := 0.6

var id: String
var feet: Vector2
var facing: int
var hp := MAX_HP
var max_hp := MAX_HP
var suspended := false
var active := false
var dead := false
var state := "entry"
var age := 0.0
var hit_flash := 0.0
var _entry: Dictionary
var _rng := RandomNumberGenerator.new()
var _walk_time := 0.0
var _cooldown := 0.0

func _init(spec: Dictionary) -> void:
	id = spec.id
	_rng.seed = spec.seed
	_entry = spec.entry.duplicate(true)
	feet = _entry.pos
	facing = -1 if _entry.home.x < feet.x else 1

func footprint_rect() -> Rect2:
	return Rect2(feet+BODY.position,BODY.size)

func body_rect() -> Rect2:
	# The hydrant walks in on solid pavement. Only its outgoing contact waits for safe activation.
	return Rect2() if suspended or dead else footprint_rect()

func shot_rects() -> Array[Rect2]:
	var boxes: Array[Rect2] = []
	var target := body_rect()
	if target.has_area(): boxes.append(target)
	return boxes

func hurts(hero: Rect2) -> bool:
	return active and Rect2(feet+CONTACT.position,CONTACT.size).intersects(hero)

func _begin(next: String) -> void:
	state = next
	age = 0.0

func set_suspended(value: bool) -> void:
	if dead or suspended == value: return
	suspended = value
	if value and state != "entry":
		active = false
		hit_flash = 0
		_begin("idle")

func take_hit(damage: int) -> bool:
	if dead or suspended or damage <= 0:
		return false
	hp = maxi(0,hp-damage)
	hit_flash = 0.08
	if hp > 0:
		return false
	active = false
	dead = true
	hit_flash = 0.0
	_begin("death")
	return true

func _walk(target: Vector2, limits: Vector2) -> void:
	var distance := target.x-feet.x
	if feet.x <= limits.x or feet.x >= limits.y:
		facing = 1 if feet.x <= limits.x else -1
	elif absf(distance) <= NOTICE:
		facing = -1 if distance < 0 else 1
	elif _rng.randf() < 0.5:
		facing *= -1
	_walk_time = _rng.randf_range(0.65,1.35)
	_begin("waddle")

func warning_visible(camera_left: float) -> bool:
	if is_nan(camera_left):
		return true
	var screen := Rect2(camera_left,0,960,540)
	return screen.encloses(Rect2(feet.round()+WARNING_BOUNDS.position,WARNING_BOUNDS.size))

func step(delta: float, target: Vector2, limits: Vector2, camera_left := NAN) -> void:
	if suspended: return
	hit_flash = maxf(0.0,hit_flash-delta)
	# Consume phase boundaries exactly so the burst covers the same distance at different frame rates.
	var remaining := delta
	while remaining > 0.0:
		if dead:
			age = minf(DEATH,age+remaining)
			return
		if state == "entry":
			var travel := minf(remaining,maxf(0.0,_entry.duration-_entry.clock))
			Entry.advance(_entry,travel)
			feet = _entry.pos
			age += travel
			if not _entry.complete:
				return
			remaining -= travel
			_begin("idle")
		if state == "idle":
			# The hero may have crossed the arrival point since admission.
			if footprint_rect().grow(ARRIVAL_MARGIN).intersects(Rect2(target-HERO_HALF,HERO_HALF*2)):
				age += remaining
				return
			active = true
			_cooldown = 0.3
			_walk(target,limits)
			continue
		if state == "brace" and not warning_visible(camera_left):
			_walk(target,limits)
		var duration := _walk_time
		match state:
			"waddle":
				var dx := target.x-feet.x
				var room := limits.y-feet.x if dx >= 0 else feet.x-limits.x
				if _cooldown <= 0.0 and absf(dx) <= REACH and room >= BODY.size.x and warning_visible(camera_left):
					facing = -1 if dx < 0 else 1
					_begin("brace")
					# Start the visible clock on the next tick, even after a long admission step.
					return
			"brace": duration = BRACE
			"burst": duration = BURST
			"settle": duration = SETTLE
		var dt := minf(remaining,maxf(0.0,duration-age))
		var travel := 0.0
		match state:
			"waddle": travel = WALK_SPEED*dt
			"burst": travel = SPEED*dt
			"settle":
				var a := minf(age,SKID)
				var b := minf(age+dt,SKID)
				travel = SPEED*(b-a)*(1.0-(a+b)/(2.0*SKID))
		feet.x = clampf(feet.x+facing*travel,limits.x,limits.y)
		age += dt
		remaining -= dt
		_cooldown = maxf(0.0,_cooldown-dt)
		if state == "waddle" and (feet.x <= limits.x or feet.x >= limits.y):
			_walk(target,limits)
			continue
		if age < duration:
			continue
		match state:
			"waddle": _walk(target,limits)
			"brace": _begin("burst")
			"burst": _begin("settle")
			"settle":
				_cooldown = 0.55
				_walk(target,limits)
