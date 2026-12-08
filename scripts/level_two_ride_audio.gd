extends RefCounted
## Bounded ride voices keep fatal falls separate from current, contacts and mechanisms.
const BFP_CHARGE := "res://assets/audio/sfx/bfp-charge-v2/charge-hold.wav"
const BFP_CHARGE_GAIN := -5.0
const BFP_CUES := {
	"ray": ["res://assets/audio/sfx/bfp-discharge-v1/ray.wav", -8.0, true],
	"poop": ["res://assets/audio/sfx/bfp-discharge-v1/poop.wav", -5.0, true],
	"fart": ["res://assets/audio/sfx/bfp-discharge-v1/fart.wav", -5.0, false],
}
var voices: Dictionary = {}
var cues: Dictionary = {}
var frozen := false
var cooldown := 0.0
var starts: Dictionary = {}
var bfp_active := false
var ayce_dead := false
var sushi_index := 0
var sushi_fade: Tween
var audio_host: Node
var sushi_variants: Array = []
var capture_markers: Dictionary = {}
var finale_begun := false

func attach(host: Node, definitions: Array) -> void:
	audio_host = host
	for id in ["current", "contact", "mechanism", "fatal", "fracture", "fidget", "howl", "transformation", "barrage_spit", "barrage_impact", "bfp_ray", "bfp_poop", "bfp_charge"]:
		var voice := AudioStreamPlayer.new()
		host.add_child(voice)
		voices[id] = voice
	var ayce_voice := AudioStreamPlayer.new()
	host.add_child(ayce_voice)
	voices.ayce = ayce_voice
	var action_voice := AudioStreamPlayer.new()
	host.add_child(action_voice)
	voices.ayce_action = action_voice
	var sushi_voice := AudioStreamPlayer.new()
	host.add_child(sushi_voice)
	voices.ayce_sushi = sushi_voice
	var crunch_voice := AudioStreamPlayer.new()
	host.add_child(crunch_voice)
	voices.ayce_crunch = crunch_voice
	var suction_voice := AudioStreamPlayer.new()
	host.add_child(suction_voice)
	voices.ayce_suction = suction_voice
	var ayce_data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/ayce-audio.json"))
	cues.finale = {"stream":load("res://" + str(ayce_data.finale.path)), "gain":float(ayce_data.finale.gain_db)}
	for event in ["spit", "impact", "heavy"]:
		var definition: Dictionary = ayce_data.barrage[event]
		var stream: AudioStreamWAV = load("res://" + str(definition.path)).duplicate()
		stream.loop_mode = AudioStreamWAV.LOOP_DISABLED
		cues["barrage_" + event] = {"stream":stream, "gain":float(definition.gain_db)}
	for event in ["panic", "clamp", "swallow"]:
		var definition: Dictionary = ayce_data.capture[event]
		var stream: AudioStreamWAV = load("res://" + str(definition.path)).duplicate()
		stream.loop_mode = AudioStreamWAV.LOOP_DISABLED
		cues["capture_" + event] = {"stream":stream, "gain":float(definition.gain_db)}
	var suction: AudioStreamWAV = load("res://" + str(ayce_data.suction.path)).duplicate()
	suction.loop_mode = AudioStreamWAV.LOOP_DISABLED
	cues.ayce_suction = {"stream":suction, "gain":float(ayce_data.suction.gain_db)}
	var crunch: AudioStreamWAV = load("res://" + str(ayce_data.crunch.path)).duplicate()
	crunch.loop_mode = AudioStreamWAV.LOOP_DISABLED
	cues.ayce_crunch = {"stream":crunch, "gain":float(ayce_data.crunch.gain_db)}
	for variant in ayce_data.sushi.variants:
		var stream: AudioStreamWAV = load("res://" + str(variant.path)).duplicate()
		stream.loop_mode = AudioStreamWAV.LOOP_DISABLED
		sushi_variants.append({"stream":stream, "gain":float(variant.gain_db)})
	for event in ["hit", "death"]:
		var definition: Dictionary = ayce_data.cues[event]
		var stream: AudioStreamWAV = load("res://" + str(definition.path)).duplicate()
		stream.loop_mode = AudioStreamWAV.LOOP_DISABLED
		cues["ayce_" + event] = {"stream":stream, "gain":float(definition.gain_db)}
	for attack in ayce_data.attacks:
		var definition: Dictionary = ayce_data.attacks[attack]
		var stream: AudioStreamWAV = load("res://" + str(definition.path)).duplicate()
		stream.loop_mode = AudioStreamWAV.LOOP_DISABLED
		cues["ayce_attack_" + attack] = {"stream":stream, "gain":float(definition.gain_db)}
	for cue: Dictionary in definitions:
		var stream: AudioStreamWAV = load("res://"+str(cue.path)).duplicate()
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD if cue.loop else AudioStreamWAV.LOOP_DISABLED
		stream.loop_end = roundi(stream.get_length()*stream.mix_rate)
		cues[cue.event] = {"stream":stream,"gain":float(cue.gain_db)}
	cues["board_super_fart"] = {"stream":load("res://assets/audio/sfx/board-super-fart-v1/huge-fart.wav"),"gain":-5.0}
	cues["boss_howl"] = {"stream":load("res://assets/audio/sfx/ride-boss-entrance/boss-howl.wav"),"gain":4.0}
	cues.transformation = {
		"stream":load("res://assets/audio/sfx/shartplate-transform-v1/transformation.wav"),"gain":0.0
	}
	for id in BFP_CUES:
		var definition: Array = BFP_CUES[id]
		var stream: AudioStreamWAV = load(definition[0]).duplicate()
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD if definition[2] else AudioStreamWAV.LOOP_DISABLED
		stream.loop_begin = 0
		stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
		cues["bfp_" + id] = {"stream":stream, "gain":definition[1]}
	var charge: AudioStreamWAV = load(BFP_CHARGE).duplicate()
	charge.loop_mode = AudioStreamWAV.LOOP_FORWARD
	charge.loop_begin = 2 * charge.mix_rate
	charge.loop_end = 3 * charge.mix_rate
	cues.bfp_charge = {"stream":charge, "gain":BFP_CHARGE_GAIN}

