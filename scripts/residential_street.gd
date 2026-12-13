extends RefCounted
## Direct Residential playtest. Campaign transfer and the apartment interior are separate work.

const Works = preload("res://scripts/residential_works.gd")
var works := Works.new()
const Encounters = preload("res://scripts/residential_encounters.gd")
const PlugUgly = preload("res://scripts/plug_ugly.gd")
const METAL_HIT = preload("res://assets/audio/sfx/plug-ugly-hit-v2/hit.wav")
const HIT_INTERVAL := 0.065
var metal_voice: AudioStreamPlayer
var next_hit: Dictionary = {}
const MonsterView = preload("res://scripts/plug_ugly_view.gd")
const StreetActor = preload("res://scripts/residential_monster.gd")
const AirActor = preload("res://scripts/residential_air_actor.gd")
const Cobra = preload("res://scripts/flying_cobra.gd")
var flight := preload("res://scripts/flying_cobra_audio.gd").new()
const Downspout = preload("res://scripts/downspout.gd")
var spouts: Array[Downspout] = []
const AirView = preload("res://scripts/residential_air_view.gd")
const SkyView = preload("res://scripts/residential_sky_view.gd")
const StreetView = preload("res://scripts/residential_monster_view.gd")
# Full replacement strips include room for lifted concrete above the ordinary rear edge.
const RAISED_BACK := 24
const RAISED_PANELS := [1,4]

const ROOT := "res://assets/world/residential/"
const ARRIVAL := 1.25
const SCREEN := 960.0
const MANHOLE_OFFSET := 72.0
const COLLAPSE_FRAMES := 4
const COLLAPSE_FPS := 6.0
const COLLAPSE_MARGIN := 40.0
const FOUNTAIN_FRAMES := 8
const FOUNTAIN_FPS := 12.0
const BREAK_SURFACE := 0.28
const TAKEOFF := 0.60
const FULL_PRESSURE := 0.72
const TAPER := ARRIVAL+2.0
const DRY := TAPER+1.6
const LID_CLOSED := DRY+0.32
const CONTACT_HEIGHT := 114.0
const HERO_HEIGHT := 68.0
var layout: Dictionary
var art: Dictionary = {}
var portrait: Texture2D
var source: Rect2
var geyser_voice: AudioStreamPlayer
const GLASS := preload("res://assets/bestiary/rainsnake/glass-v2.png")
const THUD := preload("res://assets/audio/sfx/rainsnake-glass-v1/thud.wav")
const GLASS_HOLD := 10.0
const GLASS_SIZE := Vector2(640,480)
var glass_center := Vector2.ZERO
var impact_rng := RandomNumberGenerator.new()
const GLASS_FADE := 0.65
var glass_age := GLASS_HOLD+GLASS_FADE
var thud_voice: AudioStreamPlayer
const Burnout = preload("res://scripts/hose_burnout_audio.gd")
var burnout_voices: Dictionary = {}
var encounters := Encounters.new()
var age := 0.0
var active_seconds := 0.0
var doorway_time := 0.0
var _up_was_held := false
var _fall_start := 0.0
var _fall_center := 0.0
var _fall_duration := 0.0

static func pavement_path(panel: int) -> String:
	var folder := "buckles-v2" if panel in RAISED_PANELS else "extension-v1"
	return folder+"/sidewalk-%02d" % panel

func configure(host: Node2D) -> bool:
	layout = JSON.parse_string(FileAccess.get_file_as_string("res://data/residential.json"))
	spouts.clear()
	var outlets := {}
	for spec: Dictionary in layout.get("downspouts",[]):
		if spec.get("id","").is_empty() or outlets.has(spec.id) or spec.get("outlet",[]).size() != 2:
			return false
		var spout := Downspout.new(spec,layout.floor_y)
		if not SkyView.MOUNTS.has(spout.mount): return false
		if spout.outlet.y < 80 or spout.outlet.y >= layout.floor_y: return false
		for interval in layout.quiet_ranges:
			if spout.outlet.x+Downspout.WIDTH/2 > interval[0] and spout.outlet.x-Downspout.WIDTH/2 < interval[1]:
				return false
		outlets[spec.id] = true
		spouts.append(spout)
	# A live hose must replace exactly one matching fixture without shifting on admission.
	var sources := {}
	for spec in layout.encounters:
		if spec.species == StreetActor.HOSE: sources[spec.id] = spec.arrival.source
	for fixture in layout.get("dormant_props",[]):
		if fixture.species != StreetActor.HOSE or fixture.feet.size() != 2: return false
		if fixture.encounter_id == null: continue
		if sources.get(fixture.encounter_id) != fixture.feet: return false
		sources.erase(fixture.encounter_id)
	return sources.is_empty() and encounters.configure(layout,host.difficulty,host.run_seed)

