extends RefCounted
## Patrol before detection, then pursue over connected pavement between aimed volleys.
const WARNING := 0.9
const IDLE := 0.1875
const SIGHT := 300.0
const REACH := 220.0
const STAND_OFF := 165.0
const PATROL_SPEED := 64.0
const CHASE_SPEED := 245.0
const VOLLEY := 0.65
const INTERVAL := 0.26
const COUNT := 3
const SPEED := 360.0
const RADIUS := 9.0
const MOUTH := Vector2(-26,-32)
const RECOIL := 0.75
const TURN := 0.35
const DEATH := 0.65
const BODY := Rect2(-28,-64,56,64)
const FANG_OVERHANG := 4.0

var id: String
var species := "flying-cobra"
var source: Vector2
var home: Vector2
var feet: Vector2
var locked_target := Vector2.ZERO
var terrain_limits := Vector2(-INF,INF)
var hp := 72
var max_hp := 72
var facing := -1
var age := 0.0
var clock := 0.0
var flash := 0.0
var state := "entry"
var active := false
var dead := false
var suspended := false
var _duration: float
var _start: Vector2
var globs: Array[Dictionary] = []
var released := 0
var _shot := 0
var _returning := false
var alerted := false
var can_lock := true
var _withdraw: Vector2

static func body_bounds(_species: String) -> Rect2:
	return BODY

static func entry_bounds(_species: String) -> Rect2:
	return Rect2(-64,-120,128,128)

func _init(spec: Dictionary) -> void:
	id = spec.id
	source = Vector2(spec.arrival.source[0],spec.arrival.source[1])
	home = Vector2(spec.arrival.home[0],spec.arrival.home[1])
	_duration = spec.arrival.duration
	feet = Vector2(source.x,-8)
	_start = feet

func _begin(next: String) -> void:
	state = next
	age = 0
	_start = feet

func set_suspended(value: bool) -> void:
	suspended = value
	if value:
		globs.clear()
		if state in ["brace","volley"]: _cancel()

func _cancel() -> void:
	globs.clear()
	_withdraw = Vector2(feet.x,source.y)
	_returning = true
	locked_target = Vector2.ZERO
	_begin("recoil")

func mouth() -> Vector2:
	return feet+Vector2(-facing*MOUTH.x,MOUTH.y)

func _release() -> void:
	var origin := mouth()
	globs.append({"pos":origin,"origin":origin,"velocity":origin.direction_to(locked_target)*SPEED,"age":0.0})
	_shot += 1
	released += 1

func _advance_globs(delta: float, camera_left: float) -> void:
	for i in range(globs.size()-1,-1,-1):
		var glob := globs[i]
		glob.age += delta
		glob.pos = glob.origin+glob.velocity*glob.age
		var outside := not is_nan(camera_left) and absf(glob.pos.x-camera_left-480) > 480+RADIUS
		if outside or glob.pos.y < 80 or glob.pos.y+RADIUS >= home.y or glob.age > 1.6:
			globs.remove_at(i)

func _touches(center: Vector2, hero: Rect2) -> bool:
	return center.distance_squared_to(center.clamp(hero.position,hero.end)) <= RADIUS*RADIUS

func consume_hit(hero: Rect2) -> bool:
	var hit := false
	for i in range(globs.size()-1,-1,-1):
		if _touches(globs[i].pos,hero):
			globs.remove_at(i)
			hit = true
	return hit

