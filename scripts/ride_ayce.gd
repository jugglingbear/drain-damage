extends RefCounted
## Track coordinates are relative to the scrolling camera; holes move with the floor.
const Barrage = preload("res://scripts/ayce_barrage.gd")
const Track = preload("res://scripts/ride_showcase_model.gd")
const WINDOWS := ["head-on-hunger","industrial-inhalation","tongue-tripwire"]
const ATTACKS := ["rear-end-buffet","head-on-hunger","sushi-buffet","shark-attack",
	"taste-your-fear","industrial-inhalation","tongue-tripwire"]
const INTAKE_BANKS := [256.0,391.0,310.0,408.0,271.0,351.0]
const INTAKE_RUN := 1.85
const INTAKE_SWALLOW := .50
const BITE_PERIOD := .75
const BITE_CONTACT := .45
const BITE_STEP := 90.0
const FIRST_EDGE := 80.0
const HOME := Rect2(555,140,393.93,360)
var max_hits: int = preload("res://scripts/combat_data.gd").monster("ayce").health.spawn_hp
var rng := RandomNumberGenerator.new()
var sushi_rng := RandomNumberGenerator.new()
var last_sushi_lane := ""
var sushi_piece := 0
var attack := ""
var phase := "approach"
var age := 0.0
var length := 1.0
var head_rect := HOME
var water_y := 0.0
var immersion := 0.0
var splash := 0.0
var mouth_open := false
var hazards: Array[Dictionary] = []
# Preserve the actual opening even if the bite has already entered recovery.
var front_fall := Rect2()
var hits := 0
var last_release := -1
var hit_flash := 0.0
var drawn_head := {}
var missed_windows := 0
var origin := Vector2.ZERO
var target := Vector2.ZERO
var bank := 330.0
var spawned := 0
var hazard_serial := 0
var sequence := 0
var next_spawn := 0.0
var strike_point := Vector2.ZERO
var strike_live := false
var barrage_rng := RandomNumberGenerator.new()
var barrage_columns: Array[int] = []
var barrage_last_spit := -1.0
var barrage_impacts := 0
var barrage_heavy := false
var jaw_close := 0.0
var mirrored := false

func begin(seed_value: int) -> void:
	rng.seed = seed_value ^ 0x41594345
	# Keep volley rolls independent of the encounter order on retry.
	barrage_rng.seed = seed_value ^ 0x44524f50
	sushi_rng.seed = seed_value ^ 0x53555348
	last_sushi_lane = ""
	sushi_piece = 0
	select_attack()

func progress() -> float:
	return clampf(age/length,0,1)

func select_attack() -> void:
	var pool: Array = WINDOWS.duplicate() if missed_windows >= 2 else ATTACKS.duplicate()
	pool.erase(attack)
	attack = pool[rng.randi_range(0,pool.size()-1)]
	missed_windows = 0 if attack in WINDOWS else missed_windows+1
	phase = "approach"
	age = 0
	length = 1.2
	origin = head_rect.position
	bank = rng.randf_range(275,385)
	target = HOME.position
	match attack:
		"rear-end-buffet": target = Vector2(-260,165)
		"sushi-buffet","taste-your-fear": target = Vector2(470,64)
		"shark-attack": target = Vector2(925,550)
	strike_live = false
	if attack == "taste-your-fear":
		barrage_columns = Barrage.schedule(barrage_rng)
		barrage_last_spit = -1.0
	spawned = 0
	next_spawn = 0
	sequence += 1

func spit_sushi() -> void:
	var count := sushi_rng.randi_range(2,3)
	var lanes := ["far","near","split" if count == 2 else "full"]
	# A full-width volley needs a jump. Leave time to land before another one.
	lanes.erase(last_sushi_lane)
	last_sushi_lane = lanes[sushi_rng.randi_range(0,lanes.size()-1)]
	var targets := [272,328] if count == 2 else [260,302,344]
	match last_sushi_lane:
		"near": targets = [388,332] if count == 2 else [400,358,316]
		"split": targets = [277,383]
		"full": targets = [278,330,382]
	for destination: int in targets:
		emit_hazard("sushi",Rect2(754,312,56,36),Vector2(-220,0),28,sushi_piece%6)
		sushi_piece += 1
		hazards.back().flight_age = 0.0
		hazards.back().bank_target = float(destination)
		hazards.back().sushi_lane = last_sushi_lane