func prepare(host: Node2D, yield_frame := Callable()) -> bool:
	if not configure(host): return false
	if not await prepare_street(host,yield_frame): return false
	return works.prepare() and MonsterView.prepare() and StreetView.prepare() and AirView.prepare() and SkyView.prepare()

func prepare_street(host: Node2D, yield_frame := Callable()) -> bool:
	var extension: float = layout.width-layout.street_panels.size()*SCREEN
	if extension <= 0 or layout.door_x >= layout.barrier_x or layout.barrier_x >= layout.sinkhole_x or layout.sinkhole_x >= layout.width:
		push_error("City needs a supported entrance before the collapsed street")
		return false
	var names := ["hose-mounts-v1/hardware","manhole","lid","sinkhole/backdrop","sinkhole/barrier-off","sinkhole/barrier-on"]
	for i in FOUNTAIN_FRAMES: names.append("fountain-tall-v1/frame-%d" % i)
	for i in COLLAPSE_FRAMES: names.append("sinkhole/frame-%d" % i)
	names.append_array(layout.street_panels)
	for i in layout.street_panels.size(): names.append(pavement_path(i+1))
	for name in names:
		var source_texture: Texture2D = load(ROOT+name+".png")
		if source_texture == null: return false
		var expected := Vector2.ZERO
		if name in layout.street_panels: expected = Vector2(SCREEN,layout.sidewalk_back_y)
		elif name.begins_with("buckles-v2/"): expected = Vector2(SCREEN,100+RAISED_BACK)
		elif name.begins_with("extension-v1/sidewalk-"): expected = Vector2(SCREEN,100)
		elif name == "hose-mounts-v1/hardware": expected = Vector2(48,48)
		elif name == "sinkhole/backdrop": expected = Vector2(extension,layout.sidewalk_back_y)
		elif name.begins_with("fountain-tall-v1/"): expected = Vector2(144,472)
		elif name.begins_with("sinkhole/barrier-"): expected = Vector2(84,100)
		elif name.begins_with("sinkhole/frame-"):
			expected = Vector2(layout.width-layout.sinkhole_x+COLLAPSE_MARGIN,100+COLLAPSE_MARGIN)
		if expected != Vector2.ZERO and source_texture.get_size() != expected*2:
			push_error("Unexpected City scenery dimensions: "+name)
			return false
		# At half size, nearest sampling lands between source pixels and can flip as the
		# camera scrolls. Filter only scenery, keeping the full artwork for larger windows.
		var scenery := CanvasTexture.new()
		scenery.diffuse_texture = source_texture
		scenery.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		art[name] = scenery
		if yield_frame.is_valid(): await yield_frame.call()
	var poses: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(
		"res://assets/world/first-call/portal-departure-manifest-v1.json"))
	var pose: Dictionary = poses.heroes[host.difficulty][host.employee.id]
	portrait = load("res://"+str(pose.path))
	var r: Array = pose.source_rect
	source = Rect2(r[0],r[1],r[2],r[3])
	return portrait != null

func glass_opacity() -> float:
	return 1.0-smoothstep(GLASS_HOLD,GLASS_HOLD+GLASS_FADE,glass_age)

func _impact(host: Node) -> void:
	glass_age = 0.0
	if AudioServer.is_bus_mute(0): return
	if not is_instance_valid(thud_voice):
		thud_voice = AudioStreamPlayer.new()
		thud_voice.stream = THUD
		host.add_child(thud_voice)
	thud_voice.play()

