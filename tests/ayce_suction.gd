extends SceneTree
const Entrance = preload("res://scripts/ride_boss_entrance.gd")
class Ride extends RefCounted:
	const TRACK_MIN := Vector2(180,260)
	const TRACK_MAX := Vector2(650,400)
	var x_speed := 340.0
	var bank_speed := 297.5
	var scroll_speed := 560.0
	var clock := 0.0
	var encounter_scroll := 0.0
	var position := Vector2(600,330)
	var ayce := {"attack":"industrial-inhalation","phase":"active"}
	var audio := RefCounted.new()
	func sync_hero(_host: Node2D) -> void: pass
class Host extends Node2D:
	var paused := false
	var life_state := "alive"
	var grounded := true
var failures := []
func check(ok: bool, message: String) -> void:
	if not ok: failures.append(message)
func _initialize() -> void:
	for hz in [30,60,120,144]:
		var ride := Ride.new()
		var host := Host.new()
		var suit := Entrance.new()
		suit.phase = "ready"
		suit.hover_intent = Vector2.LEFT
		for frame in hz: suit.tick(ride,host,1.0/hz,Vector2.LEFT,false,false)
		check(absf(ride.position.x+suit.flight_offset.x-430) < .01,"Backward speed was not170px/s: "+str([hz,ride.position.x+suit.flight_offset.x]))
		for frame in hz*3: suit.tick(ride,host,1.0/hz,Vector2.LEFT,false,false)
		check(ride.position.x+suit.flight_offset.x == 180,"Rear boundary retained half-step drift")
		for frame in hz: suit.tick(ride,host,1.0/hz,Vector2.LEFT,false,false)
		check(ride.position.x+suit.flight_offset.x == 180,"Rear boundary did not remain stable")
		host.free()
	print(JSON.stringify({"frequencies":[30,60,120,144],"failures":failures}))
	quit(0 if failures.is_empty() else 1)
