extends RefCounted
## World adapter; combat state and HP remain exclusively in the encounter controller.
const Encounter = preload("res://scripts/clogfather_encounter.gd")
const Audio = preload("res://scripts/clogfather_audio.gd")
const Art = preload("res://scripts/clogfather_art.gd")
const Route = preload("res://scripts/clogfather_route.gd")
const START := Route.ARENA_ORIGIN
const COMMIT := Route.ENTRY_COMMIT
const QUIET := Route.QUIET
const CONTAINMENT := Route.CONTAINMENT
const CHECKPOINT := Route.CHECKPOINT
const FINISH := Route.COMPLETION_X
const ORIGIN := Vector2(START,0)
var encounter := Encounter.new()
var audio := Audio.new()
var defeat_audio := preload("res://scripts/clogfather_defeat_audio.gd").new()
var art := Art.new()
var entered := false
var kill_recorded := false
var clock := 0.0
var owner_host: Node2D
var spawned_wave := -1

func attach(host: Node2D, yield_frame := Callable()) -> void:
	owner_host = host
	defeat_audio.attach(host)
	await audio.attach(host,yield_frame)
	var art_ready := await art.prepare(yield_frame)
	assert(art_ready,"Clogfather art preparation failed")

func reset(seed_value: int) -> void:
	clear_reinforcements()
	if is_instance_valid(owner_host) and owner_host.music_director != null:
		owner_host.music_director.set_combat_warning(false)
	spawned_wave = -1
	encounter.reset(seed_value)
	defeat_audio.stop()
	audio.stop()
	entered = false
	kill_recorded = false
	clock = 0
	art.reset()

func frozen(host: Node2D) -> bool:
	return host.boss_intro.blocking() or host.paused or host.dialogue.active or host.dialogue.release_guard > 0 \
		or host.dispenser.active or host.won or host.life_state != "alive"

func sync_music_warning(host: Node2D) -> void:
	if host.music_director == null: return
	var warning := encounter.state in ["volley_warning","acid_warning","pressure_warning"] \
		or (encounter.state == "recovery" and encounter.elapsed >= 4.25)
	host.music_director.set_combat_warning(entered and encounter.active and warning)

func process_audio(host: Node2D, delta: float) -> void:
	sync_music_warning(host)
	audio.set_presence(entered and encounter.active and encounter.hp > 0 and not host.boss_intro.blocking(),
		encounter.state in ["volley_warning","acid_warning","pressure_warning"]
		or (encounter.state == "recovery" and encounter.elapsed >= 4.25))
	audio.set_paused(frozen(host))
	if encounter.state == "collapse": defeat_audio.set_paused(frozen(host))
	audio.tick(delta)

func constrain(position: Vector2, size: Vector2) -> Vector2:
	if not entered: return position
	var right := INF if encounter.exit_open else START+encounter.shell.position.x-size.x
	return Vector2(clampf(position.x,COMMIT,right),position.y)

func camera_position(player_x: float) -> float:
	if not entered:
		if player_x < 13790: return -1
		return lerpf(13470,START,smoothstep(13790,COMMIT,player_x))
	if not encounter.exit_open: return START
	return lerpf(START,14240,smoothstep(14824,FINISH,player_x))

func advance(host: Node2D, delta: float) -> void:
	var hero := Rect2(host.player-ORIGIN,host.PLAYER_SIZE)
	if frozen(host):
		encounter.step(0,hero,true)
		return
	if not entered and host.player.x >= COMMIT:
		entered = true
		host.skitterling.clear_prior(host,true)
		encounter.configure_difficulty(host.difficulty,int(host.weapon.damage))
		encounter.start(hero)
		audio.handle_events(["arrival"])
		host.boss_hud.begin_encounter("clogfather")
		if host.music_director != null: host.music_director.play_track("clogfather",true)
	var camera := camera_position(host.player.x)
	if camera >= 0: host.camera_x = camera
	if not entered: return
	host.player = constrain(host.player,host.PLAYER_SIZE)
	if encounter.state == "collapse":
		var previous := encounter.elapsed
		encounter.step(delta,hero)
		var age: float = encounter.DURATIONS.collapse if encounter.exit_open else encounter.elapsed
		defeat_audio.advance(previous,age)
		# Hold the lethal pose briefly, then let an airborne shooter land on the arena floor.
		var fall := maxf(0,age-maxf(previous,0.45))
		if fall > 0:
			host.velocity.x = 0
			host.velocity.y += host.GRAVITY*fall
			host.player.y = minf(host.FLOOR_Y-host.PLAYER_SIZE.y,host.player.y+host.velocity.y*fall)
			host.grounded = host.player.y >= host.FLOOR_Y-host.PLAYER_SIZE.y
			if host.grounded:
				host.velocity = Vector2.ZERO
				host.hurt_time = 0
			host.update_animation(fall)
	else:
		clock += delta
		encounter.step(delta,Rect2(host.player-ORIGIN,host.PLAYER_SIZE))
		art.step(encounter.snapshot(),delta)
	flush_events(host)
	for region in encounter.hurt_rects():
		if region.intersects(Rect2(host.player-ORIGIN,host.PLAYER_SIZE)):
			host.hurt_player()
			break

