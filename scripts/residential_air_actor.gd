extends RefCounted
## World-space perch and flight paths for the Residential flying encounters.
const RATTLE := "rattlerang"
const RAIN := "rainsnake"
const PERCH_SCALE := 0.75
const LANDING := 0.18
const WARNING := 1.2
const OUT := 0.72
const RETURN := 0.85
# Stretch only the inbound animation. All post-impact intervals keep their original duration.
const INBOUND_SPEED := 0.67
const IMPACT := 0.30/INBOUND_SPEED
const REBOUND := IMPACT+0.11
const LANE_ENTRY := IMPACT+0.312
const LAUNCH := IMPACT+0.55
var impact_point := Vector2.ZERO
var struck_glass := false
const REST := 0.8
const PURSUIT_SPEED := 103.0
const TURN_COMMIT := 0.22
const TURN_BRAKE := 0.22
const TURN_DURATION := 0.64

var species: String
var id: String
var source: Vector2
var home: Vector2
var feet: Vector2
var facing := -1
var state := "perch"
var age := 0.0
var active := true
var dead := false
var suspended := false
var scale_factor := 1.0
var spin := 0.0
var hit_flash := 0.0
var hp: int
var max_hp: int
var repeat_attacks := false
var _retreating := false
var terrain_limits := Vector2(-INF,INF)
var _flight_limits := Vector2.ZERO
var _strike := Vector2.ZERO
var _turn := Vector2.ZERO
var _fall_speed := 0.0
var _last_target_x := NAN

static func body_bounds(kind: String) -> Rect2:
	return Rect2(-51,-91,102,91) if kind == RAIN else Rect2(-24,-42,48,42)

static func entry_bounds(_kind: String) -> Rect2:
	return Rect2(-64,-100,128,104)

func _init(spec: Dictionary) -> void:
	id = spec.id
	species = spec.species
	source = Vector2(spec.arrival.source[0],spec.arrival.source[1])
	home = Vector2(spec.arrival.home[0],spec.arrival.home[1])
	max_hp = 96 if species == RATTLE else 72
	hp = max_hp
	_perch()

func _begin(next: String) -> void:
	state = next
	age = 0

func _perch() -> void:
	feet = source
	spin = 0
	scale_factor = PERCH_SCALE if species == RAIN else 1.0
	_begin("perch")

func footprint_rect() -> Rect2:
	var shape := body_bounds(species)
	return Rect2(feet+shape.position*scale_factor,shape.size*scale_factor)

# Coordinates are relative to the bottom-center pivot of the left-facing artwork.
# Separate regions keep the branch ends and the air under the raised tail outside the target.
const WRAPPED := [Rect2(-51,-64,44,39),Rect2(-34,-50,67,49)]
const JAWS := [
	[Rect2(-38,-59,44,50),Rect2(-10,-80,42,36)],
	[Rect2(-38,-59,44,50),Rect2(-10,-80,42,36)],
	[Rect2(-42,-75,58,66),Rect2(10,-90,28,30)],
	[Rect2(-49,-68,52,59),Rect2(-4,-91,55,43)],
]
const COIL := [Rect2(-30,-60,58,58)]
const SLITHER := [Rect2(-42,-26,36,20),Rect2(-10,-33,43,31)]
# Cover the crest across slither frames. Tony's highest running shot clears the lane by 48.22px
# with a 2px radius. Keep the same horizontal span and the lower contact profile for jumps.
const SLITHER_TARGET := [SLITHER[0],Rect2(-10,-48,43,46)]

func flight_progress() -> float:
	var pose_time := age*INBOUND_SPEED if age < IMPACT else 0.30+(age-IMPACT)
	return minf(1,pose_time/0.85)

func in_foreground() -> bool:
	return state == "launch" and age < LANE_ENTRY

func body_rect() -> Rect2:
	if not active or in_foreground(): return Rect2()
	var boxes := _pose_rects(false)
	var bounds := boxes[0]
	for i in range(1,boxes.size()): bounds = bounds.merge(boxes[i])
	return bounds

func shot_rects() -> Array[Rect2]:
	return _pose_rects(true)

func _pose_rects(incoming_shot: bool) -> Array[Rect2]:
	var boxes: Array[Rect2] = []
	if not active or in_foreground(): return boxes
	if species == RATTLE:
		boxes.append(footprint_rect())
		return boxes
	var wrapped := state in ["perch","warning"]
	var regions: Array = WRAPPED if wrapped else JAWS[mini(3,int(flight_progress()*4))]
	if state == "landing": regions = COIL
	if state in ["pursue","turn"]: regions = SLITHER_TARGET if incoming_shot else SLITHER
	for region: Rect2 in regions:
		if not wrapped and facing > 0: region.position.x = -region.end.x
		boxes.append(Rect2(feet+region.position*scale_factor,region.size*scale_factor))
	return boxes

func hurts(hero: Rect2) -> bool:
	if not active or _retreating: return false
	if state not in ["outbound","returning","landing","pursue","turn"] and not (state == "launch" and age >= LANE_ENTRY):
		return false
	for box in _pose_rects(false):
		if box.intersects(hero): return true
	return false

func take_hit(damage: int) -> bool:
	if not active or damage <= 0: return false
	hp = maxi(0,hp-damage)
	hit_flash = 0.08
	if hp > 0: return false
	active = false
	dead = true
	repeat_attacks = false
	spin = 0
	_begin("death")
	return true

