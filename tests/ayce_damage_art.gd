extends SceneTree

const Damage = preload("res://scripts/ayce_damage_art.gd")
const Boss = preload("res://scripts/ride_ayce.gd")
const Originals = preload("res://scripts/ride_ayce_view.gd")

func _initialize() -> void:
	var boss := Boss.new()
	var originals := {"open":Originals.HEAD,"closed":Originals.CLOSED,"pursed":Originals.PURSED,"nose":Originals.NOSE}
	var expected := ["","light","light","light","light","light","light",
		"middle","middle","middle","critical","critical","critical"]
	var errors := []
	boss.begin(20)
	boss.mouth_open = true
	for hits in expected.size():
		var level := Damage.stage(boss)
		if level != expected[hits]: errors.append("Wrong stage at hit %d" % hits)
		for pose in originals:
			var art := Damage.paint(level,pose,originals[pose])
			if art.get_size() != originals[pose].get_size(): errors.append("Registration size " + pose)
			if level.is_empty():
				if art != originals[pose]: errors.append("Full health " + pose)
			elif not art.resource_path.ends_with("/%s/%s.png" % [level,pose]):
				errors.append("Wrong artwork " + pose)
		if hits < boss.max_hits:
			if not boss.record_shot(hits+1) or boss.record_shot(hits+1): errors.append("Release count")
	if Damage.stage(Boss.new()) != "": errors.append("Fresh encounter retained damage")
	print(JSON.stringify({"health_states":expected.size(),"failures":errors}))
	quit(0 if errors.is_empty() else 1)