func _metal_hit(host: Node, actor: PlugUgly) -> void:
	if active_seconds < next_hit.get(actor.id,-INF): return
	next_hit[actor.id] = active_seconds+HIT_INTERVAL
	if AudioServer.is_bus_mute(0): return
	if not is_instance_valid(metal_voice):
		metal_voice = AudioStreamPlayer.new()
		metal_voice.stream = METAL_HIT
		metal_voice.volume_db = -7
		# Let adjacent strikes ring through the next shot without accumulating voices.
		metal_voice.max_polyphony = 3
		host.add_child(metal_voice)
	metal_voice.play()

func set_audio_paused(value: bool) -> void:
	flight.set_paused(value)
	works.set_paused(value)
	if is_instance_valid(metal_voice):
		if AudioServer.is_bus_mute(0): metal_voice.stop()
		metal_voice.stream_paused = value
	if is_instance_valid(thud_voice):
		if AudioServer.is_bus_mute(0): thud_voice.stop()
		thud_voice.stream_paused = value
	for sound in burnout_voices.values(): sound.set_paused(value)
	if is_instance_valid(geyser_voice):
		if AudioServer.is_bus_mute(0): geyser_voice.stop()
		geyser_voice.stream_paused = value

func stop_audio() -> void:
	flight.stop()
	works.stop()
	next_hit.clear()
	if is_instance_valid(metal_voice):
		metal_voice.stop()
		metal_voice.stream_paused = false
	if is_instance_valid(thud_voice):
		thud_voice.stop()
		thud_voice.stream_paused = false
	for sound in burnout_voices.values(): sound.stop()
	if is_instance_valid(geyser_voice):
		geyser_voice.stop()
		geyser_voice.stream_paused = false

func dispose_audio() -> void:
	flight.dispose()
	works.dispose()
	if is_instance_valid(metal_voice): metal_voice.queue_free()
	metal_voice = null
	if is_instance_valid(thud_voice): thud_voice.queue_free()
	thud_voice = null
	for sound in burnout_voices.values(): sound.dispose()
	burnout_voices.clear()
	if is_instance_valid(geyser_voice): geyser_voice.queue_free()
	geyser_voice = null

func _advance_geyser_audio(host: Node, previous: float) -> void:
	if previous >= DRY: return
	if age >= DRY:
		if is_instance_valid(geyser_voice): geyser_voice.stop()
	elif previous < BREAK_SURFACE and age >= BREAK_SURFACE and not AudioServer.is_bus_mute(0):
		if not is_instance_valid(geyser_voice):
			geyser_voice = AudioStreamPlayer.new()
			geyser_voice.volume_db = -3.0
			geyser_voice.stream = preload("res://assets/audio/sfx/city-geyser-v1/geyser.wav")
			host.add_child(geyser_voice)
		geyser_voice.play(age-BREAK_SURFACE)

func start(host: Node2D, retry := false) -> void:
	stop_audio()
	encounters.reset()
	for spout in spouts: spout.reset()
	works.reset()
	host.pit_falling = false
	_fall_duration = 0
	glass_age = GLASS_HOLD+GLASS_FADE
	age = LID_CLOSED if retry else 0.0
	active_seconds = 0
	doorway_time = 0
	_up_was_held = _door_up_held()
	host.dialogue.finish()
	host.dialogue.awaiting_release = false
	host.dialogue.release_guard = 0
	host.hero_death_audio.stop()
	host.starter_weapon_audio.stop()
	host.shots.clear()
	host.specials.configure(host.employee.id,"residential")
	# This direct trial has the ordinary starter shot only.
	host.specials.budgets["residential:"+host.employee.id] = 0
	host.kills = 0
	host.player_kills = 0
	host.won = false
	host.life_state = "alive"
	host.health = host.employee.max_health
	host.invulnerable = 0
	host.hurt_time = 0
	host.death_time = 0
	host.death_ground_time = 0
	host.animation_state = "idle"
	host.animation_time = 0
	host.fire_timer = 0
	host.jump_buffer = 0
	host.coyote = 0
	host.facing = 1
	host.current_aim = Vector2.RIGHT
	host.grounded = true
	host.velocity = Vector2.ZERO
	host.player = Vector2(layout.spawn_x-host.PLAYER_SIZE.x*.5,layout.floor_y-host.PLAYER_SIZE.y)
	host.camera_x = 0
	host.queue_redraw()

