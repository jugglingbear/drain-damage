extends RefCounted
## Joint Viper and Hose Beast share admission, warnings, damage and persistent remains.
const BURROW := 0.4
const CRACK := 2.0
const HUNT_SPEED := 175.0
const SITE_LOCK := 0.35
const REAR_OFFSET := 116.0
const VIPER := "joint-viper"
const HOSE := "hose-beast"
const VIPER_BRACE := 0.5
const HOSE_BURNOUT := 1.2
const RECOVER := 0.55
const DEATH := 0.65
const STRIKE := 0.42
const ROLL := 0.64
const SKID := 0.16
const SPEED := 480.0
const HERO_HALF := Vector2(13,23)
const MOUTH := Vector2(25,-50)
const WATER_RADIUS := 5.0
const RANGE := 160.0

var hero_facing := 1
var id: String
var species: String
var feet: Vector2
var facing := -1
var suspended := false
var active := false
var dead := false
var hp: int
var max_hp: int
var state := "entry"
var age := 0.0
var hit_flash := 0.0
var aim := Vector2.LEFT
var source: Vector2
var home: Vector2
var duration: float
var rolling := false

static func body_bounds(kind: String) -> Rect2:
	assert(kind in [VIPER,HOSE])
	return Rect2(-26,-84,52,84) if kind == VIPER else Rect2(-28,-56,56,56)

static func entry_bounds(_kind: String) -> Rect2:
	return Rect2(-64,-120,128,120)

func _init(spec: Dictionary) -> void:
	id = spec.id
	species = spec.species
	source = Vector2(spec.arrival.source[0],spec.arrival.source[1])
	home = Vector2(spec.arrival.home[0],spec.arrival.home[1])
	duration = maxf(0.1,spec.arrival.duration)
	feet = source
	max_hp = 144
	hp = max_hp
	if species == VIPER:
		state = "crack"

func start_ambush(target_x: float, direction: int, limits: Vector2) -> void:
	hero_facing = direction
	feet.x = clampf(target_x-direction*REAR_OFFSET,limits.x,limits.y)

func footprint_rect() -> Rect2:
	var box := body_bounds(species)
	return Rect2(feet+box.position,box.size)

func brace_duration() -> float:
	return VIPER_BRACE if species == VIPER else HOSE_BURNOUT

func pose() -> int:
	match state:
		"rise": return mini(3,int(age*4/duration))
		"burrow": return 3-mini(3,int(age*4/BURROW))
		"entry": return mini(3,int(age*4/duration))
		"brace": return mini(3,int(age*4/brace_duration()))
		"attack":
			if species == HOSE: return int(age*16)%4
			return mini(3,int(age*4/STRIKE))
		"recover": return mini(2,int(age*3/RECOVER))
		"death": return mini(3,int(age*4/DEATH))
	return int(age*8)%4 if rolling else int(age*4)%2

# Left-facing head and neck boxes follow the bend independently of the fixed flange.
# Index with the same pose used for drawing so the empty space above a crouch stays safe.
const IDLE_BOXES := [
	[Rect2(-25,-80,36,27),Rect2(-7,-69,29,51)],
	[Rect2(-27,-75,37,25),Rect2(-6,-66,26,48)],
]
const BRACE_BOXES := [
	[Rect2(-22,-80,38,26),Rect2(-5,-67,28,49)],
	[Rect2(-27,-72,39,24),Rect2(-4,-61,27,43)],
	[Rect2(-29,-59,39,22),Rect2(-4,-53,29,36)],
	[Rect2(-36,-48,47,23),Rect2(-6,-43,30,26)],
]
const EMERGING := [
	[],
	[Rect2(-40,-41,38,22),Rect2(-6,-35,25,24)],
	[Rect2(-35,-65,39,24),Rect2(-6,-56,27,43)],
	[Rect2(-31,-82,40,22),Rect2(-7,-71,28,58)],
]
const STRIKE_BOXES := [Rect2(-32,-67,38,30),Rect2(-4,-58,24,41)]
const RECOVER_BOXES := [
	[Rect2(-27,-59,39,25),Rect2(-4,-53,28,36)],
	[Rect2(-27,-70,39,23),Rect2(0,-62,25,45)],
	[Rect2(-22,-80,38,26),Rect2(-5,-67,28,49)],
]

func shot_rects() -> Array[Rect2]:
	var boxes: Array[Rect2] = []
	if suspended or dead: return boxes
	if state in ["rise","burrow"]:
		if pose() == 0: return boxes
	elif not active: return boxes
	if species == HOSE:
		boxes.append(Rect2(feet+Vector2(-26,-47),Vector2(52,47)))
		return boxes
	var upper: Array = STRIKE_BOXES
	match state:
		"rise","burrow": upper = EMERGING[pose()]
		"idle": upper = IDLE_BOXES[pose()]
		"brace": upper = BRACE_BOXES[pose()]
		"recover": upper = RECOVER_BOXES[pose()]
	boxes.append(Rect2(feet+Vector2(-20,-21),Vector2(40,21)))
	for local: Rect2 in upper:
		if facing > 0: local.position.x = -local.end.x
		boxes.append(Rect2(feet+local.position,local.size))
	return boxes

func body_rect() -> Rect2:
	return footprint_rect() if active else Rect2()

func _begin(next: String) -> void:
	rolling = false
	state = next
	age = 0.0

func set_suspended(value: bool) -> void:
	if dead or suspended == value: return
	suspended = value
	if species == VIPER:
		if value and state != "escaped":
			active = false
			_begin("crack")
		return
	if value and state != "entry":
		active = false
		hit_flash = 0
		_begin("idle")

