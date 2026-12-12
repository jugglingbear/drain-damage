extends Node3D
## Presentation adapter: the existing ride model owns movement, timing, contacts and checkpoints.
const StaticBatches = preload("res://scripts/ride_static_batches.gd")
const FidgetView = preload("res://scripts/ride_fidget_view.gd")
const Proof = preload("res://scripts/camera_test_view.gd")
const Geometry = preload("res://scripts/camera_test_geometry.gd")
const Hand = preload("res://scripts/ride_world_hand.gd")
const Props = preload("res://scripts/ride_world_props.gd")
const FallingStrainer = preload("res://scripts/ride_ceiling_strainer.gd")
const BfpAim = preload("res://scripts/ride_bfp_view.gd")
const SuitBlend = preload("res://scripts/ride_boss_stage_blend.gdshader")
const UNIT := 100.0
# Preserve the simulation coordinates while matching the proof's four-metre waterway.
const BANK_SCALE := 2.0
const WATER_HALF := 2.0
var host: Node2D
var flush: RefCounted
var container: SubViewportContainer
var camera := Camera3D.new()
var rider := Node3D.new()
var knocked_hero := Node3D.new()
var loose_board := Node3D.new()
var knockoff_frames: Array[Node3D] = []
var knockoff_start_height := 0.0
var knockoff_active := false
var fidget_view := FidgetView.new()
var materials: Dictionary = {}
var checkpoint_cabinet: Node3D
var actors: Dictionary = {}
var actor_pool: Dictionary = {}
var actor_build_count := 0
var pooled_mesh_savings := 0
var preparation_usec := 0
var graphics_warmup_usec := 0
var manifest: Dictionary = {}
var configured := false
var rider_overlay := Node3D.new()
var hero_key := ""
var shoulder_jets: Node3D
var suit: MeshInstance3D
var suit_ink := ShaderMaterial.new()
var board_ink := ShaderMaterial.new()
var suit_base: Sprite3D
var zoom_entry_frame := 0
var showing_ride_pose := false
var animated_rider: Sprite3D
var animated_overlay: Sprite3D
var landing_pose_until := 0.0
var previous_airborne := false
var yaw := 18.0
var target_yaw := 18.0
var water: ShaderMaterial
var bed: ShaderMaterial
var waterfall: ShaderMaterial
var far_wall: ShaderMaterial
var near_wall: ShaderMaterial
var walkway: StandardMaterial3D
var course_distance := 0.0
var machinery_framing := 0.0
var framing_course: Dictionary = {}
var framing_spans: Array[Vector2] = []
var material_loader := Proof.new()
var helper_nodes: Array[Node] = [material_loader.camera,material_loader.rider]

func _exit_tree() -> void:
	for node in helper_nodes:
		if is_instance_valid(node): node.free()
	material_loader.free()
	if not configured:
		camera.free()
		rider.free()
		fidget_view.free()

func attach(game: Node2D, model: RefCounted, yield_frame := Callable(), progress := Callable()) -> void:
	host = game
	flush = model
	container = SubViewportContainer.new()
	container.size = Vector2(960,540)
	container.stretch = true
	container.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.z_index = -1
	container.visible = false
	host.add_child(container)
	var viewport := SubViewport.new()
	viewport.size = Vector2i(960,540)
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	container.add_child(viewport)
	viewport.add_child(self)
	host.add_action("ride_camera_turn",[KEY_C])
	host.add_pad_button("ride_camera_turn",JOY_BUTTON_RIGHT_SHOULDER)
	# Prepare while the game scene is being initialized, not on the live flush/ride timeline.
	await configure(yield_frame)
	if progress.is_valid(): progress.call(.1)
	await prepare_actors(yield_frame,progress)
	if yield_frame.is_valid(): await yield_frame.call()
	await warm_graphics(yield_frame)
	if progress.is_valid(): progress.call(1.0)

func _process(delta: float) -> void:
	var showing: bool = flush.active and (flush.state == "ride" or flush.clock >= 43)
	container.visible = showing
	if not showing: return
	if not configured: configure()
	var entrance_active: bool = flush.ride.boss_entrance.phase != ""
	if not host.paused and not entrance_active and host.life_state == "alive" and Input.is_action_just_pressed("ride_camera_turn"):
		target_yaw = -target_yaw
	if not host.paused and not entrance_active: yaw = move_toward(yaw,target_yaw,delta*30)
	update_world()

static func world(point: Vector2, height := 0.0) -> Vector3:
	return Vector3(point.x/UNIT,height/UNIT,(point.y-330)/UNIT*BANK_SCALE)

