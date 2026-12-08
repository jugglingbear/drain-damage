extends RefCounted
## Direct Residential playtest. Campaign transfer and the apartment interior are separate work.

const Encounters = preload("res://scripts/residential_encounters.gd")
const MonsterView = preload("res://scripts/plug_ugly_view.gd")
const ROOT := "res://assets/world/residential/"
const ARRIVAL := 1.25
const SCREEN := 960.0
const MANHOLE_OFFSET := 72.0
const MANHOLE_DEPTH := 16.0
var layout: Dictionary
var art: Dictionary = {}
var portrait: Texture2D
var source: Rect2
var encounters := Encounters.new()
var age := 0.0
var active_seconds := 0.0
var doorway_time := 0.0

func configure(host: Node2D) -> bool:
	layout = JSON.parse_string(FileAccess.get_file_as_string("res://data/residential.json"))
	return encounters.configure(layout,host.difficulty,host.run_seed)

func prepare(host: Node2D, yield_frame := Callable()) -> bool:
	if not configure(host): return false
	if not await prepare_street(host,yield_frame): return false
	return MonsterView.prepare()

func prepare_street(host: Node2D, yield_frame := Callable()) -> bool:
	if layout.street_panels.size()*SCREEN != layout.width:
		push_error("City street panels must cover the full route")
		return false
	var names := ["sidewalk","manhole","lid","spill"]
	names.append_array(layout.street_panels)
	for name in names:
		var source_texture: Texture2D = load(ROOT+name+".png")
		if source_texture == null: return false
		if name in layout.street_panels and source_texture.get_size() != Vector2(SCREEN,layout.floor_y)*2:
			push_error("Unexpected City panel dimensions: "+name)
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

func start(host: Node2D, retry := false) -> void:
	encounters.reset()
	age = ARRIVAL if retry else 0.0
	active_seconds = 0
	doorway_time = 0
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
	var next := pos+velocity*delta
	var limit := float(layout.spill_x)-size.x
	if next.x < 0 or next.x > limit: velocity.x = 0
	next.x = clampf(next.x,0,limit)
	var grounded := next.y+size.y >= float(layout.floor_y) and velocity.y >= 0
	if grounded:
		next.y = layout.floor_y-size.y
		velocity.y = 0
	return {"pos":next,"velocity":velocity,"grounded":grounded,"falling":false}

func tick(host: Node2D, delta: float) -> void:
	if host.paused or host.won or host.restart_inputs_held(): return
	if host.life_state != "alive":
		host.step_death(delta)
		return
	if age < ARRIVAL:
		age += delta
		return
	if doorway_time > 0:
		doorway_time += delta
		if doorway_time >= .65:
			host.won = true
			host.update_completion_button()
		return
	active_seconds += delta
	host.step_player(delta)
	var hero := Rect2(host.player,host.PLAYER_SIZE)
	host.camera_x = clampf(hero.get_center().x-320,0,layout.width-SCREEN)
	encounters.tick(delta,hero,host.camera_x)
	advance_shots(host,delta)
	for actor in encounters.actors:
		var body: Rect2 = actor.body_rect()
		if body.has_area() and hero.intersects(body):
			host.hurt_player()
			break
	if host.life_state == "alive" and host.grounded and absf(host.player.x+host.PLAYER_SIZE.x*.5-layout.door_x) <= 12:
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
		var nearest: float = host.projectile_hit(shot.pos,end,Rect2(0,layout.floor_y,layout.width,100),direction)
		if nearest < 0: nearest = 2
		var target = null
		for actor in encounters.actors:
			var body: Rect2 = actor.body_rect()
			if not body.has_area(): continue
			var hit: float = host.projectile_hit(shot.pos,end,body,direction)
			if hit >= 0 and hit < nearest:
				nearest = hit
				target = actor
		if target != null and target.take_hit(int(shot.damage)):
			host.kills += 1
			host.player_kills += 1
		shot.pos = end
		shot.distance += distance
		if nearest <= 1 or shot.distance >= shot.range: host.shots.remove_at(index)

func draw(host: Node2D) -> void:
	var camera := floorf(host.camera_x)
	var floor_y := float(layout.floor_y)
	host.draw_set_transform(Vector2(-camera,0))
	# Adjacent panels share a world-space edge even while the camera straddles the join.
	var end := mini(layout.street_panels.size(),ceili((camera+SCREEN)/SCREEN))
	for i in range(floori(camera/SCREEN),end):
		host.draw_texture_rect(art[layout.street_panels[i]],Rect2(i*SCREEN,0,SCREEN,floor_y),false)
		host.draw_texture_rect(art.sidewalk,Rect2(i*SCREEN,floor_y,SCREEN,100),false)
	host.draw_texture_rect(art.spill,Rect2(layout.spill_x,floor_y,320,100),false)
	var opening := Rect2(layout.spawn_x-MANHOLE_OFFSET-48,floor_y+MANHOLE_DEPTH-12,96,24)
	host.draw_texture_rect(art.manhole,opening,false)
	var lid := opening
	lid.position.x -= 97*(1-smoothstep(.93,1.22,age))
	host.draw_texture_rect(art.lid,lid,false)
	for actor in encounters.actors:
		MonsterView.draw(host,actor,Vector2.ZERO)
		host.draw_set_transform(Vector2(-camera,0))
		var body: Rect2 = actor.body_rect()
		if host.show_enemy_health_bars and body.has_area():
			host.box(body.position.x,body.position.y-7,body.size.x,4,Color("243447"))
			host.box(body.position.x,body.position.y-7,body.size.x*actor.hp/actor.max_hp,4,host.MINT)
	if age < ARRIVAL:
		draw_arrival(host,floor_y)
	elif host.invulnerable <= 0 or int(host.elapsed*12)%2 == 0:
		host.draw_sean(host.player)
	host.draw_player_shots()
	# A jumping hero or a passing shot must never hide the charge warning.
	for actor in encounters.actors:
		MonsterView.draw_warning(host,actor)
	host.draw_set_transform(Vector2.ZERO)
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

func draw_arrival(host: Node2D, floor_y: float) -> void:
	# Reveal only the part of the selected ordinary costume above the manhole.
	var rise := smoothstep(.08,.68,age)
	var lift := 24*sin(PI*clampf((age-.68)/(ARRIVAL-.68),0,1))
	var size := source.size*(68.0/source.size.y)
	var visible_height := size.y*rise
	if visible_height <= 0: return
	var remaining := 1-smoothstep(.68,ARRIVAL,age)
	var x := float(layout.spawn_x)-MANHOLE_OFFSET*remaining
	var y := floor_y+MANHOLE_DEPTH*remaining
	var dest := Rect2(x-size.x*.5,y-visible_height-lift,size.x,visible_height)
	host.draw_texture_rect_region(portrait,dest,Rect2(source.position,Vector2(source.size.x,source.size.y*rise)))