func move(pos: Vector2, velocity: Vector2, size: Vector2, delta: float) -> Dictionary:
	return works.move(layout,pos,velocity,size,delta)

func _door_up_held() -> bool:
	return Input.is_action_pressed("move_up") or Input.is_action_pressed("ui_up")

func _at_door(host: Node2D) -> bool:
	return host.grounded and absf(host.player.x+host.PLAYER_SIZE.x*.5-layout.door_x) <= 12

func _fall_into_trench(host: Node2D) -> void:
	# The footprint is already past the lethal threshold. Preserve inward travel
	# while the shared death sequence handles gravity, lives and the retry prompt.
	host.begin_pit_fall()
	host.grounded = false
	host.invulnerable = 0
	_fall_start = host.player.x
	var half_width: float = host.PLAYER_SIZE.x*.5
	for pit in layout.geometry.pits:
		if _fall_start+half_width < pit[0] or _fall_start+half_width > pit[1]: continue
		_fall_center = (pit[0]+pit[1])*.5-half_width
		# A missed jump arrives faster than a walking fall. Settle within the
		# same vertical distance in either case, before the feet leave the frame.
		var speed: float = host.velocity.y
		_fall_duration = (sqrt(speed*speed+2*host.GRAVITY*60)-speed)/host.GRAVITY
		break

func tick(host: Node2D, delta: float) -> void:
	var up_held := _door_up_held()
	var pressed_here := up_held and not _up_was_held and _at_door(host)
	_up_was_held = up_held
	if host.paused or host.won or host.restart_inputs_held(): return
	if host.life_state != "alive":
		stop_audio()
		host.step_death(delta)
		if host.pit_falling and _fall_duration > 0:
			var remaining := clampf(1-host.death_time/_fall_duration,0,1)
			host.player.x = lerpf(_fall_center,_fall_start,remaining*remaining)
		return
	glass_age = minf(GLASS_HOLD+GLASS_FADE,glass_age+delta)
	var previous := age
	age = minf(age+delta,LID_CLOSED)
	_advance_geyser_audio(host,previous)
	if previous < ARRIVAL: return
	if doorway_time > 0:
		doorway_time += delta
		if doorway_time >= .65:
			host.won = true
			host.update_completion_button()
		return
	active_seconds += delta
	works.advance(delta)
	host.step_player(delta)
	if host.pit_falling:
		flight.stop()
		_fall_into_trench(host)
		return
	var hero := Rect2(host.player,host.PLAYER_SIZE)
	host.camera_x = clampf(hero.get_center().x-320,0,layout.width-SCREEN)
	encounters.tick(delta,hero,host.camera_x,false,host.facing)
	for actor in encounters.actors:
		if not actor is AirActor: continue
		if actor.state == "launch" and actor.impact_point == Vector2.ZERO:
			# Cosmetic randomness stays independent of the encounter seed, including on retry.
			actor.impact_point = Vector2(impact_rng.randi_range(300,660),impact_rng.randi_range(210,350))
		if actor.struck_glass:
			glass_center = actor.impact_point
			_impact(host)
			actor.struck_glass = false
	advance_shots(host,delta)
	if works.burns(layout,hero): host.hurt_player()
	for spout in spouts:
		spout.step(delta,host.camera_x)
		if spout.hurts(hero): host.hurt_player()
	for actor in encounters.actors:
		if actor is Cobra:
			# The scaffolds stand behind the lane. Only raised concrete and
			# the car interrupt shots before they reach street level.
			for i in range(actor.globs.size()-1,-1,-1):
				var pos: Vector2 = actor.globs[i].pos
				var ground := Works.floor_at(layout.geometry,pos.x,layout.floor_y)
				if pos.y+actor.RADIUS >= ground-works.car_height(layout,pos.x):
					actor.globs.remove_at(i)
			if actor.consume_hit(hero): host.hurt_player()
		if actor.hurts(hero): host.hurt_player()
	# Pursuers can meet. Keep each rev tied to its own burnout and launch cutoff.
	for actor in encounters.actors:
		if actor is StreetActor and actor.species == StreetActor.HOSE:
			if not burnout_voices.has(actor.id): burnout_voices[actor.id] = Burnout.new()
			var sound: Burnout = burnout_voices[actor.id]
			if host.life_state == "alive": sound.observe(host,[actor])
			else: sound.stop()
	if host.life_state == "alive": flight.observe(host,encounters.actors,host.camera_x)
	else: flight.stop()
	if pressed_here and host.life_state == "alive" and _at_door(host):
		for sound in burnout_voices.values(): sound.stop()
		flight.stop()
		doorway_time = delta
		host.velocity = Vector2.ZERO
		host.animation_state = "idle"
		host.animation_time = 0
		host.shots.clear()