func configure(yield_frame := Callable()) -> void:
	var source: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/world/ride-depth-v1/manifest.json"))
	for key: String in source.materials:
		if yield_frame.is_valid(): await yield_frame.call()
		materials[key] = material_loader.material_from(source.materials[key])
	for key in ["cast_iron","copper","rubber","bristles"]:
		materials[key].uv1_triplanar = true
		materials[key].uv1_world_triplanar = false
		materials[key].uv1_scale = Vector3.ONE*(256.0/619.0)
	materials.channel.albedo_color = Color(.52,.58,.56)
	materials.hole_wall.albedo_color = Color(.55,.57,.55)
	var support := ShaderMaterial.new()
	support.shader = preload("res://scripts/ride_support_material.gdshader")
	support.set_shader_parameter("iron_texture",materials.cast_iron.albedo_texture)
	materials["support_iron"] = support
	water = ShaderMaterial.new()
	water.shader = preload("res://scripts/ride_world_water.gdshader")
	water.set_shader_parameter("contact_texture",preload("res://assets/world/ride-ayce/water/contact-shadow.png"))
	water.set_shader_parameter("ripple_texture",preload("res://assets/world/ride-ayce/water/expanding-ripple.png"))
	water.set_shader_parameter("water_texture",material_loader.frame_texture(source.materials.water))
	Geometry.floor_patch(self,Rect2(-12,-2,50,4),0,water,true)
	waterfall = ShaderMaterial.new()
	waterfall.shader = preload("res://scripts/ride_world_waterfall.gdshader")
	waterfall.set_shader_parameter("water_texture",material_loader.frame_texture(source.materials.water))
	var flow_art: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(
		"res://assets/world/ride-water-break-v1/manifest.json"))
	waterfall.set_shader_parameter("foam_texture",material_loader.frame_texture(flow_art.frames.inflow_foam))
	bed = ShaderMaterial.new()
	bed.shader = preload("res://scripts/ride_world_water.gdshader")
	bed.set_shader_parameter("water_texture",material_loader.frame_texture(source.materials.hole_wall))
	bed.set_shader_parameter("bed_surface",true)
	Geometry.floor_patch(self,Rect2(-12,-2,50,4),-.8,bed,true)
	far_wall = ShaderMaterial.new()
	far_wall.shader = preload("res://scripts/ride_world_wall.gdshader")
	far_wall.set_shader_parameter("wall_texture",material_loader.frame_texture(source.materials.channel))
	Geometry.slab(self,Rect2(-12,-2.4,50,.4),1.1,1.8,far_wall,far_wall)
	for child in get_children():
		if child is MeshInstance3D and child.material_override == far_wall:
			child.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	near_wall = far_wall.duplicate()
	Geometry.slab(self,Rect2(-12,2,50,.3),.12,.8,near_wall,near_wall)
	Geometry.floor_patch(self,Rect2(-12,-2,50,4),-2.0,materials.hole_wall,true)
	walkway = materials.hole_wall.duplicate() as StandardMaterial3D
	walkway.albedo_color = Color.WHITE
	Geometry.floor_patch(self,Rect2(-12,2.3,50,1.7),-.6,walkway,true)
	Geometry.floor_patch(self,Rect2(-12,-4,50,1.6),-.6,walkway,true)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color("10242d")
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color("d0d4d5")
	environment.environment.ambient_light_energy = .22
	add_child(environment)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-55,-30,0)
	light.light_energy = .55
	light.shadow_enabled = true
	add_child(light)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 5.5
	camera.near = .1
	camera.far = 100
	add_child(camera)
	camera.current = true
	checkpoint_cabinet = preload("res://scripts/ride_checkpoint_cabinet.gd").new()
	add_child(checkpoint_cabinet)
	checkpoint_cabinet.configure(host,flush.ride)
	add_child(rider)
	suit = MeshInstance3D.new()
	var suit_plane := QuadMesh.new()
	# The 256px cell is drawn at .005 world units per pixel, with contact at (128,224).
	suit_plane.size = Vector2(1.28,1.28)
	suit_plane.center_offset = Vector3(0,.48,.002)
	suit.mesh = suit_plane
	board_ink.shader = preload("res://scripts/ride_boss_board.gdshader")
	board_ink.set_shader_parameter("hood_trim",preload("res://assets/world/ride-boss-entrance/tony-easy-hood-trim.png"))
	board_ink.set_shader_parameter("board_regions",preload("res://assets/world/ride-boss-entrance/board-regions.png"))
	suit_ink.shader = SuitBlend
	# Composite the fitted armor over the back-mounted pods and their exhaust.
	suit_ink.render_priority = 4
	suit.material_override = suit_ink
	suit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	suit.visible = false
	add_child(suit)
	shoulder_jets = preload("res://scripts/ride_shoulder_jets.gd").new()
	add_child(shoulder_jets)
	shoulder_jets.configure()
	add_child(knocked_hero)
	add_child(loose_board)
	knocked_hero.visible = false
	loose_board.visible = false
	add_child(fidget_view)
	fidget_view.configure()
	configured = true

func actor_signature(obstacle: Dictionary) -> String:
	if obstacle.get("art_id","") == "ayce_hole":
		return "ayce:%s:%s:%s" % [obstacle.width,obstacle.depth,obstacle.y]
	if obstacle.get("station",false): return "station:%s:%s:%s:%s" % [obstacle.y,obstacle.width,obstacle.depth,obstacle.art_id]
	if str(obstacle.get("id","")).ends_with("strainer-side-baffle"):
		return "baffle:%s:%s:%s:%s" % [obstacle.y,obstacle.width,obstacle.depth,obstacle.art_id]
	var definition := obstacle.duplicate(true)
	definition.erase("visual_started")
	if str(obstacle.get("instance_id","")) in ["wave-three","wave-three-ramp"]:
		# Checkpoint continuation translates the course, but does not change its meshes.
		for field in ["x","launch_x","timeline_origin","warning_at","activates_at"]:
			if definition.has(field): definition[field] = 0
	return JSON.stringify(definition)

func make_actor(obstacle: Dictionary) -> Node3D:
	var actor := Node3D.new()
	actor.visible = false
	actor.set_meta("pool_key",actor_signature(obstacle))
	actor.set_meta("obstacle",obstacle)
	add_child(actor)
	build_actor(actor,obstacle)
	pooled_mesh_savings += StaticBatches.compact(actor)
	actor_build_count += 1
	return actor

func prepare_actors(yield_frame := Callable(), progress := Callable()) -> void:
	var start := Time.get_ticks_usec()
	var source: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://levels/level-two-ride-showcase.json"))
	var prepared: Array = []
	for difficulty in ["easy","normal","hard"]:
		var variants := {}
		var known := {}
		for seed_value in range(256):
			if yield_frame.is_valid(): await yield_frame.call()
			var course: Dictionary = preload("res://scripts/ride_continuous_course.gd").build(source,difficulty,seed_value)
			var count: int = course.get("elbow_followups",3)
			if variants.has(count): continue
			variants[count] = true
			for encounter: Dictionary in course.encounters:
				var additions: Array = []
				var counts := {}
				for obstacle: Dictionary in encounter.obstacles:
					var key := actor_signature(obstacle)
					counts[key] = int(counts.get(key,0))+1
					if int(counts[key]) <= int(known.get(key,0)): continue
					known[key] = counts[key]
					additions.append(obstacle)
				prepared.append({"obstacles":additions})
			if variants.size() == 3: break
		assert(variants.size() == 3,"Missing elbow follow-up prewarm variant")
	var wave_known := {}
	for difficulty in ["easy","normal","hard"]:
		for full in [false,true]:
			var course: Dictionary = preload("res://scripts/ride_wave_three.gd").build(source,0,full,difficulty)
			var additions: Array = []
			var counts := {}
			for obstacle: Dictionary in course.encounters[0].obstacles:
				var key := actor_signature(obstacle)
				counts[key] = int(counts.get(key,0))+1
				if int(counts[key]) <= int(wave_known.get(key,0)): continue
				wave_known[key] = counts[key]
				additions.append(obstacle)
			prepared.append({"obstacles":additions})
	var total := 0
	var finished := 0
	for encounter: Dictionary in prepared: total += encounter.obstacles.size()
	for encounter: Dictionary in prepared:
		for obstacle: Dictionary in encounter.obstacles:
			if yield_frame.is_valid(): await yield_frame.call()
			var key := actor_signature(obstacle)
			if not actor_pool.has(key): actor_pool[key] = []
			actor_pool[key].append(make_actor(obstacle))
			# Seed mirroring changes bank geometry independently of difficulty.
			if obstacle.get("station",false) or str(obstacle.get("id","")).ends_with("strainer-side-baffle"):
				var mirrored := obstacle.duplicate(true)
				mirrored.y = 660.0-float(obstacle.y)
				if str(mirrored.art_id) == "valve_wall_far_v2": mirrored.art_id = "valve_wall_near_v2"
				elif str(mirrored.art_id) == "valve_wall_near_v2": mirrored.art_id = "valve_wall_far_v2"
				var mirror_key := actor_signature(mirrored)
				if mirror_key != key:
					if not actor_pool.has(mirror_key): actor_pool[mirror_key] = []
					actor_pool[mirror_key].append(make_actor(mirrored))
			finished += 1
			if progress.is_valid(): progress.call(lerpf(.1,.95,float(finished)/total))
	preparation_usec = Time.get_ticks_usec()-start