func step(delta: float, target: Vector2, limits: Vector2, camera_left := NAN) -> void:
	if suspended or delta <= 0 or state == "remains": return
	_advance_globs(delta,camera_left)
	clock += delta
	age += delta
	flash = maxf(0,flash-delta)
	var visible := is_nan(camera_left) or absf(feet.x-camera_left-480) <= 416
	var dx := target.x-feet.x
	var side := signi(roundi(dx)) if absf(dx) > 8 else 0
	var low := terrain_limits.x+FANG_OVERHANG
	var high := terrain_limits.y-FANG_OVERHANG
	match state:
		"entry":
			feet = _start.lerp(source,1.0-pow(1.0-minf(1,age/_duration),2))
			if age+0.000001 >= _duration:
				active = true
				_begin("hover")
		"hover":
			feet.y = move_toward(feet.y,source.y+14*sin(clock*3),55*delta)
			if visible and absf(dx) <= SIGHT: alerted = true
			if not alerted:
				feet.x = move_toward(feet.x,limits.x if facing < 0 else limits.y,PATROL_SPEED*delta)
				if feet.x <= limits.x or feet.x >= limits.y: _begin("turn")
				return
			if side != 0 and side != facing:
				_begin("turn")
			elif not visible or absf(dx) > REACH:
				feet.x = move_toward(feet.x,clampf(target.x-facing*STAND_OFF,low,high),CHASE_SPEED*delta)
			elif can_lock and age+0.000001 >= IDLE and target.x >= low-24 and target.x <= high+24:
				locked_target = target
				# One snapshot for all three shots. Sidestepping during the tell
				# leaves the entire volley aimed at the vacated position.
				_shot = 0
				_begin("brace")
		"brace":
			var back := Vector2(clampf(_start.x-facing*16,low,high),source.y-20)
			feet = _start.lerp(back,smoothstep(0,.48,age))
			if not visible: _cancel()
			elif age+.000001 >= WARNING:
				_begin("volley")
				_release()
		"volley":
			if not visible:
				_cancel()
				return
			while _shot < COUNT and age+.000001 >= INTERVAL*_shot: _release()
			if age+.000001 >= VOLLEY:
				var shift := 72 if absf(locked_target.x-feet.x)>STAND_OFF else -72
				_withdraw = Vector2(clampf(feet.x+facing*shift,low,high),source.y)
				_begin("recoil")
		"recoil":
			var t := smoothstep(0,RECOIL,age)
			feet = _start.lerp(_withdraw,t)-Vector2(0,32*sin(t*PI))
			if age+0.000001 >= RECOIL:
				_returning = false
				_begin("turn" if side != 0 and side != facing else "hover")
		"turn":
			if age+0.000001 >= TURN:
				facing *= -1
				_begin("hover")
		"death":
			feet.y = lerpf(_start.y,home.y,pow(minf(1,age/0.48),2))
			if age+0.000001 >= DEATH: _begin("remains")

func footprint_rect() -> Rect2:
	return Rect2(feet+BODY.position,BODY.size)

func body_rect() -> Rect2:
	return footprint_rect() if active and not suspended else Rect2()

func shot_rects() -> Array[Rect2]:
	var parts: Array[Rect2] = []
	if not active or suspended: return parts
	# The propeller and tongue are cosmetic. Keep the belly target
	# through each spit and extend the jaw only on the release frame.
	var raised := state == "brace" and age >= WARNING*.45
	parts.append(Rect2(feet+Vector2(-24,-65 if raised else -58),Vector2(48,45 if raised else 38)))
	if state == "volley" and fmod(age,INTERVAL) < .10:
		parts.append(Rect2(feet+Vector2(-34 if facing < 0 else 10,-44),Vector2(24,25)))
	if state == "turn":
		parts.append(Rect2(feet+Vector2(-13,-28),Vector2(26,25)))
	else:
		parts.append(Rect2(feet+Vector2(-8 if facing < 0 else -18,-28),Vector2(26,26)))
	return parts

func hurts(hero: Rect2) -> bool:
	if _returning: return false
	for glob in globs:
		if _touches(glob.pos,hero): return true
	for part in shot_rects():
		if part.intersects(hero): return true
	return false

func take_hit(damage: int) -> bool:
	if not active or suspended or damage <= 0: return false
	hp = maxi(0,hp-damage)
	flash = 0.08
	if hp > 0: return false
	globs.clear()
	dead = true
	active = false
	_begin("death")
	return true
