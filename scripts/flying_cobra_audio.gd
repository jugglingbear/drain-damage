extends RefCounted
## One rotor for the street. Each Cobra owns only its current committed warning.
const Cobra = preload("res://scripts/flying_cobra.gd")
const ROTOR := preload("res://assets/audio/sfx/flying-cobra-flight-v1/rotor.wav")
const HISS := preload("res://assets/audio/sfx/flying-cobra-flight-v1/hiss.wav")
const SPIT := preload("res://assets/audio/sfx/flying-cobra-spit-v1/spit.wav")
const ROTOR_DB := -3.0
const DUCK_DB := 9.0

var rotor: AudioStreamPlayer
var voices := {}
var warnings := {}
var spits := {}
var releases := {}

func _player(host: Node, sound: AudioStream) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = sound
	host.add_child(player)
	return player

func _silence(id: String) -> void:
	if voices.has(id):
		voices[id].stop()
		voices[id].stream_paused = false

func observe(host: Node, actors: Array, camera_left: float) -> void:
	var screen := Rect2(camera_left,0,960,540)
	var muted := AudioServer.is_bus_mute(0)
	var audible := false
	var duck := 0.0
	var count := 0
	for actor in actors:
		if not actor is Cobra: continue
		var visible: bool = actor.active and not actor.dead and not actor.suspended and screen.intersects(actor.footprint_rect())
		audible = audible or visible
		var id: String = actor.id
		# Consume each release exactly once, even while muted. A volley
		# outlasts the spacing between attackers, so do not share this voice.
		if not visible or muted or actor.locked_target == Vector2.ZERO:
			if spits.has(id): spits[id].stop()
		elif actor.state == "volley" and actor.released != releases.get(id,0):
			if not spits.has(id):
				spits[id] = _player(host,SPIT)
				spits[id].volume_db = -2
			spits[id].play()
		releases[id] = actor.released
		if actor.state == "brace" and not warnings.has(id):
			# A muted attack is consumed. Unmuting must never restart it mid-volley.
			warnings[id] = actor.clock-actor.age
			if visible and not muted:
				if not voices.has(id): voices[id] = _player(host,HISS)
				voices[id].play(actor.age)
		if not warnings.has(id): continue
		var elapsed: float = actor.clock-warnings[id]
		if not visible or muted or actor.locked_target == Vector2.ZERO:
			_silence(id)
		if actor.state not in ["brace","volley","recoil"] or elapsed >= HISS.get_length():
			_silence(id)
			warnings.erase(id)
		elif voices.has(id) and voices[id].playing:
			count += 1
			duck = maxf(duck,smoothstep(0,.045,elapsed)*smoothstep(0,.30,HISS.get_length()-elapsed))
	if not audible or muted:
		if is_instance_valid(rotor): rotor.stop()
		return
	if not is_instance_valid(rotor): rotor = _player(host,ROTOR)
	rotor.volume_db = ROTOR_DB-DUCK_DB*duck
	if not rotor.playing: rotor.play()
	# Keep even perfectly correlated overlapping hisses within the single-cue peak.
	var gain := linear_to_db(1.0/maxi(1,count))
	for id in warnings:
		if voices.has(id): voices[id].volume_db = gain

func set_paused(value: bool) -> void:
	var muted := AudioServer.is_bus_mute(0)
	if is_instance_valid(rotor):
		if muted: rotor.stop()
		rotor.stream_paused = value
	for voice in voices.values()+spits.values():
		if muted: voice.stop()
		voice.stream_paused = value

func stop() -> void:
	warnings.clear()
	releases.clear()
	for voice in spits.values():
		voice.stop()
		voice.stream_paused = false
	if is_instance_valid(rotor):
		rotor.stop()
		rotor.stream_paused = false
	for id in voices: _silence(id)

func dispose() -> void:
	stop()
	if is_instance_valid(rotor): rotor.queue_free()
	rotor = null
	for voice in voices.values()+spits.values(): voice.queue_free()
	voices.clear()
	spits.clear()