func warm_graphics(yield_frame := Callable()) -> void:
	if DisplayServer.get_name() == "headless": return
	# Render into the hidden offscreen viewport during scene initialization. Merely allocating
	# hidden meshes does not compile first-draw shader variants on the compatibility renderer.
	var viewport := get_viewport() as SubViewport
	var old_mode := viewport.render_target_update_mode
	var old_size := camera.size
	camera.size = 20
	camera.position = Vector3(5,9,14)
	camera.look_at(Vector3(5,0,0))
	# Prime every mesh, but avoid stacking the whole course into one loading frame.
	var batch: Array[Node3D] = []
	var start := Time.get_ticks_usec()
	for pool: Array in actor_pool.values():
		for actor: Node3D in pool:
			actor.position = Vector3(5,0,0)
			actor.visible = true
			batch.append(actor)
			if batch.size() == 24 and yield_frame.is_valid():
				viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
				await get_tree().process_frame
				for warmed in batch:
					warmed.visible = false
					warmed.position = Vector3.ZERO
				batch.clear()
	rebuild_rider()
	# Draw both rider presentations, including the translucent silhouette used at occluders.
	# Keeping both pose sets attached also preserves their GPU resources through the landing.
	rider.position = Vector3(5,1,3)
	rider_overlay.visible = true
	var effect_warmup := fidget_view.prepare_warmup()
	# force_draw does not flush newly added Node3D transforms from the scene tree.
	# Without this, the temporary effect quads remain occluded at their default origin.
	camera.force_update_transform()
	rider.force_update_transform()
	for node in rider.get_children(): node.force_update_transform()
	for node in rider_overlay.get_children(): node.force_update_transform()
	for node in effect_warmup: node.force_update_transform()
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	RenderingServer.force_draw(false)
	if animated_rider:
		select_rider_pose(true)
		rider_overlay.visible = true
	RenderingServer.force_draw(false)
	rider_overlay.visible = false
	graphics_warmup_usec = Time.get_ticks_usec()-start
	for node in effect_warmup:
		fidget_view.remove_child(node)
		node.free()
	for warmed in batch:
		warmed.visible = false
		warmed.position = Vector3.ZERO
	camera.size = old_size
	viewport.render_target_update_mode = old_mode

func retire_actor(key: String) -> void:
	var actor: Node3D = actors[key]
	actor.visible = false
	var pool_key: String = actor.get_meta("pool_key")
	if not actor_pool.has(pool_key): actor_pool[pool_key] = []
	actor_pool[pool_key].append(actor)
	actors.erase(key)

func rebuild_rider() -> void:
	var mode: String = host.difficulty
	var atlas_path := "res://assets/world/ride-animation-v1/%s-normal.png" % host.employee.id
	var key: String = host.employee.id+mode
	if key == hero_key:
		if showing_ride_pose != (animated_rider != null and flush.state == "ride"):
			select_rider_pose(animated_rider != null and flush.state == "ride")
		return
	hero_key = key
	BfpAim.prepare()
	var aim_part := BfpAim.parts(host)
	suit_ink.set_shader_parameter("aim_body",aim_part.body)
	board_ink.set_shader_parameter("arm_mask",aim_part.rider_mask)
	shoulder_jets.attach_sockets(host.employee.id,mode)
	var suit_path := "res://assets/world/ride-boss-entrance/sprite-suits/%s-%s.png" % [host.employee.id,mode]
	suit_ink.set_shader_parameter("stages",load(suit_path))
	rebuild_knockoff(mode)
	var animated := mode == "normal" and ResourceLoader.exists(atlas_path)
	if rider_overlay.get_parent() == rider: rider.remove_child(rider_overlay)
	for child in rider_overlay.get_children():
		rider_overlay.remove_child(child)
		child.queue_free()
	for child in rider.get_children():
		rider.remove_child(child)
		child.queue_free()
	var source: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Proof.MANIFEST))
	var contact: Array = source.rider_support_contacts[host.employee.id][mode]
	material_loader.rider = rider
	animated_rider = null
	animated_overlay = null
	previous_airborne = false
	landing_pose_until = 0
	for frame: Dictionary in flush.art.manifest.landing[host.employee.id][mode].front:
		material_loader.add_rider_frame(frame,Vector2(contact[0],contact[1]))
	if animated:
		animated_rider = Sprite3D.new()
		animated_rider.texture = load(atlas_path)
		animated_rider.hframes = 4
		animated_rider.vframes = 4
		animated_rider.pixel_size = .005
		animated_rider.offset = Vector2(0,96)
		animated_rider.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		animated_rider.alpha_scissor_threshold = .3
		animated_rider.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
		animated_rider.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		rider.add_child(animated_rider)

	# The ordinary rider remains the source for every exposed pixel; only board pixels recede.
	suit_base = animated_rider if animated else rider.get_child(0)
	board_ink.set_shader_parameter("rider_texture",suit_base.texture)
	var cell_rect := Vector4(0,0,4,4) # UV for Normal atlas cell zero spans [0,.25] on both axes.
	if not animated:
		var dest: Array = flush.art.manifest.landing[host.employee.id][mode].front[0].destination
		cell_rect = Vector4(128+2*(dest[0]-contact[0]),224+2*(dest[1]-contact[1]),2*dest[2],2*dest[3])/256.0
	board_ink.set_shader_parameter("cell_rect",cell_rect)
	board_ink.set_shader_parameter("mask_cell",Vector2(["normal","easy","hard"].find(mode),0 if host.employee.id=="tony" else 1))

	# An aligned translucent copy only shows through foreground machinery during a close pass.
	for sprite: Sprite3D in rider.get_children():
		var overlay := sprite.duplicate() as Sprite3D
		overlay.no_depth_test = true
		overlay.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
		overlay.modulate.a = .60
		overlay.render_priority = 2
		overlay.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rider_overlay.add_child(overlay)
		if sprite == animated_rider: animated_overlay = overlay
	rider.add_child(rider_overlay)
	rider_overlay.visible = false
	select_rider_pose(animated and flush.state == "ride")

