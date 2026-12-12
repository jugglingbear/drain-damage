extends RefCounted
## One City-only voice per live hose encounter.
const REV := preload("res://assets/audio/sfx/hose-beast-rev-v1/burnout.wav")
const Hose = preload("res://scripts/residential_monster.gd")
var voice: AudioStreamPlayer
var burning: Hose

func observe(host: Node, actors: Array) -> void:
	for actor in actors:
		if actor is Hose and actor.species == Hose.HOSE and actor.active and not actor.dead and actor.state == "brace":
			if actor != burning:
				stop()
				burning = actor
				if not AudioServer.is_bus_mute(0):
					if not is_instance_valid(voice):
						voice = AudioStreamPlayer.new()
						voice.stream = REV
						host.add_child(voice)
					voice.play(actor.age)
			return
	stop()

func set_paused(value: bool) -> void:
	if is_instance_valid(voice):
		# Consume a muted burnout even while paused; unmute waits for a new brace.
		if AudioServer.is_bus_mute(0): voice.stop()
		voice.stream_paused = value

func stop() -> void:
	burning = null
	if is_instance_valid(voice):
		voice.stop()
		voice.stream_paused = false

func dispose() -> void:
	stop()
	if is_instance_valid(voice): voice.queue_free()
	voice = null