func advance_finale(_host: Node, previous: float, elapsed: float) -> void:
	if frozen: return
	if previous < 0 and not finale_begun:
		stop()
		finale_begun = true
		ayce_dead = true
		if elapsed < 15.0 and not AudioServer.is_bus_mute(0):
			var voice: AudioStreamPlayer = voices.transformation
			voice.stream = cues.finale.stream
			voice.volume_db = cues.finale.gain
			voice.play(maxf(0, elapsed))
			starts.finale = int(starts.get("finale", 0)) + 1
	if elapsed >= 15.0 or AudioServer.is_bus_mute(0):
		voices.transformation.stop()

func advance_capture(_host: Node, previous: float, elapsed: float) -> void:
	if frozen: return
	if previous < 0 and not capture_markers.has("begun"):
		stop()
		capture_markers["begun"] = true
	if elapsed >= 2.6:
		for channel in ["fatal", "ayce_crunch", "ayce_action"]: voices[channel].stop()
		capture_markers["finished"] = true
		return
	if capture_markers.has("finished"): return
	if elapsed >= 1.15: voices.fatal.stop()
	if AudioServer.is_bus_mute(0):
		for voice: AudioStreamPlayer in voices.values(): voice.stop()
	# Seek into a crossed marker rather than playing late cues in a burst after a slow frame.
	for marker in [["panic", 0.0, 1.15, "fatal"], ["clamp", 1.15, 1.75, "ayce_crunch"],
			["swallow", 1.75, 2.6, "ayce_action"]]:
		var event: String = marker[0]
		if elapsed < marker[1] or capture_markers.has(event): continue
		capture_markers[event] = true
		if elapsed >= marker[2] or AudioServer.is_bus_mute(0): continue
		var cue: Dictionary = cues["capture_" + event]
		var offset: float = elapsed - float(marker[1])
		if offset >= cue.stream.get_length(): continue
		var voice: AudioStreamPlayer = voices[marker[3]]
		voice.stream = cue.stream
		voice.volume_db = cue.gain
		voice.stream_paused = false
		voice.play(offset)
		starts["capture_" + event] = int(starts.get("capture_" + event, 0)) + 1

func play_barrage_spit() -> void:
	_play_barrage("spit", "barrage_spit")

func play_barrage_impact(heavy: bool) -> void:
	_play_barrage("heavy" if heavy else "impact", "barrage_impact")