func rebuild_knockoff(mode: String) -> void:
	for parent in [knocked_hero,loose_board]:
		for child in parent.get_children():
			parent.remove_child(child)
			child.queue_free()
	knockoff_frames.clear()
	var animation_key: String = host.employee.id+"_"+mode
	var animation: Dictionary = flush.art.manifest.animations[animation_key]
	for frame: Dictionary in animation.frames:
		var pose := Node3D.new()
		knocked_hero.add_child(pose)
		material_loader.rider = pose
		material_loader.add_rider_frame(frame,Vector2.ZERO)
		pose.visible = false
		knockoff_frames.append(pose)
	material_loader.rider = loose_board
	material_loader.add_rider_frame(flush.art.manifest.frames.landing_board,Vector2.ZERO)
	material_loader.rider = rider

func update_knockoff(active: bool, point: Vector2, height: float, facing: Basis) -> void:
	knocked_hero.visible = active
	loose_board.visible = active
	if not active:
		knockoff_active = false
		return
	if not knockoff_active: knockoff_start_height = maxf(height,0)
	knockoff_active = true
	var age := maxf(0,float(host.death_time))
	var flight := clampf(age/.65,0,1)
	var sink := smoothstep(.65,1.55,age)
	# Keep the buoyant board independent; the existing swim art has no board baked into it.
	loose_board.basis = facing*Basis(Vector3.BACK,sin(age*4)*.06)
	loose_board.position = world(point+Vector2(30*flight,0),3+sin(age*5)*2)
	knocked_hero.basis = facing*Basis(Vector3.BACK,-sin(flight*PI)*.5)
	knocked_hero.position = world(point+Vector2(-55*flight,0),
		knockoff_start_height*(1-flight)+sin(flight*PI)*45-sink*140)
	var index := int(age*10)%knockoff_frames.size()
	for i in knockoff_frames.size(): knockoff_frames[i].visible = i == index
	rider.visible = false

func select_rider_pose(use_atlas: bool) -> void:
	showing_ride_pose = use_atlas
	for sprite in rider.get_children():
		if sprite != rider_overlay: sprite.visible = (sprite == animated_rider) == use_atlas
	for sprite in rider_overlay.get_children():
		sprite.visible = (sprite == animated_overlay) == use_atlas

func update_rider_pose(model: RefCounted) -> void:
	var airborne: bool = model.jump_age >= 0
	if previous_airborne and not airborne: landing_pose_until = model.clock+.12
	previous_airborne = airborne
	var frame := 0
	var intent: Vector2 = model.steering_input
	if intent.is_zero_approx() and model.steering_velocity.length_squared() > 1.0:
		intent = model.steering_velocity.normalized()
	if airborne:
		var progress := clampf(model.jump_age/model.active_jump_duration,0,1)
		frame = 8+mini(5,int(progress*6))
	elif model.clock < landing_pose_until and landing_pose_until-model.clock <= .12:
		frame = 14 if landing_pose_until-model.clock > .06 else 15
	elif intent.length_squared() > .01:
		if absf(intent.x) > absf(intent.y): frame = 6 if intent.x < 0 else 7
		else: frame = 4 if intent.y < 0 else 5
	else:
		frame = int(model.clock/2.5)%4 if host.employee.id == "sean" else int(model.clock*4)%4
	# Settle onto the registered neutral pose through existing gameplay frames during the zoom.
	var entrance: RefCounted = model.boss_entrance
	if entrance.phase == "howl":
		zoom_entry_frame = frame
	elif entrance.phase == "zoom":
		if zoom_entry_frame >= 8:
			frame = zoom_entry_frame + int(entrance.age * 16)
			if frame > 15: frame = 0
		else:
			frame = zoom_entry_frame if entrance.age < .18 else 0
	elif entrance.phase in ["crawl","reveal","ready"]:
		frame = 0
	animated_rider.frame = frame
	animated_overlay.frame = frame

func cache_framing(course: Dictionary) -> void:
	framing_course = course
	framing_spans.clear()
	var stations: Array[Vector2] = []
	var ramps: Array[Vector2] = []
	for obstacle: Dictionary in course.obstacles:
		var start := float(obstacle.x)-float(obstacle.width)*.5
		if obstacle.get("station",false):
			stations.append(Vector2(start,start+float(obstacle.width)))
		elif obstacle.kind == "ramp":
			# Ramp release begins 1300px after launch; station release has a 200px hold.
			ramps.append(Vector2(start,float(obstacle.get("launch_x",obstacle.x))+1100))
	stations.sort_custom(func(a: Vector2,b: Vector2) -> bool: return a.x < b.x)
	for span in stations:
		if not framing_spans.is_empty() and span.x-framing_spans[-1].y <= 2400:
			framing_spans[-1].y = maxf(framing_spans[-1].y,span.y)
		else: framing_spans.append(span)
	framing_spans.append_array(ramps)