func advance_shots(host: Node2D, delta: float) -> void:
	for index in range(host.shots.size()-1,-1,-1):
		var shot: Dictionary = host.shots[index]
		var direction: Vector2 = host.shot_direction(shot)
		var distance := minf(shot.speed*delta,shot.range-shot.distance)
		var end: Vector2 = shot.pos+direction*distance
		var nearest: float = host.projectile_hit(shot.pos,end,Rect2(0,layout.floor_y,layout.sinkhole_x,100),direction)
		if nearest < 0: nearest = 2
		var target = null
		var car_hit := false
		for part in works.car_parts(layout):
			var impact: float = host.projectile_hit(shot.pos,end,part,direction)
			if impact >= 0 and impact < nearest:
				nearest = impact
				car_hit = true
		for actor in encounters.actors:
			for body: Rect2 in actor.shot_rects():
				if not body.has_area(): continue
				var hit: float = host.projectile_hit(shot.pos,end,body,direction)
				if hit >= 0 and hit < nearest:
					nearest = hit
					target = actor
		if target == null and car_hit:
			works.hit_car(host)
			encounters.car_destroyed = works.destroyed
		if target != null:
			var before: int = target.hp
			if target.take_hit(int(shot.damage)):
				host.kills += 1
				host.player_kills += 1
			elif target is PlugUgly and target.hp < before:
				_metal_hit(host,target)
		shot.pos = end
		shot.distance += distance
		if nearest <= 1 or shot.distance >= shot.range: host.shots.remove_at(index)

