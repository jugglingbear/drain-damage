extends RefCounted
## Entrance owns its cinematic clock; gameplay stays responsive until the freeze boundary.
const CLEAR_SECONDS := 3.0
const HOWL_SECONDS := 1.2
const ZOOM_SECONDS := 1.2
const CRAWL_SECONDS := 2.0
const REVEAL_SECONDS := 3.0
# Extra approach room is available only while deliberately flying toward an open mouth.
const MOUTH_APPROACH_X := 1000.0
const JUMP_SECONDS := 1.5
const JUMP_APEX := 120.0
const BUFFER_SECONDS := .12
const MIN_THRUST_SECONDS := .18
const MAX_THRUST_SECONDS := 0.8
const INITIAL_SPEED := 240.0
const FALL_GRAVITY := 500.0
var thrust_age := 0.0
var falling := false
var fall_speed := 0.0
var restart_age := 1.0
var jet_exhaust := 1.0
var queued_jump := false
var cut_thrust := false
var touchdown := Vector2.ZERO
var jump_age := -1.0
var jump_height := 0.0
var jump_duration := JUMP_SECONDS
var jet_boost := 0.0
var cannon := preload("res://scripts/ride_bfp.gd").new()
var flight_offset := Vector2.ZERO
var phase := ""
var age := 0.0
var total_age := 0.0
var hover_intent := Vector2.ZERO
var howl_played := false

func reset() -> void:
	cannon.reset()
	phase = ""
	age = 0
	total_age = 0
	flight_offset = Vector2.ZERO
	hover_intent = Vector2.ZERO
	howl_played = false
	jump_age = -1.0
	jump_height = 0.0
	jet_boost = 0.0
	jet_exhaust = 1.0
	thrust_age = 0.0
	falling = false
	fall_speed = 0.0
	restart_age = 1.0
	queued_jump = false
	cut_thrust = false
	touchdown = Vector2.ZERO

func controls_active() -> bool:
	return phase in ["clear","howl"]

func stage(ride: RefCounted, host: Node2D) -> void:
	if phase != "": return
	reset()
	phase = "clear"
	ride.complete = false
	host.won = false
	ride.course = {"obstacles":[]}
	ride.phase = "rest"
	ride.rest_remaining = 1.0e9
	ride.contact_latches.clear()
	ride.landing_input_remaining = 0

func duration() -> float:
	return {"clear":CLEAR_SECONDS,"howl":HOWL_SECONDS,"zoom":ZOOM_SECONDS,
		"crawl":CRAWL_SECONDS,"reveal":REVEAL_SECONDS}.get(phase,INF)

func next_phase(ride: RefCounted) -> void:
	match phase:
		"clear":
			phase = "howl"
			ride.music.stop()
			if not howl_played:
				howl_played = true
				ride.audio.play_boss_howl()
		"howl":
			phase = "zoom"
			ride.steering_input = Vector2.ZERO
			ride.steering_velocity = Vector2.ZERO
			ride.landing_input_remaining = 0
		"zoom":
			phase = "crawl"
			ride.audio.play("transformation")
		"crawl": phase = "reveal"
		"reveal":
			ride.audio.finish_transformation()
			phase = "ready"
	age = 0