func take_hit(damage: int) -> bool:
	if damage <= 0 or shot_rects().is_empty(): return false
	hp = maxi(0,hp-damage)
	hit_flash = 0.08
	if hp > 0: return false
	active = false
	dead = true
	hit_flash = 0
	_begin("death")
	return true

func mouth() -> Vector2:
	return feet+Vector2(facing*MOUTH.x,MOUTH.y)

func whip_length() -> float:
	if species != VIPER or state != "attack": return 0
	# The stream remains attached through extension, brief full reach and collapse.
	var phase := age/STRIKE
	return (RANGE-MOUTH.x-WATER_RADIUS)*clampf(minf(phase/0.35,(1.0-phase)/0.35),0,1)

func hurts(hero: Rect2) -> bool:
	if not active: return false
	for box in shot_rects():
		if box.intersects(hero): return true
	var length := whip_length()
	if length <= 0: return false
	# Separate on the screen axes and the stream normal so diagonal empty corners stay safe.
	var box := hero.grow(WATER_RADIUS)
	var end := mouth()+aim*length
	if not Rect2(mouth(),end-mouth()).abs().intersects(box,true): return false
	var normal := aim.orthogonal()
	return absf(normal.dot(box.get_center()-mouth())) <= normal.abs().dot(box.size*0.5)

func _visible(camera_left: float) -> bool:
	return is_nan(camera_left) or absf(feet.x-camera_left-480) <= 416

func _ready_to_attack(target: Vector2, limits: Vector2, camera_left: float) -> bool:
	if not _visible(camera_left): return false
	var dx := target.x-feet.x
	facing = -1 if dx < 0 else 1
	var room := feet.x-limits.x if facing < 0 else limits.y-feet.x
	return absf(dx) <= 440 and room >= 56

func _hunt(delta: float, target: Vector2, limits: Vector2, camera_left: float) -> void:
	# A late sidestep must beat the committed site. Never arm directly through a standing hero.
	if age < CRACK-SITE_LOCK:
		var goal := clampf(target.x-hero_facing*REAR_OFFSET,limits.x,limits.y)
		feet.x = move_toward(feet.x,goal,HUNT_SPEED*delta)
	if not _visible(camera_left):
		age = 0
		return
	age += delta
	if age+0.000001 < CRACK: return
	if footprint_rect().grow(8).intersects(Rect2(target-HERO_HALF,HERO_HALF*2)):
		_begin("crack")
		return
	facing = 1 if target.x > feet.x else -1
	_begin("rise")

func _lock(target: Vector2) -> void:
	aim = Vector2(facing,0)
	if species == VIPER and target.y < mouth().y-24:
		aim = Vector2(facing,-0.65).normalized()
	_begin("brace")

func step(delta: float, target: Vector2, limits: Vector2, camera_left := NAN) -> void:
	if suspended: return
	var left := delta
	while left > 0:
		if dead:
			age = minf(DEATH,age+left)
			return
		if species == VIPER:
			if state == "escaped": return
			if not is_nan(camera_left) and feet.x+64 <= camera_left:
				active = false
				_begin("escaped")
				return
			if state == "crack":
				_hunt(left,target,limits,camera_left)
				return
			if state in ["rise","brace"] and not _visible(camera_left):
				active = false
				_begin("crack")
				return
		elif state == "brace" and not _visible(camera_left): _begin("idle")
		if state == "idle":
			if not active:
				if footprint_rect().grow(8).intersects(Rect2(target-HERO_HALF,HERO_HALF*2)):
					age += left
					return
				active = true
			if _ready_to_attack(target,limits,camera_left):
				_lock(target)
			else:
				if species == HOSE:
					var old_x := feet.x
					feet.x = clampf(move_toward(old_x,target.x,85.0*left),limits.x,limits.y)
					rolling = not is_equal_approx(old_x,feet.x)
					if rolling: facing = 1 if feet.x > old_x else -1
				age += left
				hit_flash = maxf(0,hit_flash-left)
			return
		var span := duration
		match state:
			"burrow": span = BURROW
			"brace": span = brace_duration()
			"attack": span = STRIKE if species == VIPER else ROLL
			"recover": span = RECOVER
		var dt := minf(left,span-age)
		var previous := age
		age += dt
		left -= dt
		hit_flash = maxf(0,hit_flash-dt)
		if state == "entry":
			feet = source.lerp(home,smoothstep(0.2,1.0,age/duration))
		elif species == HOSE:
			var travel := 0.0
			if state == "attack": travel = SPEED*dt
			if state == "recover":
				var a := minf(previous,SKID)
				var b := minf(age,SKID)
				travel = SPEED*(b-a)*(1.0-(a+b)/(2.0*SKID))
			feet.x = clampf(feet.x+facing*travel,limits.x,limits.y)
		# Avoid an extra frame when half a second sums to just under 0.5.
		if age < span and not (species == VIPER and state in ["rise","brace"] and span-age < 0.000001): return
		match state:
			"entry":
				feet = home
				_begin("idle")
			"brace": _begin("attack")
			"attack": _begin("recover")
			"recover":
				active = species == HOSE
				_begin("burrow" if species == VIPER else "idle")
			"burrow":
				_begin("crack")
				return
			"rise":
				if footprint_rect().grow(8).intersects(Rect2(target-HERO_HALF,HERO_HALF*2)):
					_begin("burrow")
					return
				active = true
				_lock(target)
