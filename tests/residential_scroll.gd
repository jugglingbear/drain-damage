extends SceneTree
## Run with a graphical 960x540 window. Compare shared scenery pixels as the camera crosses panel joins.

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	if DisplayServer.get_name() == "headless" or root.size != Vector2i(960,540):
		push_error("Street scrolling requires a rendered 960x540 viewport")
		quit(1)
		return
	var game = load("res://scripts/integrated_first_call.gd").new()
	game.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	root.add_child(game)
	while not game.startup_complete: await process_frame
	game.set_process(false)
	game.set_physics_process(false)
	if not await game.prepare_residential():
		quit(1)
		return
	game.residential.start(game)
	game.residential.age = game.residential.ARRIVAL
	game.player.x = -200
	var previous: Image
	var left := 0
	var failures := 0
	var positions := [0,1]
	for panel in range(1,game.residential.layout.street_panels.size()):
		var edge := panel*960
		positions.append_array([edge-480,edge-1,edge,edge+1])
	var last := int(game.residential.layout.width)-960
	positions.append_array([last-1,last])
	for x: int in positions:
		game.camera_x = x
		game.queue_redraw()
		await RenderingServer.frame_post_draw
		var frame := root.get_texture().get_image()
		if previous:
			# Exclude the screen-fixed player HUD and version badge.
			var shift := x-left
			var before := previous.get_region(Rect2i(shift,84,960-shift,414))
			var after := frame.get_region(Rect2i(0,84,960-shift,414))
			if before.get_data() != after.get_data():
				push_error("Street pixels changed between camera positions %d and %d" % [left,x])
				failures += 1
		previous = frame
		left = x
	game.queue_free()
	await process_frame
	print("City scrolling: ",positions.size()-1," comparisons, ",failures," failures")
	quit(0 if failures == 0 else 1)