func emit_hazard(kind: String, rect: Rect2, velocity: Vector2, height := 0.0, variant := 0) -> void:
	hazard_serial += 1
	hazards.append({"id":"ayce-%d" % hazard_serial,"owner":sequence,"kind":kind,"rect":rect,"velocity":velocity,"height":height,"variant":variant})

func pulse(ride: RefCounted) -> void:
	var step_x: float = ride.scroll_speed
	# If already airborne, place the leading edge past any committed landing, even at the front anchor.
	var opening_x := 770.0
	if ride.boss_entrance.jump_age >= 0:
		opening_x = maxf(opening_x,ride.TRACK_MAX.x+Track.HALF.x+step_x*(ride.boss_entrance.jump_duration+.22))
	match attack:
		"head-on-hunger":
			if spawned == 0 and age >= 4.8:
				strike_point = Vector2(opening_x,330)
				strike_live = true
				emit_hazard("hole",Rect2(opening_x,205,640,250),Vector2(-step_x,0))
				hazards.back()["front_bite"] = true
			else: return
		"rear-end-buffet":
			if spawned >= 4 or age+1e-7 < BITE_CONTACT+spawned*BITE_PERIOD: return
			var edge := FIRST_EDGE+spawned*BITE_STEP
			if spawned == 0:
				emit_hazard("hole",Rect2(-690,205,edge+690,250),Vector2.ZERO)
			else:
				for h in hazards:
					if h.owner == sequence and h.kind == "hole":
						h.rect = Rect2(-690,205,edge+690,250)
			next_spawn = BITE_CONTACT+(spawned+1)*BITE_PERIOD-1e-7
		"sushi-buffet":
			spit_sushi()
			next_spawn += 1.15
		"industrial-inhalation":
			if spawned >= INTAKE_BANKS.size(): return
			var lane: float = INTAKE_BANKS[spawned]
			if bank < 330: lane = 660-lane
			emit_hazard("debris",Rect2(-163,lane-16,56,32),Vector2.ZERO,28,(spawned+sequence)%6)
			hazards.back().source_bank = lane
			hazards.back().flight_age = 0.0
			next_spawn += .59
		"tongue-tripwire":
			if spawned == 0 and age >= 2.4:
				var low_bank := 250.0 if bank < 330 else 330.0
				var high_bank := 330.0 if bank < 330 else 250.0
				emit_hazard("tongue",Rect2(970,low_bank,100,80),Vector2(-410,0),18)
				emit_hazard("tongue",Rect2(970,high_bank,100,80),Vector2(-410,0),86)
			else: return
		"taste-your-fear":
			if spawned >= barrage_columns.size(): return
			Barrage.launch(self)
			barrage_last_spit = age
			next_spawn += Barrage.PERIOD
		"shark-attack":
			if spawned == 0:
				emit_hazard("nose",Rect2(810,bank,85,42),Vector2(-300,rng.randf_range(-60,60)),12)
			else:
				for h in hazards:
					if h.kind == "nose":
						h.velocity.y = clampf((ride.position.y+ride.boss_entrance.flight_offset.y-h.rect.get_center().y)*1.4+rng.randf_range(-38,38),-80,80)
			next_spawn += rng.randf_range(.65,1.15)
	spawned += 1

func overhead_weight() -> float:
	if attack != "taste-your-fear": return 0
	if phase == "approach": return smoothstep(0,1,progress())
	if phase == "recover": return 1-smoothstep(0,.75,progress())
	return 1

