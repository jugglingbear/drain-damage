extends SceneTree
const Game = preload("res://scripts/integrated_first_call.gd")
const Batches = preload("res://scripts/ride_static_batches.gd")

func _initialize() -> void:
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(960,540)
	root.position = Vector2i(80,80)
	call_deferred("checks")

var record_details: Dictionary = {}
var normal_records: Dictionary = {}

func record(mesh: Mesh, pose: Transform3D, state: Variant, shadow: int, layers: int) -> int:
	var detail := [hash(mesh.surface_get_arrays(0)),stable_pose(pose),hash(state),shadow,layers]
	var key := hash(detail)
	record_details[key] = detail
	return key

func stable_pose(pose: Transform3D) -> Array:
	# MultiMesh stores transforms as32-bit instance buffers; allow only subpixel storage rounding.
	return [pose.origin.snapped(Vector3.ONE*.0001),pose.basis.x.snapped(Vector3.ONE*.0001),
		pose.basis.y.snapped(Vector3.ONE*.0001),pose.basis.z.snapped(Vector3.ONE*.0001)]

func geometry_records(node: Node3D, transform := Transform3D.IDENTITY) -> Array:
	var records: Array = []
	var at := transform*node.transform
	if node is MeshInstance3D:
		var material = node.material_override
		var state = Batches.material_state(material) if material != null else null
		if node.mesh is ArrayMesh:
			var arrays: Array = node.mesh.surface_get_arrays(0)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			if indices.is_empty():
				for index in vertices.size(): indices.append(index)
			for triangle in range(0,indices.size(),3):
				var corners := []
				var normals: Array[Vector3] = []
				for corner in range(3):
					var vertex := indices[triangle+corner]
					var normal: Vector3 = arrays[Mesh.ARRAY_NORMAL][vertex]
					var uv: Vector2 = arrays[Mesh.ARRAY_TEX_UV][vertex]
					corners.append([vertices[vertex],uv])
					normals.append(normal)
				var detail := [corners,stable_pose(at),hash(state),node.cast_shadow,node.layers]
				var key := hash(detail)
				record_details[key] = detail
				normal_records[key] = normals
				records.append(key)
		else:
			records.append(record(node.mesh,at,state,node.cast_shadow,node.layers))
	elif node is MultiMeshInstance3D:
		var state = Batches.material_state(node.material_override)
		for index in node.multimesh.instance_count:
			var pose: Transform3D = node.get_meta("source_transforms")[index] if DisplayServer.get_name() == "headless" else node.multimesh.get_instance_transform(index)
			records.append(record(node.multimesh.mesh,at*pose,state,node.cast_shadow,node.layers))
	for child in node.get_children():
		if child is Node3D: records.append_array(geometry_records(child,at))
	return records

func checks() -> void:
	var game := Game.new()
	var initializing := Time.get_ticks_usec()
	root.add_child(game)
	print("GAME_INITIALIZE_US ",Time.get_ticks_usec()-initializing)
	game.set_process(false)
	game.set_physics_process(false)
	game.flush.enter_ride(game)
	var view = game.flush.world_view
	view.set_process(false)
	var start := Time.get_ticks_usec()
	view._process(0)
	print("CONFIGURE_US ",Time.get_ticks_usec()-start," POOL_PREPARE_US ",view.preparation_usec,
		" POOL_BUILDS ",view.actor_build_count," MESH_SAVINGS ",view.pooled_mesh_savings)
	view.update_actors(null)
	# Batch equivalence includes original vertices/normals/UVs, per-instance transforms and material state.
	var source: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://levels/level-two-ride-showcase.json"))
	for index in [1,3,5,6,9,10,11]:
		var obstacle: Dictionary = source.encounters[index].obstacles[0]
		var raw := Node3D.new()
		view.add_child(raw)
		view.build_actor(raw,obstacle)
		var expected := geometry_records(raw)
		var expected_normals := normal_records.duplicate(true)
		# The standalone showcase templates are no longer the composed course's pool keys.
		var cached: Node3D = view.make_actor(obstacle)
		var actual := geometry_records(cached)
		expected.sort()
		actual.sort()
		if expected != actual:
			for key in expected:
				if not actual.has(key):
					print("EXPECTED ",record_details.get(key,"array triangle"))
					break
			for key in actual:
				if not expected.has(key):
					print("ACTUAL ",record_details.get(key,"array triangle"))
					break
			push_error("Instancing equivalence mismatch index%s counts%s/%s" % [index,expected.size(),actual.size()])
			game.free()
			quit(1)
			return
		for key in expected:
			if not expected_normals.has(key): continue
			for corner in 3:
				assert(expected_normals[key][corner].distance_to(normal_records[key][corner]) < .0002,
					"Normal compression may only introduce tiny floating-point rounding")
		raw.free()
		cached.free()
	var prepared: int = view.actor_build_count
	var ride = game.flush.ride
	for difficulty in ["easy","normal","hard"]:
		game.difficulty = difficulty
		var seen := {}
		for seed_value in 256:
			game.run_seed = seed_value
			game.flush.enter_ride(game)
			var bank := 0
			for obstacle: Dictionary in ride.visual_obstacles:
				if obstacle.get("station",false):
					bank = signi(int(obstacle.y)-330)
					break
			assert(bank != 0)
			var variant := Vector2i(bank,ride.definition.elbow_followups)
			if seen.has(variant): continue
			seen[variant] = true
			sweep(view,ride)
			if seen.size() == 6: break
		assert(seen.size() == 6,"Exercise both mirrored banks and all follow-up counts")
		for full in [false,true]:
			ride.start_wave_three(game,421.0,false,full)
			sweep(view,ride)
		game.flush.enter_ride(game)
		sweep(view,ride)
		assert(view.actor_build_count == prepared,"Transitions and retries must reuse prewarmed actors")
	game.free()
	print("PASS: continuous and translated courses, retries, exact batch geometry and hidden pool retirement")
	quit()

func sweep(view: Node3D, ride: RefCounted) -> void:
	var visible := 0
	for x in range(0,int(ride.definition.world_finish)+200,240):
		ride.clock = float(x)/ride.scroll_speed
		ride.encounter_clock = ride.clock
		ride.encounter_scroll = x
		ride.prune_departed_visuals()
		view.update_actors(ride)
		visible = maxi(visible,view.actors.size())
		for actor: Node3D in view.actors.values():
			var obstacle: Dictionary = actor.get_meta("obstacle")
			assert(actor.get_meta("pool_key") == view.actor_signature(obstacle))
			assert(actor.position.is_equal_approx(view.world(ride.obstacle_position(obstacle))))
	assert(visible > 0)
	view.update_actors(null)
	for pool: Array in view.actor_pool.values():
		for actor: Node3D in pool: assert(is_instance_valid(actor) and not actor.visible)
