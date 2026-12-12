extends SceneTree
const Game = preload("res://scripts/integrated_first_call.gd")
const Street = preload("res://scripts/residential_street.gd")
var failures: Array[String] = []

func _initialize() -> void: call_deferred("run")

func exercise(game, hz: int, muted: bool) -> void:
	var street = Street.new()
	game.residential = null
	game.reset_game()
	if not street.configure(game):
		failures.append("configuration")
		return
	game.residential = street
	street.start(game)
	street.age = street.LID_CLOSED
	game.player = Vector2(5420-13,410)
	game.restart_guard_device = -1
	var dt := 1.0/hz
	game._physics_process(dt)
	var a = street.encounters.actors[0]
	game.player.x = 5840-13
	AudioServer.set_bus_mute(0,muted)
	var impact := -1
	var point := Vector2.ZERO
	var landed := false
	var pursued := false
	for tick in hz*14:
		game._physics_process(dt)
		if a.in_foreground() and (not a.shot_rects().is_empty() or a.hurts(a.footprint_rect())):
			failures.append("foreground collision")
		if street.glass_age == 0:
			if impact >= 0: failures.append("duplicate impact")
			impact = tick
			point = street.glass_center
			if point != a.impact_point or not Rect2(300,210,361,141).has_point(point):
				failures.append("jaw and glass registration")
			if absf(a.age-.30/.67)>dt+.0001: failures.append("impact timing")
			if is_instance_valid(street.thud_voice) == muted: failures.append("mute")
			game.set_paused(true)
			for frame in hz: game._physics_process(dt)
			if street.glass_age != 0 or (not muted and not street.thud_voice.stream_paused):
				failures.append("pause")
			game.set_paused(false)
			AudioServer.set_bus_mute(0,false)
		if impact < 0: continue
		if street.glass_center != point: failures.append("moving crack")
		var elapsed := (tick-impact)*dt
		if elapsed <= 10 and street.glass_opacity() < .999: failures.append("short hold")
		if elapsed > 10.25 and elapsed < 10.4 and not (street.glass_opacity()>0 and street.glass_opacity()<1):
			failures.append("fade")
		if a.state == "landing": landed = a.feet.y == street.layout.floor_y
		if a.state == "pursue":
			pursued = true
			a.take_hit(999)
		if elapsed > 10.7: break
	if impact < 0 or not landed or not pursued or street.glass_opacity() != 0:
		failures.append("impact, return or expiry")
	street._impact(game)
	street.start(game,true)
	if street.glass_opacity() > 0 or street.thud_voice.playing: failures.append("retry")
	var xs := {}
	var ys := {}
	for attempt in 5:
		street.start(game,true)
		street.age = street.LID_CLOSED
		game.player = Vector2(5407,410)
		game._physics_process(dt)
		game.player.x = 5827
		for frame in hz*3:
			game._physics_process(dt)
			if street.glass_age == 0: break
		if street.glass_age != 0: failures.append("missing retry impact")
		xs[street.glass_center.x] = true
		ys[street.glass_center.y] = true
	if xs.size() < 2 or ys.size() < 2: failures.append("fixed retry target")
	street.dispose_audio()

func run() -> void:
	var game = Game.new()
	game.hide()
	root.add_child(game)
	while not game.startup_complete: await process_frame
	game.set_physics_process(false)
	game.set_process(false)
	var muted := AudioServer.is_bus_mute(0)
	for employee in game.Crew.EMPLOYEES:
		game.employee = employee
		for hz in [30,60,120]:
			for silent in [true,false]: exercise(game,hz,silent)
	AudioServer.set_bus_mute(0,muted)
	game.queue_free()
	await process_frame
	print(JSON.stringify({"cases":12,"failures":failures}))
	quit(0 if failures.is_empty() else 1)
