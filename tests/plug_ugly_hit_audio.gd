extends SceneTree
const Street = preload("res://scripts/residential_street.gd")
const Actor = preload("res://scripts/plug_ugly.gd")
var failures: Array[String] = []

func _initialize() -> void: call_deferred("run")

func check(condition: bool, message: String) -> void:
	if not condition: failures.append(message)

func run() -> void:
	var host := Node.new()
	root.add_child(host)
	var street := Street.new()
	var actor := Actor.new({"id":"first","seed":42,"entry":{"pos":Vector2.ZERO,"home":Vector2.RIGHT}})
	var muted := AudioServer.is_bus_mute(0)
	AudioServer.set_bus_mute(0,false)
	street._metal_hit(host,actor)
	var voice := street.metal_voice
	check(voice.playing and voice.max_polyphony == 3 and voice.volume_db == -7,"bounded metal hit")
	check(voice.stream.loop_mode == AudioStreamWAV.LOOP_DISABLED,"one shot")
	street.set_audio_paused(true)
	check(voice.stream_paused,"pause")
	street.set_audio_paused(false)
	check(not voice.stream_paused and voice.playing,"resume")
	voice.stop()
	street.active_seconds = .06
	street._metal_hit(host,actor)
	check(not voice.playing,"duplicate suppression")
	actor.id = "second"
	street._metal_hit(host,actor)
	check(voice.playing,"independent hydrant")
	AudioServer.set_bus_mute(0,true)
	street.set_audio_paused(false)
	check(not voice.playing,"mute stops ongoing ring")
	street.active_seconds = .15
	street._metal_hit(host,actor)
	AudioServer.set_bus_mute(0,false)
	street._metal_hit(host,actor)
	check(not voice.playing,"no replay after mute")
	street.active_seconds = .23
	street._metal_hit(host,actor)
	check(voice.playing,"rapid cadence")
	street.stop_audio()
	check(not voice.playing and street.next_hit.is_empty(),"reset")
	street.dispose_audio()
	await process_frame
	check(not is_instance_valid(voice),"dispose")
	AudioServer.set_bus_mute(0,muted)
	host.queue_free()
	await create_timer(0.5).timeout
	print(JSON.stringify({"failures":failures}))
	quit(0 if failures.is_empty() else 1)