func update_world() -> void:
	rebuild_rider()
	var riding: bool = flush.state == "ride"
	var model: RefCounted = flush.ride
	var point: Vector2 = model.position if riding else Vector2(300,330)
	var height: float = model.render_height if riding else 0.0
	var pitch: float = -model.render_pitch if riding else 0.0
	var focus := Vector3(5.2,1.05,0)
	var view_size := 5.5
	# Frame the full-width fracture during its telegraph/impact, then ease back after withdrawal.
	if riding and model.encounter_index == 10:
		var age: float = model.encounter_clock
		var framing := smoothstep(1.25,2.35,age)*(1-smoothstep(3.65,4.1,age))
		# Establish the full strike/recovery frame during the warning, then hold it still.
		focus.y += .35*framing
		view_size = lerpf(5.5,9.0,framing)
	# Group nearby baskets, leaving the intervening Wave 2 sections at normal scale.
	# The approach establishes the far rim before commitment; hold framing in flight.
	if riding and model.continuous:
		if not is_same(framing_course,model.course): cache_framing(model.course)
		var progress: float = model.encounter_scroll+point.x
		var desired := 0.0
		for span in framing_spans:
			desired = maxf(desired,smoothstep(span.x-1800,span.x-1000,progress)
				*(1-smoothstep(span.y+200,span.y+1000,progress)))
		if model.jump_age < 0:
			machinery_framing = move_toward(machinery_framing,desired,get_process_delta_time()*2.0)
		focus.x = lerpf(focus.x,8.0,machinery_framing)
		view_size = lerpf(view_size,10.0,machinery_framing)
	else:
		machinery_framing = 0.0
	if camera.size != view_size: camera.size = view_size
	var angle := deg_to_rad(yaw)
	var tilt := deg_to_rad(35)
	focus.y -= (point.x/UNIT-focus.x)*sin(angle)*tan(tilt)
	if riding and model.boss_entrance.phase != "":
		var entrance: RefCounted = model.boss_entrance
		var zoom := 0.0
		if entrance.phase == "zoom": zoom = smoothstep(0,1.2,entrance.age)
		elif entrance.phase in ["crawl","reveal","ready"]: zoom = 1.0
		var reveal := smoothstep(0,entrance.REVEAL_SECONDS,entrance.age) if entrance.phase == "reveal" else 0.0
		if entrance.phase == "ready": reveal = 1.0
		var close_focus := world(point,height)+Vector3(0,.65,0)
		# Reveal gives the rider the left of frame while the head enters from the right.
		var track_center: Vector2 = (model.TRACK_MIN+model.TRACK_MAX)*.5
		close_focus = close_focus.lerp(world(track_center,0)+Vector3.UP*.64+camera.basis.x*2.05,reveal)
		focus = focus.lerp(close_focus,zoom)
		camera.size = lerpf(view_size,lerpf(2.5,6.7,reveal),zoom)
		if entrance.phase == "ready" and model.ayce != null:
			# On the rising track the far-bank target would sit behind the overhead jaw.
			var overhead: float = model.ayce.overhead_weight()*smoothstep(0,18,-yaw)
			camera.size += .83*overhead
			focus += camera.basis.y*1.27*overhead
			var shake: Vector2 = model.ayce.bite_shake()*camera.size/540.0
			focus -= camera.basis.x*(1.55*model.ayce.rear_weight()+shake.x)
			focus += camera.basis.y*shake.y
		if entrance.phase == "howl":
			focus += Vector3(sin(entrance.age*43),cos(entrance.age*51),0)*.035
	camera.position = focus+Vector3(sin(angle)*cos(tilt),sin(tilt),cos(angle)*cos(tilt))*16
	camera.look_at(focus)
	# Preserve the billboard projection on a constant-bank plane. Camera-facing up vectors otherwise
	# lean the rider's head through the far wall in this narrow channel despite a valid ground footprint.
	var tangent := Vector3(cos(pitch),sin(pitch),0)
	var projected := Vector2(camera.basis.x.dot(tangent),camera.basis.y.dot(tangent))
	var facing := Basis(Vector3(1/cos(angle),tan(angle)*tan(tilt),0),Vector3(0,1/cos(tilt),0),Vector3.BACK)
	var posture := Basis.IDENTITY
	if animated_rider and riding and host.life_state == "alive":
		update_rider_pose(model)
	elif riding and host.life_state == "alive":
		# Combined rider/board artwork cannot articulate limbs. Displace only with height
		# above the contact plane: its horizontal underside keeps the physical slope basis.
		var intent: Vector2 = model.steering_input
		var motion: Vector2 = model.steering_velocity/Vector2(maxf(model.x_speed,.001),maxf(model.bank_speed,.001))
		var response := intent*.45+motion.clamp(Vector2(-1,-1),Vector2.ONE)*.55
		var strength := .075 if host.employee.id == "tony" else .055
		posture.y.x = response.x*strength-response.y*strength*.55
	rider.basis = facing*Basis(Vector3.BACK,atan2(projected.y,projected.x))*Basis.from_scale(Vector3(projected.length(),1,1))*posture
	if riding:
		height += sin(model.recovery_clock/.6*PI)*.2*UNIT
		if host.life_state != "alive" and model.events.has("fall"):
			var opening: Rect2 = model.fall_opening()
			if opening.has_area():
				var inset := Vector2(minf(55,opening.size.x*.5),minf(14,opening.size.y*.5))
				point = point.lerp(point.clamp(opening.position+inset,opening.end-inset),
					smoothstep(0,.22,float(host.death_time)))
			height -= pow(maxf(0,minf(float(host.death_time),model.FALL_DURATION)-.1),2)*460
	rider.position = world(point,height)
	if checkpoint_cabinet: checkpoint_cabinet.update(self,riding)
	rider.visible = not riding or (model.capture.is_empty() and model.finale.is_empty() and not host.won and model.rider_visible(host))
	update_knockoff(riding and host.life_state != "alive" and bool(model.get("obstacle_knockoff")),point,height,facing)
	if riding and model.jump_age < 0 and model.checkpoint_view.body_on_board(model.checkpoint):
		rider.visible = false
		loose_board.visible = false
	update_actors(model if riding else null)
	fidget_view.update_effects(self,model if riding else null)
	var suit_phase: RefCounted = model.boss_entrance
	if riding and suit_phase.phase == "howl":
		# A short recoil pivots the original sprite around the board contact.
		rider.rotate_object_local(Vector3.BACK,.06*sin(suit_phase.age*20)*sin(PI*suit_phase.age/suit_phase.HOWL_SECONDS))
	var shaft: bool = riding and host.life_state != "alive" and model.ayce.front_fall.has_area()
	# Keep the arm on the depth-tested suit so the shaft rim hides it with the body.
	var aimed: bool = suit_phase.phase == "ready" and not shaft
	suit_ink.set_shader_parameter("independent_arm",aimed)
	board_ink.set_shader_parameter("independent_arm",aimed)
	suit.visible = riding and rider.visible and suit_phase.phase in ["crawl","reveal","ready"]
	suit_base.material_override = board_ink if suit.visible else null
	var powered: bool = suit.visible and suit_phase.phase == "ready"
	# The directional light otherwise casts a second rider onto the channel wall.
	suit_base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if powered else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	water.set_shader_parameter("suit_marker",powered and host.life_state == "alive")
	if powered:
		var ground := world(model.position+suit_phase.flight_offset)
		var landing := world(suit_phase.touchdown-Vector2(model.encounter_scroll,0))
		water.set_shader_parameter("rider_ground",Vector2(ground.x,ground.z))
		water.set_shader_parameter("landing_ground",Vector2(landing.x,landing.z))
		water.set_shader_parameter("landing_fraction",clampf(suit_phase.restart_age/.34,0,1))
		water.set_shader_parameter("lift_fraction",suit_phase.jump_height/suit_phase.JUMP_APEX)
		water.set_shader_parameter("hovering",suit_phase.jump_age < 0)
	shoulder_jets.visible = suit.visible
	if suit.visible:
		var coverage := 1.0
		var powered_age: float = suit_phase.age
		if suit_phase.phase == "crawl":
			coverage = smoothstep(0,suit_phase.CRAWL_SECONDS,suit_phase.age)
			powered_age = -1.0
		elif suit_phase.phase == "ready":
			powered_age += suit_phase.REVEAL_SECONDS
		var intent: Vector2 = suit_phase.hover_intent
		var lift := smoothstep(0,.42,powered_age)
		# Settle any frozen jump into a low hover above the board's track plane.
		var hover_height: float = .25+.025*sin(powered_age*5)+suit_phase.jump_height/UNIT
		rider.position.y = lerpf(rider.position.y,hover_height,lift)
		if suit_phase.phase == "ready":
			rider.position = world(point+suit_phase.flight_offset,0)+Vector3.UP*hover_height
			# Roll the registered sprite as one rigid plane, around its torso.
			var pivot := rider.basis.y*.49
			rider.basis = camera.basis*Basis(Vector3.BACK,-intent.x*.17-intent.y*.055)
			rider.position += pivot-rider.basis.y*.49
		if shaft:
			var age: float = host.death_time
			var opening: Rect2 = model.ayce.front_fall
			var start: Vector2 = point+suit_phase.flight_offset
			var inset := Vector2(85,55).min(opening.size*.5)
			var inside := start.clamp(opening.position+inset,opening.end-inset)
			var drop := maxf(0,age-.48)
			var wobble := sin(age*29)*.13*smoothstep(0,.09,age)*(1-smoothstep(.48,.81,age))
			var tilt_back := wobble+.53*smoothstep(.45,1.08,age)
			var bob := .065*sin(age*24)-.13*smoothstep(.08,.51,age)
			rider.position += world(start.lerp(inside,smoothstep(0,.54,age)))-world(start)
			rider.position.y += bob-5.6*drop*drop
			rider.rotate_object_local(Vector3.BACK,tilt_back)
			powered_age += age
		shoulder_jets.transform = rider.transform
		var boost: float = suit_phase.jet_boost
		var exhaust: float = suit_phase.jet_exhaust
		if powered and suit_phase.jump_age < 0:
			boost = .58*(1-smoothstep(0,.19,suit_phase.restart_age))
		if powered and host.life_state != "alive": exhaust = 0
		if shaft:
			var t: float = host.death_time
			# Two dwindling attempts to recover lift, then a powerless drop.
			exhaust = 1-smoothstep(.04,.14,t)
			exhaust += .95*smoothstep(.16,.21,t)*(1-smoothstep(.24,.32,t))
			exhaust += .63*smoothstep(.36,.40,t)*(1-smoothstep(.43,.52,t))
			boost = exhaust
		shoulder_jets.update_formation(coverage,powered_age,intent,boost,exhaust)
		suit.transform = rider.transform
		# The modeled shaft ends two metres down. Retire every layer behind the
		# masonry before the falling billboard can emerge below the finite wall.
		if shaft and rider.position.y < -2.65:
			rider.visible = false
			suit.visible = false
			shoulder_jets.visible = false
		suit_ink.set_shader_parameter("progress",coverage)
		# The hood blends in over the final third of the existing suit crawl.
		board_ink.set_shader_parameter("hood_coverage",smoothstep(2.0/3.0,1.0,coverage) if hero_key == "tonyeasy" else 0.0)
		board_ink.set_shader_parameter("progress",smoothstep(0,.65,coverage))
	waterfall.set_shader_parameter("flow_time",model.clock if riding else flush.landing_clock)
	# Use the continuous course clock, not encounter-local scroll, so banks do not snap at transitions.
	course_distance = model.clock*model.scroll_speed/UNIT if riding else flush.landing_clock*5.6
	for wall in [far_wall,near_wall]: wall.set_shader_parameter("course_distance",course_distance)
	walkway.uv1_offset.x = course_distance/4.0
	bed.set_shader_parameter("flow_offset",Vector2(course_distance/4.0,0))
	water.set_shader_parameter("flow_offset",Vector2(course_distance/4.0-
		(model.clock if riding else flush.landing_clock)*.14,0))