func _play_barrage(event: String, channel: String) -> void:
	if frozen or ayce_dead or AudioServer.is_bus_mute(0): return
	var voice: AudioStreamPlayer = voices[channel]
	# One host call per column; an accidental duplicate cannot restart an active cue.
	if voice.playing: return
	var key := "barrage_" + event
	voice.stream = cues[key].stream
	voice.volume_db = cues[key].gain
	voice.stream_paused = false
	voice.play()
	starts[key] = int(starts.get(key, 0)) + 1

func play_ayce_crunch() -> void:
	if frozen or ayce_dead or AudioServer.is_bus_mute(0): return
	if voices.ayce_crunch.playing: return
	voices.ayce_crunch.stream = cues.ayce_crunch.stream
	voices.ayce_crunch.volume_db = cues.ayce_crunch.gain
	voices.ayce_crunch.play()
	starts["ayce_crunch"] = int(starts.get("ayce_crunch", 0)) + 1

func play_ayce_attack(attack: String) -> void:
	if attack == "sushi-buffet": return
	if frozen or ayce_dead or AudioServer.is_bus_mute(0): return
	if attack == "industrial-inhalation":
		if voices.ayce_suction.playing: return
		voices.ayce_suction.stream = cues.ayce_suction.stream
		voices.ayce_suction.volume_db = cues.ayce_suction.gain
		voices.ayce_suction.stream_paused = false
		voices.ayce_suction.play()
		starts["ayce_suction"] = int(starts.get("ayce_suction", 0)) + 1
	var event := "ayce_attack_" + attack
	if not cues.has(event) or voices.ayce.playing or voices.ayce_action.playing: return
	voices.ayce_action.stream = cues[event].stream
	voices.ayce_action.volume_db = cues[event].gain
	voices.ayce_action.play()
	starts[event] = int(starts.get(event, 0)) + 1

func stop_ayce_suction() -> void:
	if not voices.has("ayce_suction"): return
	voices.ayce_suction.stop()
	voices.ayce_suction.stream_paused = false

func _clear_sushi_fade() -> void:
	if sushi_fade != null and sushi_fade.is_valid(): sushi_fade.kill()
	sushi_fade = null

func play_ayce_sushi_volley() -> void:
	if frozen or ayce_dead or AudioServer.is_bus_mute(0) or voices.ayce.playing: return
	_clear_sushi_fade()
	voices.ayce_action.stop()
	var cue: Dictionary = sushi_variants[sushi_index]
	sushi_index = (sushi_index + 1) % sushi_variants.size()
	voices.ayce_sushi.stop()
	voices.ayce_sushi.stream = cue.stream
	voices.ayce_sushi.volume_db = cue.gain
	voices.ayce_sushi.stream_paused = false
	voices.ayce_sushi.play()
	starts["ayce_sushi"] = int(starts.get("ayce_sushi", 0)) + 1

func stop_ayce_sushi() -> void:
	if not voices.ayce_sushi.playing: return
	if sushi_fade != null and sushi_fade.is_valid(): return
	sushi_fade = audio_host.create_tween()
	sushi_fade.tween_property(voices.ayce_sushi, "volume_db", -60.0, 0.06)
	sushi_fade.tween_callback(_finish_sushi_fade)
	if frozen: sushi_fade.pause()

func _finish_sushi_fade() -> void:
	voices.ayce_sushi.stop()
	sushi_fade = null

func play_ayce_hit(lethal: bool) -> void:
	if ayce_dead: return
	# Consume lethal events even when muted so unmute cannot replay a defeated boss.
	if lethal:
		ayce_dead = true
		voices.barrage_spit.stop()
		voices.barrage_impact.stop()
		stop_ayce_suction()
		voices.ayce_crunch.stop()
		voices.ayce.stop()
		_clear_sushi_fade()
		voices.ayce_sushi.stop()
	if frozen or AudioServer.is_bus_mute(0): return
	voices.ayce_action.stop()
	stop_ayce_sushi()
	# A continuous beam cannot restart the short hit voice every damage tick.
	if not lethal and voices.ayce.playing: return
	var event := "ayce_death" if lethal else "ayce_hit"
	voices.ayce.stream = cues[event].stream
	voices.ayce.volume_db = cues[event].gain
	voices.ayce.play()
	starts[event] = int(starts.get(event, 0)) + 1

func bfp_charge_start() -> void:
	if frozen or bfp_active or AudioServer.is_bus_mute(0): return
	if voices.bfp_charge.playing: return
	voices.bfp_charge.stream = cues.bfp_charge.stream
	voices.bfp_charge.volume_db = cues.bfp_charge.gain
	voices.bfp_charge.stream_paused = false
	voices.bfp_charge.play()
	starts["bfp_charge"] = int(starts.get("bfp_charge", 0)) + 1

