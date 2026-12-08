extends RefCounted
## Only the paint changes. Contact and beam traces keep the registered original masks.
const VARIANTS := {
	"light": {
		"open": preload("res://assets/world/ride-ayce/damage/light/open.png"),
		"pursed": preload("res://assets/world/ride-ayce/damage/light/pursed.png"),
		"closed": preload("res://assets/world/ride-ayce/damage/light/closed.png"),
		"nose": preload("res://assets/world/ride-ayce/damage/light/nose.png"),
	},
	"middle": {
		"open": preload("res://assets/world/ride-ayce/damage/middle/open.png"),
		"pursed": preload("res://assets/world/ride-ayce/damage/middle/pursed.png"),
		"closed": preload("res://assets/world/ride-ayce/damage/middle/closed.png"),
		"nose": preload("res://assets/world/ride-ayce/damage/middle/nose.png"),
	},
	"critical": {
		"open": preload("res://assets/world/ride-ayce/damage/critical/open.png"),
		"pursed": preload("res://assets/world/ride-ayce/damage/critical/pursed.png"),
		"closed": preload("res://assets/world/ride-ayce/damage/critical/closed.png"),
		"nose": preload("res://assets/world/ride-ayce/damage/critical/nose.png"),
	},
}

static func stage(boss: RefCounted) -> String:
	if boss.hits == 0: return ""
	var remaining: int = boss.max_hits-boss.hits
	if remaining <= 2: return "critical"
	if remaining <= 5: return "middle"
	return "light"

static func paint(level: String, pose: String, original: Texture2D) -> Texture2D:
	return original if level.is_empty() else VARIANTS[level][pose]