func update_actors(model: RefCounted) -> void:
	rider_overlay.visible = false
	var live: Dictionary = {}
	var openings := PackedVector4Array()
	var hatches := PackedVector4Array()
	if model != null:
		for obstacle: Dictionary in model.visual_obstacles:
			var point: Vector2 = model.obstacle_position(obstacle)
			# The channel mesh ends at x=38m. Even the longest upstream rail adds only 16m.
			if model.continuous and point.x-float(obstacle.width)*.5 > 54*UNIT: continue
			var key := str(obstacle.id)+":"+str(obstacle.get("visual_started",0))
			live[key] = obstacle
		if model.boss_entrance.phase == "ready":
			for hazard: Dictionary in model.ayce.hazards:
				if hazard.kind != "hole": continue
				var rect: Rect2 = hazard.rect
				var center := rect.get_center()
				# A widening bite needs a matching opening mesh as well as a larger floor cutout.
				var gap_key := str(hazard.id)+":"+str(rect.size.x)
				live[gap_key] = {"id":hazard.id,"kind":"gap","art_id":"ayce_hole",
					"x":center.x+model.encounter_scroll,"y":center.y,"width":rect.size.x,"depth":rect.size.y}
	# Return old instances before acquiring replacements, including checkpoint retries.
	for key: String in actors.keys():
		if not live.has(key): retire_actor(key)
	if model != null:
		for key: String in live:
			var obstacle: Dictionary = live[key]
			if not actors.has(key):
				var pool_key := actor_signature(obstacle)
				var actor: Node3D
				if actor_pool.has(pool_key) and not actor_pool[pool_key].is_empty():
					actor = actor_pool[pool_key].pop_back()
				else:
					# Custom/debug courses remain supported; authored gameplay is fully prewarmed.
					actor = make_actor(obstacle)
				actors[key] = actor
			var actor: Node3D = actors[key]
			actor.set_meta("obstacle",obstacle)
			actor.visible = true
			var point: Vector2 = model.obstacle_position(obstacle)
			actor.position = world(point)
			var can_occlude: bool = str(obstacle.art_id).begins_with("valve_") or obstacle.get("station",false)
			var half_depth := float(obstacle.depth)*BANK_SCALE/200.0
			if can_occlude and host.life_state == "alive" and rider.position.z < actor.position.z+half_depth:
				var separation := absf(camera.basis.x.dot(rider.position-actor.position))
				var projected_half := absf(camera.basis.x.x)*float(obstacle.width)/200.0+absf(camera.basis.x.z)*half_depth
				if separation < projected_half+.65: rider_overlay.visible = true
			if obstacle.kind in ["gap","long_pit"]:
				actor.get_node("opening").visible = model.obstacle_active(obstacle)
				if model.obstacle_active(obstacle):
					var half := Vector2(obstacle.width,obstacle.depth*BANK_SCALE)/200.0
					openings.append(Vector4(actor.position.x-half.x,actor.position.z-half.y,
						actor.position.x+half.x,actor.position.z+half.y))
			animate_actor(actor,obstacle,model)
			if actor.has_node("hand") and actor.get_node("hand").visible:
				var center: Vector3 = actor.get_node("hand").hatch_point+actor.position
				var half: Vector2 = actor.get_node("hand").aperture_size*.5
				hatches.append(Vector4(center.x-half.x,center.y-half.y,center.x+half.x,center.y+half.y))
	far_wall.set_shader_parameter("hatch_count",mini(hatches.size(),8))
	hatches.resize(8)
	far_wall.set_shader_parameter("hatches",hatches)
	water.set_shader_parameter("opening_count",mini(openings.size(),32))
	var live_opening_count := openings.size()
	openings.resize(32)
	water.set_shader_parameter("openings",openings)
	bed.set_shader_parameter("opening_count",mini(live_opening_count,32))
	bed.set_shader_parameter("openings",openings)