func rear_weight() -> float:
	if attack != "rear-end-buffet": return 0
	if phase == "approach": return smoothstep(.25,1,progress())
	if phase == "recover": return 1-smoothstep(0,.7,progress())
	return 1

func bite_elapsed() -> float:
	if attack != "rear-end-buffet" or phase != "active" or spawned == 0: return INF
	return maxf(0,age-BITE_CONTACT-(spawned-1)*BITE_PERIOD)

func bite_shake() -> Vector2:
	var t := bite_elapsed()
	if t >= .24: return Vector2.ZERO
	return Vector2(sin(94*t+.8),cos(78*t))*3.5*pow(1-t/.24,2)

func bite_edge() -> float:
	# Reach for the next intact strip only after swallowing the previous one.
	var step := 0.0
	for i in range(1,4):
		step += smoothstep(i*BITE_PERIOD-.08,i*BITE_PERIOD+.37,age)
	return FIRST_EDGE+BITE_STEP*step

func advance(ride: RefCounted, dt: float) -> void:
	hit_flash = maxf(0,hit_flash-dt)
	age += dt
	var p := progress()
	mouth_open = phase == "active" and attack in WINDOWS and (attack != "head-on-hunger" or age < 4.1)
	if phase == "approach":
		head_rect.position = origin.lerp(target,smoothstep(0,1,p))
		if attack == "rear-end-buffet":
			mirrored = p >= .5
			head_rect.position = origin.lerp(Vector2(965,165),smoothstep(0,.49,p)) if not mirrored else Vector2(-410,165).lerp(target,smoothstep(.5,1,p))
		elif attack == "shark-attack":
			head_rect.position = HOME.position
	elif phase == "active":
		if strike_live:
			strike_point.x -= ride.scroll_speed*dt
		if attack == "rear-end-buffet":
			while spawned < 4 and age+1e-7 >= BITE_CONTACT+spawned*BITE_PERIOD:
				pulse(ride)
		elif age >= next_spawn:
			var suit: RefCounted = ride.boss_entrance
			# A new heavy warning must leave the current jump time to land before
			# the nearest possible pit reaches the forward movement limit.
			if attack == "taste-your-fear" and spawned < barrage_columns.size() and spawned%2 == 0 \
					and suit.jump_age >= 0 and not suit.falling and suit.jump_duration-suit.jump_age > .79:
				next_spawn += dt
				length += dt
			else:
				pulse(ride)
		head_rect.position = target + Vector2(0,sin(age*3)*5)
		match attack:
			"head-on-hunger":
				head_rect.position.x -= 300*smoothstep(4.1,4.8,age)
	elif phase == "recover":
		head_rect.position = origin.lerp(HOME.position,smoothstep(0,1,p))
		if attack == "rear-end-buffet":
			mirrored = p < .5
			head_rect.position = origin.lerp(Vector2(-410,165),smoothstep(0,.49,p)) if mirrored else Vector2(965,165).lerp(HOME.position,smoothstep(.5,1,p))
		elif attack == "shark-attack":
			head_rect.position = HOME.position
	for h in hazards:
		if h.has("barrage_mask"):
			Barrage.advance(self,h,ride.scroll_speed,dt)
			continue
		var rect: Rect2 = h.rect
		if h.kind == "debris":
			h.flight_age += dt
			var fraction := clampf(float(h.flight_age)/INTAKE_RUN,0,1)
			var travel := fraction*(.52+.48*fraction)
			var lane := lerpf(h.source_bank,330,.29*travel)
			h.rect.position = Vector2(lerpf(-135,744,travel),lane)-rect.size*.5
			continue
		var move_time := dt
		if h.kind == "sushi":
			var before := float(h.get("flight_age",0.0))
			h.flight_age = before+dt
			# Rendering brings the food from the mouth to this track point first.
			move_time = maxf(0.0,h.flight_age-.26)-maxf(0.0,before-.26)
		rect.position += Vector2(h.velocity)*move_time
		if h.kind == "sushi":
			# Separate while leaving the mouth so the lane is established before
			# even the forward-most rider can touch a piece.
			rect.position.y = lerpf(330,h.bank_target,smoothstep(.06,.46,h.flight_age))-rect.size.y*.5
		if h.kind == "nose" and phase == "active" and h.owner == sequence:
			if rect.position.x < 155: h.velocity.x = absf(h.velocity.x)
			if rect.position.x > 800: h.velocity.x = -absf(h.velocity.x)
			if rect.position.y < 254 or rect.position.y > 390: h.velocity.y = -signf(rect.position.y-330)*absf(h.velocity.y)
		h.rect = rect
	for i in range(hazards.size()-1,-1,-1):
		if hazards[i].kind == "nose" and phase == "recover" and age >= .60:
			hazards.remove_at(i)
			continue
		if hazards[i].kind == "debris" and hazards[i].flight_age >= INTAKE_RUN+INTAKE_SWALLOW:
			hazards.remove_at(i)
			continue
		var r: Rect2 = hazards[i].rect
		if (r.end.x < -100 and hazards[i].kind != "debris") or (r.position.x > 1450 and hazards[i].velocity.x > 0): hazards.remove_at(i)
	if age < length: return
	match phase:
		"approach":
			phase = "active"
			mouth_open = attack in WINDOWS
			length = 5.4 if attack in WINDOWS else 3.0
			if attack == "taste-your-fear": length = Barrage.DURATION
		"active":
			phase = "recover"
			mouth_open = false
			length = 1.6
			strike_live = false
			origin = head_rect.position
			for h in hazards:
				if h.owner == sequence and attack == "rear-end-buffet": h.velocity = Vector2(-ride.scroll_speed,0)
				if h.owner == sequence and h.kind == "nose": h.velocity = Vector2(420,0)
		"recover":
			select_attack()
	age = 0

