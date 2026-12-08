extends RefCounted
## Screen-space silhouette contact shares the layers and registration used by the renderer.
const Mouth = preload("res://scripts/ayce_mouth.gd")
const Aim = preload("res://scripts/ride_bfp_view.gd")
static var images := {}
static var outlines := {}

static func pixels(texture: Texture2D) -> Image:
	if not images.has(texture):
		var image := texture.get_image()
		if image.is_compressed(): image.decompress()
		images[texture] = image
	return images[texture]

static func sample(texture: Texture2D, uv: Vector2) -> Color:
	if uv.x < 0 or uv.y < 0 or uv.x >= 1 or uv.y >= 1: return Color.TRANSPARENT
	var image := pixels(texture)
	return image.get_pixel(int(uv.x*image.get_width()),int(uv.y*image.get_height()))

static func projected(view: Node3D, node: Node3D, origin: Vector3, x: Vector3, y: Vector3) -> Transform2D:
	var a: Vector2 = view.camera.unproject_position(node.to_global(origin))
	return Transform2D(view.camera.unproject_position(node.to_global(origin+x))-a,
		view.camera.unproject_position(node.to_global(origin+y))-a,a)

static func layers(host: Node2D, view: Node3D) -> Array:
	Aim.prepare()
	var part := Aim.parts(host)
	var result := []
	var body := projected(view,view.suit,Vector3(-.64,1.12,0),Vector3(1.28,0,0),Vector3(0,-1.28,0))
	result.append({"texture":part.body,"transform":body})
	var arm := Aim.arm_geometry(host,view)
	var direction: Vector2 = host.flush.ride.boss_entrance.cannon.direction
	var basis := Transform2D(direction.angle(),Vector2.ZERO)
	basis.x *= 256*float(arm.scale)
	basis.y *= 256*float(arm.scale)
	basis.origin = arm.anchor-basis*(Vector2(arm.pivot)/256.0)
	result.append({"texture":part.arm,"transform":basis})
	var jets = view.get("shoulder_jets")
	if is_instance_valid(jets) and jets.visible:
		for pod: Sprite3D in jets.pods:
			if not pod.visible: continue
			var rect := pod.get_item_rect()
			var size: float = pod.pixel_size
			var transform := projected(view,pod,Vector3(rect.position.x,rect.end.y,0)*size,
				Vector3(rect.size.x,0,0)*size,Vector3(0,-rect.size.y,0)*size)
			if pod.flip_h:
				transform.origin += transform.x
				transform.x = -transform.x
			result.append({"texture":pod.texture,"transform":transform})
	var base: Sprite3D = view.suit_base
	if is_instance_valid(base) and base.visible:
		# Sprite3D positive offset.y moves up; get_item_rect stores that offset unchanged.
		var rect := base.get_item_rect()
		var size: float = base.pixel_size
		var transform := projected(view,base,Vector3(rect.position.x,rect.end.y,0)*size,
			Vector3(rect.size.x,0,0)*size,Vector3(0,-rect.size.y,0)*size)
		var cell := Vector2(base.frame%base.hframes,base.frame/base.hframes)
		result.append({"texture":base.texture,"transform":transform,
			"source":Rect2(cell/Vector2(base.hframes,base.vframes),Vector2.ONE/Vector2(base.hframes,base.vframes)),
			"board":view.board_ink})
	return result

static func layer_alpha(layer: Dictionary, uv: Vector2) -> float:
	var source: Rect2 = layer.get("source",Rect2(0,0,1,1))
	var original := source.position+uv*source.size
	var alpha := sample(layer.texture,original).a
	if not layer.has("board"): return alpha
	var shader: ShaderMaterial = layer.board
	var mapping: Vector4 = shader.get_shader_parameter("cell_rect")
	var cell := Vector2(mapping.x,mapping.y)+original*Vector2(mapping.z,mapping.w)
	var mask_cell: Vector2 = shader.get_shader_parameter("mask_cell")
	var board: Texture2D = shader.get_shader_parameter("board_regions")
	if sample(board,(mask_cell+cell.clamp(Vector2(.001,.001),Vector2(.999,.999)))/Vector2(3,2)).r > .5:
		return 0.0
	var mask: Texture2D = shader.get_shader_parameter("arm_mask")
	alpha *= 1-sample(mask,cell).r
	var hood: float = shader.get_shader_parameter("hood_coverage")
	if hood > 0: alpha *= 1-hood*sample(shader.get_shader_parameter("hood_trim"),cell).r
	return alpha

static func head_solid(point: Vector2, pose: Dictionary) -> bool:
	var rect: Rect2 = pose.rect
	var center := rect.get_center()
	var local := center+(point-center).rotated(-float(pose.get("angle",0)))*(
		Vector2(-1,1) if pose.get("mirror",false) else Vector2.ONE)
	var uv := (local-rect.position)/rect.size
	if uv.x < 0 or uv.x >= 1 or uv.y < 0: return false
	if uv.y >= float(pose.get("visible",1.0))-float(pose.get("curve",0.0))*pow(2*uv.x-1,2): return false
	var close := float(pose.get("close",0.0))
	if close > 0:
		# Reuse source-pixel rounding as well as deformation at moving tooth edges.
		return not preload("res://scripts/ayce_mouth.gd").trace(local,local,rect,pose.texture,false,
			pose.get("visible",1.0),pose.get("curve",0.0),close).is_empty()
	return sample(pose.texture,uv).a >= .5