func build_actor(actor: Node3D, obstacle: Dictionary) -> void:
	var width := float(obstacle.width)/UNIT
	var depth := float(obstacle.depth)/UNIT*BANK_SCALE
	var rect := Rect2(-width*.5,-depth*.5,width,depth)
	if obstacle.kind in ["gap","long_pit"]:
		var opening := Node3D.new()
		opening.name = "opening"
		actor.add_child(opening)
		var a := rect.position
		var b := rect.end
		var bank := (float(obstacle.y)-330)/UNIT*BANK_SCALE
		a.y = maxf(a.y,-WATER_HALF-bank)
		b.y = minf(b.y,WATER_HALF-bank)
		# Avoid coincident faces with channel walls; collision and water boundaries remain exact.
		a += Vector2(.006,.006)
		b -= Vector2(.006,.006)
		var rim: Array[Vector3] = [Vector3(a.x,0,a.y),Vector3(b.x,0,a.y),
			Vector3(b.x,0,b.y),Vector3(a.x,0,b.y)]
		for i in 4:
			Geometry.quad(opening,[rim[i],rim[(i+1)%4],rim[(i+1)%4]-Vector3.UP*2,rim[i]-Vector3.UP*2],
				materials.hole_wall)
		Geometry.floor_patch(opening,Rect2(a,b-a),-2,materials.hole_wall,true)
		# Water spills only from water-adjacent edges, never out of the solid channel banks.
		for edge in 4:
			if edge == 0 and a.y+bank <= -WATER_HALF+.02: continue
			if edge == 2 and b.y+bank >= WATER_HALF-.02: continue
			var p := rim[edge]
			var q := rim[(edge+1)%4]
			var inward := Vector3(-((q-p).z),0,(q-p).x).normalized()
			var length := p.distance_to(q)
			var previous_p := p-inward*.06+Vector3.UP*.008
			var previous_q := q-inward*.06+Vector3.UP*.008
			var previous_v := 0.0
			for step: Vector2 in [Vector2(.04,-.025),Vector2(.10,-.12),Vector2(.15,-.4),Vector2(.19,-1.9)]:
				var next_p := p+inward*step.x+Vector3.UP*step.y
				var next_q := q+inward*step.x+Vector3.UP*step.y
				Geometry.quad(opening,[previous_p,previous_q,next_q,next_p],waterfall,
					[Vector2(0,previous_v),Vector2(length,previous_v),Vector2(length,-step.y),Vector2(0,-step.y)])
				previous_p = next_p
				previous_q = next_q
				previous_v = -step.y
		if obstacle.has("activates_at"): build_fragments(actor,a,b)
		if str(obstacle.art_id) == "maintenance_hand_gap":
			var hand := Hand.new()
			hand.name = "hand"
			actor.add_child(hand)
			hand.configure(materials)
		if str(obstacle.art_id).begins_with("strainer_gap_"):
			var machine := Node3D.new()
			machine.name = "machine"
			actor.add_child(machine)
			Props.strainer(machine,width,depth,materials)
	elif obstacle.kind == "deck":
		var top_height := float(obstacle.get("surface_height",12.0))/UNIT
		var metal: bool = str(obstacle.get("landing_material","porcelain")) == "metal"
		if metal:
			# A cover, collar, barrel and foot form one visible load path to the shaft floor.
			var radii := rect.size*.5
			Geometry.ellipse(actor,Vector2.ZERO,radii*.96,top_height-.18,-.28,
				materials.support_iron,materials.support_iron)
			Geometry.ellipse(actor,Vector2.ZERO,radii*.90,-.28,-1.90,
				materials.support_iron,materials.support_iron)
			Geometry.ellipse(actor,Vector2.ZERO,radii*.98,-1.90,-2,
				materials.support_iron,materials.support_iron)
			Geometry.ellipse(actor,Vector2.ZERO,radii*.92,-.61,-.69,
				materials.support_iron,materials.support_iron)
			for index in 8:
				var angle := TAU*index/8.0
				var point := Vector3(cos(angle)*radii.x*.91,-.65,sin(angle)*radii.y*.91)
				var bolt := Props.cylinder(actor,.035,.035,point,materials.brass_side)
				bolt.quaternion = Quaternion(Vector3.UP,Vector3(cos(angle)/radii.x,0,sin(angle)/radii.y).normalized())
			build_cap(actor,rect.size*.5,top_height)
		else:
			Geometry.slab(actor,rect,top_height,.18,materials.porcelain_top,materials.porcelain_side)
			for x in [-width*.3,width*.3]:
				Props.box(actor,Vector3(.34,.12,depth*.72),Vector3(x,top_height-.24,0),materials.support_iron)
				for z in [-depth*.28,depth*.28]:
					var post_top := top_height-.30
					Props.box(actor,Vector3(.26,post_top+2,.26),Vector3(x,(post_top-2)*.5,z),materials.support_iron)
					Props.box(actor,Vector3(.4,.10,.4),Vector3(x,-1.95,z),materials.support_iron)
			Geometry.ellipse(actor,Vector2(width*.28,0),Vector2(.14,.14),top_height+.003,top_height,
				materials.basin_drain,materials.porcelain_side)
	elif obstacle.kind == "ramp":
		build_ramp(actor,width,depth,float(obstacle.get("rise",40))/UNIT)
	else:
		build_prop(actor,obstacle)

func build_fragments(actor: Node3D, a: Vector2, b: Vector2) -> void:
	var debris := Node3D.new()
	debris.name = "debris"
	actor.add_child(debris)
	# A bounded deterministic fracture: irregular slab prisms retain the track's face/edge materials.
	for index in 18:
		var fragment := Node3D.new()
		debris.add_child(fragment)
		var angle := index*2.39996
		var radius := .08+float(index%4)*.025
		var points: Array[Vector3] = []
		for corner in 5:
			var turn := TAU*corner/5.0
			var scale := .75+float((index+corner)%3)*.15
			points.append(Vector3(cos(turn)*radius*scale,0,sin(turn)*radius*scale))
		for corner in 5:
			var p := points[corner]
			var q := points[(corner+1)%5]
			Geometry.mesh(fragment,PackedVector3Array([Vector3.ZERO,q,p]),
				PackedVector2Array([Vector2(.5,.5),Vector2(q.x,q.z)*3+Vector2.ONE*.5,
				Vector2(p.x,p.z)*3+Vector2.ONE*.5]),materials.channel)
			Geometry.quad(fragment,[p,q,q-Vector3.UP*.09,p-Vector3.UP*.09],materials.hole_wall)
		var start := Vector3(lerpf(a.x+.15,b.x-.15,float(index%3)/2),-.025,
			lerpf(a.y+.15,b.y-.15,float(index/3)/5))
		fragment.set_meta("start",start)
		fragment.set_meta("velocity",Vector3(cos(angle)*.55,.5+float(index%4)*.35,sin(angle)*.55))
		fragment.set_meta("spin",Vector3(sin(angle)*4,cos(angle)*3,2+float(index%3)))
		fragment.set_meta("bounds",Rect2(a+Vector2.ONE*.16,b-a-Vector2.ONE*.32))