func draw(host: Node2D) -> void:
	var camera := floorf(host.camera_x)
	var back_y := float(layout.sidewalk_back_y)
	host.draw_set_transform(Vector2(-camera,0))
	# Adjacent panels share a world-space edge even while the camera straddles the join.
	var end := mini(layout.street_panels.size(),ceili((camera+SCREEN)/SCREEN))
	for i in range(floori(camera/SCREEN),end):
		host.draw_texture_rect(art[layout.street_panels[i]],Rect2(i*SCREEN,0,SCREEN,back_y),false)
		var pavement := minf(SCREEN,layout.sinkhole_x-i*SCREEN)
		if pavement > 0:
			var lift := RAISED_BACK if i+1 in RAISED_PANELS else 0
			var dest := Rect2(i*SCREEN,back_y-lift,pavement,100+lift)
			host.draw_texture_rect_region(art[pavement_path(i+1)],dest,Rect2(Vector2.ZERO,dest.size*2))
	works.draw(host,layout)
	var panels_width: float = layout.street_panels.size()*SCREEN
	if camera+SCREEN > panels_width:
		host.draw_texture_rect(art["sinkhole/backdrop"],
			Rect2(panels_width,0,layout.width-panels_width,back_y),false)
	# Continue the yard behind the irregular broken edge and close the narrow sky gap beside the wall.
	if camera+SCREEN > layout.sinkhole_x:
		var span: float = panels_width-layout.sinkhole_x
		host.draw_texture_rect_region(art[layout.street_panels[-1]],Rect2(layout.sinkhole_x,back_y,span,28),
			Rect2((SCREEN-span)*2,(back_y-1)*2,span*2,2))
		var yard: Texture2D = art["sinkhole/backdrop"]
		host.draw_texture_rect_region(yard,Rect2(panels_width,back_y,layout.width-panels_width,28),
			Rect2(0,(back_y-1)*2,yard.get_width(),2))
		host.draw_texture_rect_region(yard,Rect2(panels_width-10,320,10,120),Rect2(0,640,2,240))
		host.draw_texture_rect_region(yard,Rect2(panels_width-10,440,10,28),Rect2(0,878,2,2))
	var left := float(layout.sinkhole_x)-COLLAPSE_MARGIN
	if camera+SCREEN > left:
		var frame := floori((active_seconds+doorway_time)*COLLAPSE_FPS)%COLLAPSE_FRAMES
		host.draw_texture_rect(art["sinkhole/frame-%d" % frame],
			Rect2(left,back_y-COLLAPSE_MARGIN,layout.width-left,100+COLLAPSE_MARGIN),false)
	var barrier := Rect2(layout.barrier_x-8,back_y-68,84,100)
	if camera+SCREEN > barrier.position.x:
		var lit := fmod(active_seconds+doorway_time,1.0) < .5
		host.draw_texture_rect(art["sinkhole/barrier-on" if lit else "sinkhole/barrier-off"],barrier,false)
	var floor_y := float(layout.floor_y)
	var opening := Rect2(layout.spawn_x-MANHOLE_OFFSET-48,floor_y-12,96,24)
	# Project onto the street before drawing the rim, lid, fountain and actors.
	var projected_feet := arrival_feet(age,floor_y) if age < ARRIVAL else Vector2(host.player)+Vector2(13,46)
	var above_opening := age < LID_CLOSED and absf(projected_feet.x-opening.get_center().x) < opening.size.x*.5
	var shadow_y := works.support(layout,projected_feet.x,projected_feet.y)
	var gap := Works.over_gap(layout.geometry,projected_feet.x-13,26)
	if not gap and not above_opening and projected_feet.x >= 0 and projected_feet.x < layout.sinkhole_x:
		var radius_scale := lerpf(1.0,.75,clampf((shadow_y-projected_feet.y)/140.0,0,1))
		var radius := Vector2(23,4)*radius_scale
		var angle := Works.slab_angle(layout.geometry,projected_feet.x,radius.x)
		host.draw_ellipse_shadow(Vector2(projected_feet.x,shadow_y+1),radius,angle)
	host.draw_texture_rect(art.manhole,opening,false)
	var lid := opening
	lid.position.x -= 97*(1-smoothstep(DRY,LID_CLOSED,age))
	host.draw_texture_rect(art.lid,lid,false)
	# The live actor owns its wall position from admission onward, including after defeat.
	for fixture in layout.get("dormant_props",[]):
		var feet := Vector2(fixture.feet[0],fixture.feet[1])
		if absf(feet.x-camera-SCREEN*.5) > SCREEN*.5+64: continue
		host.draw_texture_rect(art["hose-mounts-v1/hardware"],Rect2(feet-Vector2(31,48),Vector2(48,48)),false)
		if fixture.encounter_id != null and encounters.actors.any(
			func(actor): return actor.id == fixture.encounter_id
		): continue
		StreetView.draw_dormant(host,feet)
	for spec: Dictionary in layout.encounters:
		if spec.species not in [AirActor.RATTLE,AirActor.RAIN]: continue
		if absf(spec.arrival.source[0]-camera-SCREEN*.5) > SCREEN*.5+240: continue
		AirView.draw_perch(host,spec,encounters.ledger[spec.id] in ["pending","expired","excluded"])
		host.draw_set_transform(Vector2(-camera,0))
	for spout in spouts:
		if SkyView.mount_rect(spout).intersects(Rect2(camera,0,SCREEN,540)):
			SkyView.draw_spout(host,spout)
	works.draw_car(host,layout)
	draw_fountain(host,opening.get_center())
	for actor in encounters.actors:
		if actor is AirActor and actor.in_foreground(): continue
		if actor is AirActor: AirView.draw(host,actor)
		elif actor is Cobra: SkyView.draw_cobra(host,actor)
		elif actor is StreetActor: StreetView.draw(host,actor)
		else: MonsterView.draw(host,actor,Vector2.ZERO)
		host.draw_set_transform(Vector2(-camera,0))
		var body: Rect2 = actor.body_rect()
		if host.show_enemy_health_bars and body.has_area():
			host.box(body.position.x,body.position.y-7,body.size.x,4,Color("243447"))
			host.box(body.position.x,body.position.y-7,body.size.x*actor.hp/actor.max_hp,4,host.MINT)
	if age < ARRIVAL:
		draw_arrival(host,floor_y)
	elif host.invulnerable <= 0 or int(host.elapsed*12)%2 == 0:
		host.draw_sean(host.player,false)
	host.draw_player_shots()
	for actor in encounters.actors:
		if actor is Cobra: SkyView.draw_globs(host,actor)
	host.draw_set_transform(Vector2.ZERO)
	for actor in encounters.actors:
		if actor is AirActor and actor.in_foreground(): AirView.draw_foreground(host,actor,camera)
	if glass_opacity() > 0:
		host.draw_texture_rect(GLASS,Rect2(glass_center-GLASS_SIZE*0.5,GLASS_SIZE),
			false,Color(1,1,1,glass_opacity()))
	host.draw_hud()
	if host.paused or host.won:
		host.box(0,0,960,540,Color(.03,.07,.12,.88))
		if host.life_state in ["game_over","death_popup"]: host.draw_death_popup()
		elif host.won:
			host.draw_string(ThemeDB.fallback_font,Vector2(0,200),"LEVEL 3 · CITY PREVIEW",
				HORIZONTAL_ALIGNMENT_CENTER,960,32,Color("fff2cf"))
			host.draw_string(ThemeDB.fallback_font,Vector2(0,234),"You reached the apartment entrance. This preview ends here.",
				HORIZONTAL_ALIGNMENT_CENTER,960,18,Color.WHITE)
			host.draw_pause_plates()
		else: host.draw_pause_panel()