func bfp_charge_stop() -> void:
	if not voices.has("bfp_charge"): return
	voices.bfp_charge.stop()
	voices.bfp_charge.stream_paused = false

func bfp_release(charged: bool) -> void:
	if frozen or AudioServer.is_bus_mute(0): return
	if charged and bfp_active: return
	bfp_stop()
	bfp_active = charged
	for id in (["ray", "poop"] if charged else ["fart"]):
		var event: String = "bfp_" + id
		var voice: AudioStreamPlayer = voices.bfp_ray if id == "ray" else voices.bfp_poop
		voice.stream = cues[event].stream
		voice.volume_db = cues[event].gain
		voice.play()
		starts[event] = int(starts.get(event, 0)) + 1

func bfp_stop() -> void:
	bfp_charge_stop()
	bfp_active = false
	for channel in ["bfp_ray", "bfp_poop"]:
		if not voices.has(channel): continue
		voices[channel].stop()
		voices[channel].stream_paused = false

func finish_transformation() -> void:
	# Bound the audio tail to the same clock as the title, even after a slow frame.
	if voices.has("transformation"): voices.transformation.stop()

func play_boss_howl() -> void:
	stop()
	if AudioServer.is_bus_mute(0): return
	voices.howl.stream = cues.boss_howl.stream
	voices.howl.volume_db = cues.boss_howl.gain
	voices.howl.play()
	starts["boss_howl"] = int(starts.get("boss_howl",0))+1

func advance_entrance(paused: bool) -> void:
	var changed := frozen != paused
	frozen = paused
	if changed and sushi_fade != null and sushi_fade.is_valid():
		if paused: sushi_fade.pause()
		else: sushi_fade.play()
	for voice: AudioStreamPlayer in voices.values():
		voice.stream_paused = paused
		if AudioServer.is_bus_mute(0): voice.stop()
	if AudioServer.is_bus_mute(0):
		_clear_sushi_fade()
		bfp_stop()

func play(event: String) -> void:
	if frozen or AudioServer.is_bus_mute(0) or not cues.has(event): return
	var channel := "fidget" if event in ["board_fart","board_super_fart"] else "fracture" if event == "track_smash" else "fatal" if event == "fall_panic" else "current" if event == "current_loop" else "mechanism" if event == "hinge_move" else "contact"
	if event == "transformation": channel = "transformation"
	if event == "board_fart" and voices.fidget.playing and voices.fidget.stream == cues.board_super_fart.stream: return
	if channel == "contact" and cooldown > 0: return
	if channel == "mechanism" and voices[channel].playing: return
	var voice: AudioStreamPlayer = voices[channel]
	voice.stream = cues[event].stream
	voice.volume_db = cues[event].gain
	voice.play()
	starts[event] = int(starts.get(event,0))+1
	if channel == "contact": cooldown = 0.12

func advance(delta: float, paused: bool, active: bool, falling := false) -> void:
	frozen = paused
	for voice: AudioStreamPlayer in voices.values(): voice.stream_paused = paused
	if AudioServer.is_bus_mute(0) or (not active and not falling):
		bfp_stop()
		for voice: AudioStreamPlayer in voices.values(): voice.stop()
		return
	if falling:
		voices.barrage_spit.stop()
		voices.barrage_impact.stop()
		stop_ayce_suction()
		bfp_stop()
		for channel in ["current","contact","mechanism","fracture","fidget"]: voices[channel].stop()
		return
	voices.fatal.stop()
	if paused: return
	cooldown = maxf(0,cooldown-delta)
	if not voices.current.playing: play("current_loop")

func stop_mechanism() -> void:
	voices.mechanism.stop()
	voices.mechanism.stream_paused = false

func stop() -> void:
	finale_begun = false
	capture_markers.clear()
	_clear_sushi_fade()
	sushi_index = 0
	ayce_dead = false
	bfp_stop()
	for voice: AudioStreamPlayer in voices.values():
		voice.stop()
		voice.stream_paused = false
	frozen = false
	cooldown = 0

func dispose() -> void:
	stop()
	for voice: AudioStreamPlayer in voices.values(): voice.stream = null
	cues.clear()
	sushi_variants.clear()
