extends SceneTree
## Exercise both channel slopes independently of rendering and input timing.
const Encounter = preload("res://scripts/ride_ayce.gd")

class ChannelProjection extends Node3D:
	var configured := true
	var camera: Node3D = self
	var slope := .15

	func world(point: Vector2, height := 0.0) -> Vector3:
		return Vector3(point.x, height, point.y)

	func unproject_position(point: Vector3) -> Vector2:
		return Vector2(point.x, point.z + (point.x - 680) * slope - point.y)

func _initialize() -> void:
	var view := ChannelProjection.new()
	for slope in [-.15,.15]:
		view.slope = slope
		var boss := Encounter.new()
		boss.attack = "sushi-buffet"
		boss.phase = "active"
		boss.length = 3
		var landed := false
		var airborne := false
		var widest := 0.0
		var narrowest := INF
		for frame in 180:
			boss.age = frame / 60.0
			boss.head_rect.position = Vector2(470,64)
			boss.align_presentation(view,Vector2.ZERO,0)
			var rect := boss.head_rect
			widest = maxf(widest,rect.size.x)
			narrowest = minf(narrowest,rect.size.x)
			if boss.immersion > 0:
				landed = true
				assert(absf(rect.end.y - rect.size.y * boss.immersion - boss.water_y) < .01)
			elif rect.end.y < boss.water_y:
				airborne = true
		assert(landed and airborne and widest > narrowest * 1.05)
	view.free()
	print("PASS AYCE spring, beard immersion and landing on both projected slopes")
	quit()
