extends RefCounted
## A finite sheet of water. Its leading and trailing edges travel at the same speed.
const DRY := 1.5
const DRIP := 1.2
const POUR := 1.1
const FALL := 0.36
const WIDTH := 32.0

var id: String
var mount: String
var outlet: Vector2
var floor_y: float
var tip_y: float
var top_y: float
var age := 0.0
var state := "dry"

func _init(spec: Dictionary, lane: float) -> void:
	id = spec.id
	mount = spec.get("mount","")
	outlet = Vector2(spec.outlet[0],spec.outlet[1])
	floor_y = lane
	reset()

func reset() -> void:
	state = "dry"
	age = 0
	tip_y = outlet.y
	top_y = outlet.y

func step(delta: float, camera_left: float) -> void:
	if delta <= 0: return
	if outlet.x+WIDTH*0.5 <= camera_left or outlet.x-WIDTH*0.5 >= camera_left+960:
		reset()
		return
	age += delta
	match state:
		"dry":
			if age >= DRY:
				state = "drip"
				age -= DRY
		"drip":
			if age >= DRIP:
				state = "pour"
				age -= DRIP
		"pour":
			if age >= POUR:
				state = "drain"
				age -= POUR
		"drain":
			if age >= FALL: reset()
	# Use the same logical pixel boundary for the texture and the damage rectangle.
	if state == "pour": tip_y = roundf(lerpf(outlet.y,floor_y,minf(1,age/FALL)))
	if state == "drain":
		tip_y = floor_y
		top_y = roundf(lerpf(outlet.y,floor_y,age/FALL))

func hurts(hero: Rect2) -> bool:
	return tip_y > top_y and Rect2(outlet.x-WIDTH*0.5,top_y,WIDTH,tip_y-top_y).intersects(hero)