func flush_events(host: Node2D) -> void:
	host.boss_hud.player_status = "%s   HP %d / %d   LIVES %d" % [
		host.employee.name,host.health,host.employee.max_health,host.lives]
	host.boss_hud.update_hp(encounter.hp)
	var events := encounter.drain_events()
	art.events(events)
	sync_music_warning(host)
	if events.has("death_started"):
		audio.stop()
		audio.defeated = true
		if host.music_director != null: host.music_director.stop_music()
		defeat_audio.advance(-1,0)
		host.boss_hud.end_encounter()
		host.invulnerable = 0
	else:
		audio.handle_events(events)
	if events.has("death_started") or events.has("boss_defeated"):
		clear_reinforcements()
	elif events.has("reinforcements_spawn"):
		spawn_reinforcements(host)
	if events.has("boss_defeated") and not kill_recorded:
		kill_recorded = true
		host.kills += 1
		host.player_kills += 1
		if host.music_director != null: host.music_director.play_track("level")

func clear_reinforcements() -> void:
	if not is_instance_valid(owner_host): return
	for index in range(owner_host.swarms.actors.size()-1,-1,-1):
		if owner_host.swarms.actors[index].get("clogfather_reinforcement",false):
			owner_host.swarms.actors.remove_at(index)
	if owner_host.swarms.actors.is_empty(): owner_host.swarm_audio.stop()

func spawn_reinforcements(host: Node2D) -> void:
	if encounter.state != "pressure_active" or encounter.pressure_kind != "reinforcements" \
			or spawned_wave == encounter.pressure_wave: return
	spawned_wave = encounter.pressure_wave
	for request: Dictionary in encounter.reinforcement_requests:
		var bounds: Rect2 = request.bounds
		bounds.position += ORIGIN
		var actor: Dictionary = host.swarms.spawn(request.center+ORIGIN,bounds,
			host.run_seed+spawned_wave*31+host.swarms.actors.size())
		actor.clogfather_reinforcement = true
		actor.pressure_wave = spawned_wave
		actor.additive = true
		host.swarms.begin_entry(actor)
		host.swarms.actors.append(actor)

func gas_targets() -> Array[Dictionary]:
	var targets: Array[Dictionary] = []
	for target: Dictionary in encounter.gas_targets():
		var region: Rect2 = target.rect
		region.position += ORIGIN
		targets.append({"id":target.id,"rect":region})
	return targets

func damage_gas(host: Node2D, id: String, amount: int, attack_id: String) -> int:
	var accepted := encounter.hit_gas(id,amount,attack_id)
	flush_events(host)
	return accepted

func target_rect() -> Rect2:
	var body := encounter.weak_point_rect()
	if body.has_area(): body.position += ORIGIN
	return body

func draw(host: Node2D) -> void:
	if host.camera_x+960 < START or host.camera_x > START+960: return
	var snapshot := encounter.snapshot()
	if host.ending.active(): snapshot.remains_alpha = 1-smoothstep(0,0.8,host.ending.clock)
	art.draw(host,snapshot,ORIGIN-Vector2(floorf(host.camera_x),0),clock)
	host.draw_set_transform(Vector2(-floorf(host.camera_x),0))

func shell_rect() -> Rect2:
	var body := encounter.body_rect()
	if body.has_area(): body.position += ORIGIN
	return body

func damage(host: Node2D, amount: int, attack_id: String, airborne_attack := false) -> int:
	var accepted := encounter.hit(amount,attack_id,airborne_attack)
	flush_events(host)
	return accepted

func deflect(position: Vector2) -> void:
	art.deflect_position = position-ORIGIN
	art.events(["closed_shell_hit"])
	audio.handle_events(["closed_shell_hit"])

func contain_prior(host: Node2D) -> void:
	for actor in host.actors:
		var shape: Rect2 = host.event_size(actor.role)
		if actor.feet.x+shape.end.x > CONTAINMENT:
			actor.feet.x = CONTAINMENT-shape.end.x
			actor.facing = -1.0
	for enemy in host.enemies:
		if host.FlushfiendGeometry.body(enemy.pos).end.x > CONTAINMENT:
			enemy.pos.x -= host.FlushfiendGeometry.body(enemy.pos).end.x-CONTAINMENT
			enemy.direction = -1.0
	for index in range(host.hostile_shots.size()-1,-1,-1):
		if host.hostile_shots[index].get("kind","") == "muck" and host.hostile_shots[index].pos.x >= CONTAINMENT:
			host.trial_state.remove_bullet(host.hostile_shots[index].id)
			host.hostile_shots.remove_at(index)