static func outline(texture: Texture2D) -> Array:
	if not outlines.has(texture):
		var mask := BitMap.new()
		mask.create_from_image_alpha(pixels(texture),.25)
		outlines[texture] = mask.opaque_to_polygons(Rect2i(Vector2i.ZERO,mask.get_size()),0.0)
	return outlines[texture]

static func polygon_bounds(pose: Dictionary, layer: Dictionary) -> Rect2:
	# Native polygon intersection cheaply rejects transparent overlapping rectangles.
	# Narrow phase below still handles holes, water clipping and exact alpha thresholds.
	var result := Rect2()
	var head_rect: Rect2 = pose.rect
	var center := head_rect.get_center()
	var flip := Vector2(-1,1) if pose.get("mirror",false) else Vector2.ONE
	for head_outline: PackedVector2Array in outline(pose.texture):
		var head := PackedVector2Array()
		for point in head_outline:
			var local: Vector2 = (point/pose.texture.get_size()-Vector2(.5,.5))*head_rect.size*flip
			head.append(center+local.rotated(float(pose.get("angle",0))))
		for suit_outline: PackedVector2Array in outline(layer.texture):
			var suit := PackedVector2Array()
			var source: Rect2 = layer.get("source",Rect2(0,0,1,1))
			for point in suit_outline:
				suit.append(layer.transform*((point/layer.texture.get_size()-source.position)/source.size))
			for overlap: PackedVector2Array in Geometry2D.intersect_polygons(head,suit):
				for point in overlap:
					if result == Rect2(): result = Rect2(point,Vector2(.001,.001))
					else: result = result.expand(point)
	return result.grow(1) if result.has_area() else result

static func overlaps(pose: Dictionary, suit_layers: Array) -> bool:
	if pose.is_empty(): return false
	var head_rect: Rect2 = pose.rect
	var center := head_rect.get_center()
	var angle: float = pose.get("angle",0.0)
	var head_bounds := Rect2(center,Vector2.ZERO)
	for corner in [head_rect.position,head_rect.end,Vector2(head_rect.position.x,head_rect.end.y),
		Vector2(head_rect.end.x,head_rect.position.y)]:
		head_bounds = head_bounds.expand(center+(corner-center).rotated(angle))
	for layer: Dictionary in suit_layers:
		var transform: Transform2D = layer.transform
		if absf(transform.determinant()) < .000001: continue
		var bounds := Rect2(transform.origin,Vector2.ZERO)
		for corner in [Vector2.RIGHT,Vector2.DOWN,Vector2.ONE]: bounds = bounds.expand(transform*corner)
		if not bounds.intersects(head_bounds): continue
		bounds = bounds.intersection(head_bounds)
		if float(pose.get("close",0.0)) == 0:
			var overlap := polygon_bounds(pose,layer)
			if not overlap.has_area(): continue
			bounds = bounds.intersection(overlap)
		var inverse := transform.affine_inverse()
		for y in range(floori(bounds.position.y),ceili(bounds.end.y)):
			for x in range(floori(bounds.position.x),ceili(bounds.end.x)):
				var point := Vector2(x+.5,y+.5)
				var uv := inverse*point
				if uv.x < 0 or uv.y < 0 or uv.x >= 1 or uv.y >= 1: continue
				if layer_alpha(layer,uv) >= .3 and head_solid(point,pose): return true
	return false

static func inside_mouth(point: Vector2, pose: Dictionary) -> bool:
	# The open cavity is transparent. Admit the rider's torso between the lips,
	# independently of whether this attack currently accepts a scoring shot.
	if not pose.get("mouth",false): return false
	var rect: Rect2 = pose.rect
	var local := (point-rect.position)/rect.size*Mouth.SOURCE_SIZE
	var u := local.x/Mouth.SOURCE_SIZE.x
	var waterline := float(pose.get("visible",1.0))-float(pose.get("curve",0.0))*pow(2*u-1,2)
	return (local.x >= Mouth.PORTAL_X and local.x <= Mouth.INTERIOR_X
		and local.y > Mouth.PORTAL_TOP and local.y < Mouth.PORTAL_BOTTOM
		and local.y < waterline*Mouth.SOURCE_SIZE.y)

static func touches(host: Node2D, view: Node3D) -> bool:
	if not is_instance_valid(view) or not view.configured or not view.suit.visible: return false
	var pose: Dictionary = host.flush.ride.ayce.drawn_head
	var torso: Vector2 = view.camera.unproject_position(view.suit.to_global(Vector3(0,.55,0)))
	return inside_mouth(torso,pose) or overlaps(pose,layers(host,view))
