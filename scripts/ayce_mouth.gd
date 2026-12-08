extends RefCounted
## The centerline must enter the opening before touching any opaque face artwork.
const HEAD = preload("res://assets/world/ride-boss-entrance/head.png")
const SOURCE_SIZE := Vector2(1312,1199)
const PORTAL_X := 300.0
const PORTAL_TOP := 590.0
const PORTAL_BOTTOM := 850.0
const INTERIOR_X := 650.0
static var masks := {}

static func entry(start: Vector2, end: Vector2, head: Rect2) -> Dictionary:
	var hit := trace(start,end,head)
	return hit if hit.has("entry") else {}

# Use the same first contact for scoring and drawing. A solid miss still absorbs the stream.
static func trace(start: Vector2, end: Vector2, head: Rect2, texture: Texture2D = HEAD,
		allow_entry := true, visible := 1.0, curve := 0.0, close := 0.0) -> Dictionary:
	if head.size.x <= 0 or head.size.y <= 0: return {}
	if not masks.has(texture):
		var image := texture.get_image()
		if image.is_compressed(): image.decompress()
		image.convert(Image.FORMAT_RGBA8)
		masks[texture] = image.get_data()
	var pixels: PackedByteArray = masks[texture]
	var a := (start-head.position)/head.size*SOURCE_SIZE
	var b := (end-head.position)/head.size*SOURCE_SIZE
	var ray := b-a
	var count := maxi(1,ceili(ray.length()))
	var result := {}
	for i in range(count+1):
		var t := float(i)/count
		var point := a+ray*t
		if point.x < 0 or point.x >= SOURCE_SIZE.x or point.y < 0: continue
		var u := point.x/SOURCE_SIZE.x
		if point.y >= SOURCE_SIZE.y*(visible-curve*pow(2*u-1,2)): continue
		if close > 0:
			# Invert the same piecewise jaw deformation used by the bite mesh.
			var v := point.y/SOURCE_SIZE.y
			var shift := .30*close*(1-smoothstep(.35,.79,u))
			if v > .42:
				point.y = SOURCE_SIZE.y*(v+shift if v >= .78-shift else .42+(v-.42)*.36/(.36-shift))
		if point.y >= SOURCE_SIZE.y: continue
		var solid := pixels[(int(point.y)*int(SOURCE_SIZE.x)+int(point.x))*4+3] >= 128
		var here := start.lerp(end,t)
		if result.is_empty():
			if solid: return {"stop":here}
			if not allow_entry or ray.x <= 0 or point.x < PORTAL_X or point.x > 470: continue
			if point.y <= PORTAL_TOP or point.y >= PORTAL_BOTTOM: continue
			result.entry = here
		# Once admitted, let the ray run into the dark throat, never out through the cheek.
		var depth := clampf((point.x-PORTAL_X)/(INTERIOR_X-PORTAL_X),0,1)
		result.stop = here
		if point.x >= INTERIOR_X or point.y < lerpf(PORTAL_TOP,660,depth) or point.y > lerpf(PORTAL_BOTTOM,790,depth):
			break
	return result