func tick(ride: RefCounted, host: Node2D, delta: float, steering: Vector2, jumping: bool, firing: bool) -> void:
	if phase == "" or host.paused or host.life_state != "alive" or delta <= 0: return
	var remaining := delta
	var pressed := jumping
	while remaining > 0.000001:
		if phase == "ready" and "boss_intro" in host and host.boss_intro.active():
			if host.boss_intro.blocking():
				cannon.wait_for_release = firing
				pressed = false
			remaining = host.boss_intro.advance(remaining)
			if remaining <= 0: return
		var step := minf(remaining,duration()-age)
		if phase != "ready": cannon.wait_for_release = firing
		if controls_active(): ride.advance_boss_clear(host,step,steering,pressed,firing)
		elif phase == "ready":
			var was_airborne := jump_age >= 0
			advance_jump(step,pressed,host.rocket_jump_held() if host.has_method("rocket_jump_held") else pressed)
			# Resume only travel; the completed course's encounters remain retired.
			ride.clock += step
			ride.encounter_scroll += ride.scroll_speed*step
			if host.has_method("independent_aim_input"): cannon.aim(host.independent_aim_input())
			cannon.tick(step,firing,ride.audio)
			var previous := hover_intent
			hover_intent = hover_intent.move_toward(steering.limit_length(),step*8.0)
			var motion := (previous+hover_intent)*(.5*step)*Vector2(ride.x_speed,ride.bank_speed)
			var encounter = ride.get("ayce")
			if encounter != null and encounter.attack == "industrial-inhalation" and encounter.phase == "active":
				motion.x += ride.x_speed*.5*step
			var current: Vector2 = ride.position+flight_offset
			var limit: Vector2 = ride.TRACK_MAX
			# Forward is the escape input throughout a rear bite, including the return across screen.
			var open_jaws: bool = (encounter != null and "drawn_head" in encounter
				and encounter.attack in encounter.WINDOWS and encounter.drawn_head.get("mouth",false))
			if open_jaws and steering.x > .05:
				limit.x = MOUTH_APPROACH_X
			elif current.x > limit.x:
				# Suction alone cannot push through the usual limit. Ease back when the head leaves.
				limit.x = current.x if open_jaws else move_toward(current.x,limit.x,ride.x_speed*step)
			flight_offset = (current+motion).clamp(ride.TRACK_MIN,limit)-ride.position
			if was_airborne and jump_age < 0:
				touchdown = ride.position+flight_offset+Vector2(ride.encounter_scroll,0)
		age += step
		total_age += step
		remaining -= step
		pressed = false
		if age >= duration()-0.000001:
			next_phase(ride)
			if phase == "ready" and "boss_intro" in host: host.boss_intro.begin("ayce")
		ride.sync_hero(host)
		if phase == "ready": host.grounded = jump_age < 0

func advance_jump(delta: float, pressed: bool, held: bool) -> void:
	restart_age += delta
	# pressed is the host’s one-shot edge, including release/repress between ticks.
	if pressed and falling and jump_age >= 0:
		# Ballistic descent has a known landing time. Test the exact press instant
		# so the 120 ms window does not depend on the physics step.
		var drop := fall_speed*BUFFER_SECONDS+.5*FALL_GRAVITY*BUFFER_SECONDS*BUFFER_SECONDS
		if jump_height <= drop+.00001: queued_jump = true
	# Leave the landing step grounded so pit support is resolved before relaunch.
	if jump_age < 0 and (pressed or queued_jump):
		queued_jump = false
		jump_age = 0.0
		thrust_age = 0.0
		fall_speed = 0.0
		falling = false
		cut_thrust = false
	if jump_age < 0:
		jet_exhaust = 1.0
		return
	var remaining := delta
	if not falling:
		# A released tap still produces a readable hop. Longer holds front-load
		# lift, easing from 240 to 60 while retaining the original apex and time.
		if not held: cut_thrust = true
		var limit := MIN_THRUST_SECONDS if cut_thrust else MAX_THRUST_SECONDS
		var burn := clampf(limit-thrust_age,0,remaining)
		thrust_age += burn
		jump_age += burn
		remaining -= burn
		var taper := (INITIAL_SPEED*MAX_THRUST_SECONDS-JUMP_APEX)/pow(MAX_THRUST_SECONDS,2)
		jump_height = thrust_age*(INITIAL_SPEED-taper*thrust_age)
		jet_boost = 1.0
		jet_exhaust = 1.0
		if thrust_age >= limit-.000001:
			falling = true
			jet_boost = 0.0
			jet_exhaust = 0.0
	if falling and remaining > 0:
		jump_height -= fall_speed*remaining+.5*FALL_GRAVITY*remaining*remaining
		fall_speed += FALL_GRAVITY*remaining
		jump_age += remaining
		if jump_height <= 0:
			jump_age = -1.0
			jump_height = 0.0
			jet_boost = 0.0
			jet_exhaust = 1.0
			restart_age = 0.0