func align_presentation(view: Node3D, _rider: Vector2, _height: float) -> void:
	if not is_instance_valid(view) or not view.configured: return
	head_rect.size = HOME.size
	jaw_close = 0
	immersion = 0
	splash = 0
	# Intersect the projected channel center with the head's horizontal anchor.
	# Both camera headings slope the water differently. Keep the jaw on that plane.
	var a: Vector2 = view.camera.unproject_position(view.world(Vector2(0,355)))
	var b: Vector2 = view.camera.unproject_position(view.world(Vector2(1000,355)))
	var cx := head_rect.get_center().x
	var spit_weight := 0.0
	if attack == "sushi-buffet":
		spit_weight = smoothstep(0,.6,progress()) if phase == "approach" else 1.0
		if phase == "recover": spit_weight = 1-smoothstep(0,1,progress())
		cx = lerpf(cx,804,spit_weight)
	if b.y < a.y:
		a = view.camera.unproject_position(view.world(Vector2(0,399)))
		b = view.camera.unproject_position(view.world(Vector2(1000,399)))
	var surface := lerpf(a.y,b.y,(cx-a.x)/(b.x-a.x))
	water_y = surface
	var t := progress() if phase == "approach" and attack != "shark-attack" else 1.0
	var scale := lerpf(.74,1.0,smoothstep(295,380,surface))
	if attack == "sushi-buffet":
		# Each heave starts near the apex. Wind up before the volley, then land and settle.
		var cycle := age-length if phase == "approach" else age
		t = clampf((fposmod(cycle+.46,1.15) if cycle >= -.46 and cycle < 2.99 else 1.15)/1.15,0,1)
		if phase == "recover": t = 1
		scale = lerpf(scale,minf(.74,maxf(.52,(surface-132)/320)),spit_weight)
	var spring := clampf((t-.22)/.52,0,1)
	var lift := 4*spring*(1-spring)
	var compression := .14*sin(PI*clampf(t/.22,0,1))
	var settle := clampf((t-.74)/.26,0,1)
	compression += .14*sin(TAU*settle)*(1-settle)-.055*lift
	splash = sin(PI*settle)
	head_rect.size = HOME.size*scale*Vector2(1+compression*.55,1-compression)
	var base := surface+sin(age*4)*3
	var rise := minf(104,maxf(0,surface-head_rect.size.y*.84-67))
	head_rect.position = Vector2(cx-head_rect.size.x*.5,base-head_rect.size.y*.84-rise*lift)
	immersion = clampf((head_rect.end.y-surface)/head_rect.size.y,0,.24)
	if phase == "recover":
		var blend := smoothstep(0,.65,progress())
		head_rect.position.y = lerpf(origin.y,head_rect.position.y,blend)
		if attack in ["taste-your-fear","shark-attack","head-on-hunger"]: immersion *= blend
	if attack == "taste-your-fear":
		var weight := overhead_weight()
		var recoil := 0.0
		if phase == "active" and spawned > 0:
			recoil = 7.0*sin(PI*clampf((age-barrage_last_spit)/.25,0,1))
		var high := Vector2(885,138-recoil+2*sin(age*4))
		var center := head_rect.get_center().lerp(high,weight)
		head_rect.size = head_rect.size.lerp(HOME.size*.93,weight)
		head_rect.position = center-head_rect.size*.5
		immersion *= 1-weight
	if attack == "shark-attack":
		var dive := smoothstep(.10,.87,progress()) if phase == "approach" else 1-smoothstep(.43,1,progress())
		immersion = lerpf(.16,1.0,dive)
		head_rect.position.y = surface-head_rect.size.y*(1-immersion)
		splash = sin(PI*dive)
	if phase != "active" or attack != "head-on-hunger" or age < 3.8: return
	var resting := head_rect.position
	var windup := smoothstep(3.8,4.12,age)
	var travel := smoothstep(4.12,4.8,age)
	var rim := strike_point if strike_live else Vector2(770.0,330)
	var jaw: Vector2 = view.camera.unproject_position(view.world(rim))
	# The leading jaw strikes the near edge of the same opening sampled for support.
	jaw_close = smoothstep(4.62,4.8,age)*(1-smoothstep(4.96,5.18,age))
	var seam := Vector2(.24,.80).lerp(Vector2(.3163,.4771),jaw_close)
	var tooth_offset := head_rect.size*seam
	head_rect.position = (resting+Vector2(170,-105)*windup).lerp(jaw-tooth_offset,travel)
	immersion *= 1-windup