func animate_fragments(actor: Node3D, age: float) -> void:
	var debris := actor.get_node("debris")
	debris.visible = age >= 0
	if age < 0: return
	for fragment: Node3D in debris.get_children():
		var start: Vector3 = fragment.get_meta("start")
		var velocity: Vector3 = fragment.get_meta("velocity")
		var bounds: Rect2 = fragment.get_meta("bounds")
		# Ballistic flight ends on the shaft floor; rubble remains until the whole opening departs.
		var landing := (velocity.y+sqrt(velocity.y*velocity.y+19.6*(start.y+1.9)))/9.8
		var time := minf(age,landing)
		var point := start+velocity*time-Vector3.UP*4.9*time*time
		point.x = clampf(point.x,bounds.position.x,bounds.end.x)
		point.z = clampf(point.z,bounds.position.y,bounds.end.y)
		fragment.position = point
		fragment.rotation = fragment.get_meta("spin")*time

func build_cap(actor: Node3D, radii: Vector2, top: float) -> void:
	# A physical shoulder catches light above the cylindrical wall; the top remains the model's 12cm plane.
	var inner := radii-Vector2.ONE*.015
	Geometry.ellipse(actor,Vector2.ZERO,inner,top-.015,top-.18,materials.brass_top,materials.brass_side,false)
	Geometry.ellipse(actor,Vector2.ZERO,radii,top,top-.001,materials.brass_top,materials.brass_side)
	for i in 96:
		var a := Vector2.from_angle(TAU*i/96.0)
		var b := Vector2.from_angle(TAU*(i+1)/96.0)
		Geometry.quad(actor,[Vector3(a.x*inner.x,top-.015,a.y*inner.y),
			Vector3(b.x*inner.x,top-.015,b.y*inner.y),Vector3(b.x*radii.x,top,b.y*radii.y),
			Vector3(a.x*radii.x,top,a.y*radii.y)],materials.brass_side)

func build_ramp(actor: Node3D, width: float, depth: float, rise: float) -> void:
	# Use the simulation's quadratic contact surface, with closed sides continuing to the bed.
	for i in 48:
		var a := float(i)/48
		var b := float(i+1)/48
		var x0 := (a-.5)*width
		var x1 := (b-.5)*width
		var h0 := rise*a*a
		var h1 := rise*b*b
		Geometry.quad(actor,[Vector3(x0,h0,-depth*.5),Vector3(x1,h1,-depth*.5),
			Vector3(x1,h1,depth*.5),Vector3(x0,h0,depth*.5)],materials.ramp_top,
			[Vector2(a*width,0),Vector2(b*width,0),Vector2(b*width,depth),Vector2(a*width,depth)])
		for z in [-depth*.5,depth*.5]:
			Geometry.quad(actor,[Vector3(x0,h0,z),Vector3(x1,h1,z),Vector3(x1,-.8,z),Vector3(x0,-.8,z)],
				materials.ramp_side,[Vector2(x0,h0),Vector2(x1,h1),Vector2(x1,-.8),Vector2(x0,-.8)])
	for x in [-width*.5,width*.5]:
		var top := rise if x > 0 else 0.0
		Geometry.quad(actor,[Vector3(x,top,-depth*.5),Vector3(x,top,depth*.5),
			Vector3(x,-.8,depth*.5),Vector3(x,-.8,-depth*.5)],materials.ramp_side)
	# Exposed stiffeners connect the inclined plate to a bed-level footing on both visible sides.
	for z in [-depth*.5,depth*.5]:
		Props.box(actor,Vector3(width,.10,.12),Vector3(0,-.75,z),materials.support_iron)
		for fraction in [.2,.5,.8]:
			# Use the lower edge of each rib's width, leaving clearance beneath the curved plate.
			var contact_fraction: float = maxf(0,fraction-.05/width)
			var height: float = rise*contact_fraction*contact_fraction-.035
			Props.box(actor,Vector3(.10,height+.7,.08),
				Vector3((fraction-.5)*width,(height-.7)*.5,z),materials.support_iron)

func build_prop(actor: Node3D, obstacle: Dictionary) -> void:
	Props.build(actor,obstacle,materials,BANK_SCALE)
	if obstacle.kind == "overhead": gantry(actor,obstacle)

func gantry(actor: Node3D, obstacle: Dictionary) -> void:
		var offset := -(float(obstacle.y)-330)/UNIT*BANK_SCALE
		var beam_height := 3.3 if str(obstacle.art_id).begins_with("strainer_gap_") else 2.4
		# A braced far-wall cantilever leaves the foreground play corridor unobstructed.
		Props.box(actor,Vector3(.18,.18,4.7),Vector3(0,beam_height,offset),materials.cast_iron)
		Props.box(actor,Vector3(.24,beam_height+.8,.24),Vector3(0,(beam_height-.8)*.5,-2.25+offset),materials.cast_iron)
		Props.rod(actor,Vector3(0,1.1,-2.25+offset),Vector3(0,beam_height,-.5+offset),.075,materials.cast_iron)

func animate_actor(actor: Node3D, obstacle: Dictionary, model: RefCounted) -> void:
	if actor.has_node("debris"):
		animate_fragments(actor,model.visual_age(obstacle)-float(obstacle.activates_at))
	if str(obstacle.art_id) == "maintenance_hand_gap":
		actor.get_node("hand").animate(model.mechanism_age(obstacle),model.obstacle_art.manifest.hand_timeline,camera)
	if str(obstacle.art_id) == "float_ball":
		var pivot := Vector3(0,.55,-WATER_HALF-actor.position.z)
		actor.get_node("pivot").position = pivot
		Props.align_rod(actor.get_node("arm"),pivot,Vector3(0,-.05,0))
	if str(obstacle.art_id).begins_with("strainer_gap_"):
		var machine: Node3D = actor.get_node("machine")
		var age: float = model.mechanism_age(obstacle)
		# Keep the committed footprint fixed while the basket falls through it.
		var height := FallingStrainer.height(age,3.1)/UNIT
		machine.visible = height < FallingStrainer.START_HEIGHT/UNIT and height > -6.5
		machine.get_node("basket").position.y = height