func set_suspended(value: bool) -> void:
	if dead or value == suspended: return
	suspended = value
	_last_target_x = NAN
	active = not value
	if value:
		repeat_attacks = false
		_retreating = false
	if value and state not in ["landing","pursue","turn"]: _perch()

func _visible(camera_left: float) -> bool:
	return is_nan(camera_left) or Rect2(camera_left,0,960,540).encloses(
		Rect2(source+Vector2(-48,-84),Vector2(96,90)))

func _lock(target: Vector2, limits: Vector2) -> void:
	_flight_limits = limits
	_strike = Vector2(clampf(target.x,limits.x,limits.y),home.y)
	if repeat_attacks:
		# The actor pivot is 21 pixels below the center of its spinning body.
		_strike.y = minf(target.y+21,home.y)
	facing = 1 if _strike.x > source.x else -1
	_turn = Vector2(clampf(_strike.x+facing*76,limits.x,limits.y),_strike.y-15)
	_begin("warning")

func _dive(t: float) -> Vector2:
	# Approach the lane tangentially, then skim it before banking back to the wire.
	if t < 0.72:
		var u := t/0.72
		return source.bezier_interpolate(source+Vector2(facing*32,8),
			Vector2(_strike.x-facing*38,_strike.y-2),_strike,u)
	return _strike.lerp(_turn,(t-0.72)/0.28)

func step(delta: float, target: Vector2, limits: Vector2, camera_left := NAN) -> void:
	struck_glass = false
	if suspended or delta <= 0: return
	hit_flash = maxf(0,hit_flash-delta)
	if dead:
		age = minf(age+delta,0.65)
		_fall_speed += 900*delta
		feet.y = minf(home.y,feet.y+_fall_speed*delta)
		return
	var screen := Rect2(camera_left,0,960,540)
	var visible := is_nan(camera_left) or screen.intersects(footprint_rect())
	if species == RATTLE and not visible:
		repeat_attacks = false
		if state in ["outbound","returning"] and not _retreating:
			# Finish a harmless flight back to the wire without popping onto a visible perch.
			_retreating = true
			_turn = feet
			_begin("returning")
		elif state == "warning": _perch()
	if state == "warning" and not repeat_attacks and not _visible(camera_left): _perch()
	var speed := 0.0 if is_nan(_last_target_x) else clampf((target.x-_last_target_x)/delta,-320,320)
	_last_target_x = target.x
	if state == "perch":
		age += delta
		if repeat_attacks:
			if visible and (is_nan(camera_left) or screen.has_point(target)):
				var left := minf(source.x,target.x)-76 if is_nan(camera_left) else camera_left
				var right := maxf(source.x,target.x)+76 if is_nan(camera_left) else screen.end.x
				left = maxf(terrain_limits.x,minf(left,source.x))
				right = minf(terrain_limits.y,maxf(right,source.x))
				_lock(target,Vector2(left,right))
			return
		# Commit to the approaching hero's projected lane position. Stopping, jumping or reversing evades it.
		var lead := WARNING+(OUT*0.72 if species == RATTLE else LAUNCH)
		var projected := target.x+speed*lead
		if _visible(camera_left) and maxf(target.x,projected) >= limits.x-24 and minf(target.x,projected) <= limits.y+24:
			_lock(Vector2(projected,target.y),limits)
		return
	if state in ["pursue","turn"]:
		_step_chase(delta,target.x,limits)
		return
	var previous := age
	age += delta
	match state:
		"warning":
			if age >= WARNING: _begin("outbound" if species == RATTLE else "launch")
		"outbound":
			var t := minf(1,age/OUT)
			spin = facing*TAU*2*t
			feet = _dive(t)
			feet.x = clampf(feet.x,_flight_limits.x,_flight_limits.y)
			if t >= 1: _begin("returning")
		"returning":
			var t := minf(1,age/RETURN)
			spin = facing*TAU*2*t
			feet = _turn.bezier_interpolate(_turn+Vector2(facing*36,-16),
				Vector2(source.x,_strike.y-30),source,t)
			feet.x = clampf(feet.x,_flight_limits.x,_flight_limits.y)
			if t >= 1:
				feet = source
				spin = 0
				repeat_attacks = visible and not _retreating
				_retreating = false
				_begin("recuperate")
		"recuperate":
			if age >= REST: _perch()
		"launch":
			struck_glass = previous < IMPACT and age >= IMPACT
			var t := flight_progress()
			scale_factor = lerpf(PERCH_SCALE,1.0,smoothstep(0,0.78,t))
			feet = source.lerp(_strike,t)
			feet.y -= sin(PI*t)*44
			if t >= 1: _begin("landing")
		"landing":
			if age >= LANDING: _begin("pursue")

# The facing and the damage boxes stay committed through the crossover.
func _step_chase(delta: float, target_x: float, limits: Vector2) -> void:
	var dx := target_x-feet.x
	if state == "pursue" and dx*facing < -8:
		_begin("turn")
	var travel := PURSUIT_SPEED*delta
	if state == "turn":
		var before := clampf(age-TURN_COMMIT,0,TURN_BRAKE)
		var after := clampf(age+delta-TURN_COMMIT,0,TURN_BRAKE)
		var coast := minf(delta,maxf(0,TURN_COMMIT-age))
		travel = PURSUIT_SPEED*(coast+(after-before)*(1-(before+after)/(2*TURN_BRAKE)))
	feet.x = clampf(feet.x+facing*travel,limits.x,limits.y)
	age += delta
	if state == "turn" and age >= TURN_DURATION:
		if absf(target_x-feet.x)>1: facing = 1 if target_x>feet.x else -1
		_begin("pursue")