func contact(point: Vector2, height: float, airborne: bool) -> String:
	front_fall = Rect2()
	var footprint := Rect2(point-Track.HALF,Track.HALF*2)
	for h in hazards:
		if h.kind == "incoming": continue
		if h.kind == "nose" and phase == "recover": continue
		if h.kind == "debris" and h.flight_age >= INTAKE_RUN: continue
		if h.kind == "sushi" and float(h.get("flight_age",0.0)) < .26: continue
		var overlap: Rect2 = footprint.intersection(h.rect)
		if not overlap.has_area(): continue
		if h.kind == "hole":
			if (not airborne or height <= 5) and overlap.get_area() >= footprint.get_area()*Track.PIT_FALL_FRACTION:
				if h.get("front_bite",false): front_fall = h.rect
				return "fall"
		elif h.kind == "float":
			if height <= 18: return "hit"
		elif h.kind == "tongue":
			if height <= float(h.height)+38: return "hit"
		elif h.kind in ["sushi","debris"]:
			# Food top is center+28; the hero's feet already hover25 above the track.
			if height+25.0 <= float(h.height)+28.0: return "hit"
		elif absf(height-float(h.height)) < 40: return "hit"
	return ""

# The schedule predicts openings for encounter planning. Once projected, the
# visible jaws decide contact, including approach and recovery between attacks.
func accepts_beam() -> bool:
	return drawn_head.get("mouth",false) if not drawn_head.is_empty() else mouth_open

func record_shot(release_id: int) -> bool:
	if not accepts_beam() or release_id == last_release or hits >= max_hits: return false
	last_release = release_id
	hit_flash = .32
	hits += 1
	return true
