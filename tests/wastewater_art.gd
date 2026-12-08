extends SceneTree
const Data = preload("res://scripts/combat_data.gd")
const Pipe = preload("res://scripts/wastewater_art.gd")

class PipeCanvas extends Node2D:
	var renderer: RefCounted
	func _draw() -> void:
		draw_set_transform(Vector2(-100, 0))
		renderer.draw(self, 100, 10, false)

func _initialize() -> void:
	assert(Data.load_data())
	assert(Data.bundle.has("wastewater"), "Engineering must bundle wastewater manifest/profile")
	var renderer = Pipe.new()
	assert(renderer.configure(Data.bundle.wastewater))
	for camera in [0.0, 1600.0, 4650.0, 7400.0, 9600.0, 12000.0, 13800.0, 14150.0, 14240.0]:
		var plan: Array[Dictionary] = renderer.commands(camera, 10)
		assert(not plan.is_empty())
		var count := 0
		var bore_width := 0.0
		for command: Dictionary in plan:
			var rect: Rect2 = command.rect
			assert(rect.position.x >= camera and rect.end.x <= minf(camera+960,15200)+0.001)
			if command.id == "interior": bore_width += rect.size.x
			assert(rect.position.y >= 456 and rect.end.y <= 528.001)
			assert(command.alpha >= 0 and command.alpha <= 1)
			if command.id in renderer.debris_ids:
				count += 1
				assert(rect.position.y >= 464 and rect.end.y <= 520.001)
			if rect.position.x >= 14150:
				assert(command.id != "water-a" and command.id not in renderer.debris_ids)
		assert(count <= 8)
		assert(is_equal_approx(bore_width,minf(960,15200-camera)),"Pipe must cover the extended route viewport")
		renderer.commands(0, 99)
		assert(plan == renderer.commands(camera, 10), "Backtracking/frozen-clock determinism")
	# Fractional mirrored seams previously exposed the pipe for isolated frames.
	for frame in range(181):
		var edge := 0.0
		for part: Dictionary in renderer.commands(0, frame / 60.0):
			if part.id != "water-a": continue
			assert(absf(part.rect.position.x - edge) < 0.001, "Gap in opening water at frame %d" % frame)
			edge = part.rect.end.x
		assert(absf(edge - 960) < 0.001)
	var early: Array = renderer.commands(0, 10)
	assert(early != renderer.commands(0, 11), "Water and debris must animate")
	assert(renderer.commands(14150, 10) == renderer.commands(14150, 11), "Terminal must be motionless")
	var exclusions: Array[Vector2] = [Vector2(1020, 1187.08943), Vector2(13320, 13487.08943)]
	for camera in [900.0, 13000.0]:
		for clock in [0.0, 10.0, 23.5]:
			var original := renderer.commands(camera, clock)
			var clipped := renderer.commands(camera, clock, false, exclusions)
			for command: Dictionary in clipped:
				if command.id != "water-a" and command.id not in renderer.debris_ids:
					assert(command in original, "Dry pipe interior and rims must remain unchanged")
					continue
				for interval: Vector2 in exclusions:
					assert(command.rect.end.x <= interval.x or command.rect.position.x >= interval.y,
						"Water and floating debris must not render behind outlet")
	# Cropping a mirrored tile must retain the correct source edge.
	var tile: Array[Dictionary] = [{"id":"water-a", "rect":Rect2(0,464,100,56),
		"source":Rect2(200,0,200,56), "flip":true, "alpha":1.0}]
	var cut: Array[Vector2] = [Vector2(40,60)]
	var pieces := renderer._exclude_water(tile, cut)
	assert(pieces.size() == 2)
	assert(pieces[0].source == Rect2(320,0,80,56))
	assert(pieces[1].source == Rect2(200,0,80,56))
	var plug_width := 0.0
	for command: Dictionary in renderer.commands(14150, 10):
		if command.id == "plug":
			assert(command.rect.position.y == 464 and command.rect.size.y == 56)
			plug_width += command.rect.size.x
	assert(is_equal_approx(plug_width, 960), "Terminal fills entire visible bore")
	for command: Dictionary in renderer.commands(5000, 10, true):
		assert(command.id != "plug" and command.rect.end.x <= 6000)
	assert(renderer.profile.sample(5500, true).water > 0.5)
	assert(not Pipe.new().configure({}), "Missing art must not produce substitute drawings")
	var canvas := PipeCanvas.new()
	canvas.renderer = renderer
	root.add_child(canvas)
	canvas.queue_redraw()
	await process_frame
	await process_frame
	canvas.queue_free()
	print("PASS: bundled pipe art, clipping, motion, deterministic pause/backtracking, terminal and trial")
	quit()
