extends SceneTree

const Sound = preload("res://scripts/hose_burnout_audio.gd")
const Actor = preload("res://scripts/residential_monster.gd")
var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, label: String) -> void:
	if not condition: failures.append(label)

func _run() -> void:
	var host := Node.new()
	root.add_child(host)
	var sound := Sound.new()
	var actor := Actor.new({"species":Actor.HOSE,"id":"hose","arrival":{"source":[0,426],"home":[0,456],"duration":1}})
	actor.active = true
	actor.state = "brace"
	var muted := AudioServer.is_bus_mute(0)
	AudioServer.set_bus_mute(0,false)
	sound.observe(host,[actor])
	var voice := sound.voice
	check(voice.playing and is_equal_approx(voice.stream.get_length(),1.2),"selected windup starts")
	sound.set_paused(true)
	check(voice.stream_paused,"pause freezes voice")
	sound.set_paused(false)
	check(voice.playing and not voice.stream_paused,"resume")
	voice.stop()
	sound.observe(host,[actor])
	check(not voice.playing,"same brace cannot replay")
	actor.state = "idle"
	sound.observe(host,[actor])
	actor.state = "brace"
	sound.observe(host,[actor])
	check(voice.playing,"fresh brace rearms")
	actor.state = "attack"
	sound.observe(host,[actor])
	check(not voice.playing,"launch cutoff")
	actor.state = "brace"
	sound.observe(host,[actor])
	AudioServer.set_bus_mute(0,true)
	sound.set_paused(false)
	AudioServer.set_bus_mute(0,false)
	sound.observe(host,[actor])
	check(not voice.playing,"mute consumes rev")
	sound.stop()
	AudioServer.set_bus_mute(0,true)
	sound.observe(host,[actor])
	AudioServer.set_bus_mute(0,false)
	sound.observe(host,[actor])
	check(not voice.playing,"muted onset stays consumed")
	sound.stop()
	sound.observe(host,[actor])
	actor.set_suspended(true)
	sound.observe(host,[actor])
	check(not voice.playing,"offscreen cancellation")
	actor.set_suspended(false)
	actor.active = true
	actor.state = "brace"
	sound.observe(host,[actor])
	check(voice.playing,"fresh burnout after returning onscreen")
	check(actor.take_hit(144),"lethal hit during burnout")
	sound.observe(host,[actor])
	check(not voice.playing,"lethal hit cuts rev")
	sound.stop()
	check(sound.burning == null and not voice.playing,"reset clears voice and gate")
	sound.dispose()
	host.queue_free()
	await process_frame
	await process_frame
	AudioServer.set_bus_mute(0,muted)
	print("Hose burnout audio failures: ",failures)
	quit(0 if failures.is_empty() else 1)