func pressure(time: float) -> float:
	var rise := clampf((time-BREAK_SURFACE)/(FULL_PRESSURE-BREAK_SURFACE),0,1)
	return rise*(2-rise)*(1-smoothstep(TAPER,DRY,time))

func jet_height(time: float) -> float:
	# The rider follows the original launch arc. The column keeps rising behind the departing rider.
	var launch := CONTACT_HEIGHT*pressure(time)
	return lerpf(launch,468.0*pressure(time),smoothstep(TAKEOFF,1.12,time))

func draw_fountain(host: Node2D, base: Vector2) -> void:
	var force := pressure(age)
	if force < .005: return
	var frame := floori(age*FOUNTAIN_FPS)%FOUNTAIN_FRAMES
	var scale := Vector2(sqrt(force),jet_height(age)/456.0)
	var dest := Rect2(base-Vector2(72,456)*scale,Vector2(144,472)*scale)
	host.draw_texture_rect(art["fountain-tall-v1/frame-%d" % frame],dest,false,Color(1,1,1,smoothstep(0,.06,force)))

func arrival_feet(time: float, floor_y: float) -> Vector2:
	var base := Vector2(layout.spawn_x-MANHOLE_OFFSET,floor_y)
	if time < BREAK_SURFACE:
		return base+Vector2.DOWN*HERO_HEIGHT*(1-clampf((time-.06)/(BREAK_SURFACE-.06),0,1))
	if time <= TAKEOFF:
		return base+Vector2.UP*CONTACT_HEIGHT*pressure(time)
	# Leave the crest at its upward speed and land exactly at the ordinary spawn.
	var duration := ARRIVAL-TAKEOFF
	var t := clampf((time-TAKEOFF)/duration,0,1)
	var start := base+Vector2.UP*CONTACT_HEIGHT*pressure(TAKEOFF)
	var speed := 2*CONTACT_HEIGHT*(FULL_PRESSURE-TAKEOFF)/pow(FULL_PRESSURE-BREAK_SURFACE,2)
	return start+Vector2(MANHOLE_OFFSET*t,(floor_y-start.y)*t*t-speed*duration*t*(1-t))

func draw_arrival(host: Node2D, floor_y: float) -> void:
	var feet := arrival_feet(age,floor_y)
	var size := source.size*(HERO_HEIGHT/source.size.y)
	var dest := Rect2(feet-Vector2(size.x*.5,size.y),size)
	dest.size.y = minf(size.y,floor_y-dest.position.y)
	if dest.size.y <= 0: return
	var crop := Rect2(source.position,Vector2(source.size.x,source.size.y*dest.size.y/size.y))
	host.draw_texture_rect_region(portrait,dest,crop)
