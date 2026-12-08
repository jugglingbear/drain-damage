extends RefCounted
## Draw registered left-facing strips without replacing the host's world transform.
const Actor = preload("res://scripts/plug_ugly.gd")
const ROOT := "res://assets/bestiary/plug-ugly/"
const SCALE := 0.75
const PIVOT := Vector2(64,116)*SCALE
const CELL := Vector2(128,128)*SCALE
const JET := Vector2(192,64)*SCALE
# Both leaning burst frames meet the outlet at source (96,76). Overlap the rim by one pixel.
const BURST_NOZZLE := Vector2(96,76)*SCALE-PIVOT
const FRAMES := {"idle":2,"waddle":4,"brace":2,"burst":2,"settle":3,"death":4}
static var _textures: Dictionary = {}

static func prepare() -> bool:
	for strip: String in FRAMES.keys()+["jet"]:
		var path := ROOT+strip+".png"
		if not ResourceLoader.exists(path,"Texture2D"):
			push_error("Missing Plug Ugly strip: "+path)
			return false
		var sheet := texture(strip)
		if sheet == null:
			return false
		var size := sheet.get_size()
		if strip == "jet":
			if size.y == 64 and size.x >= 192 and int(size.x)%192 == 0:
				continue
		elif size == Vector2(128*FRAMES[strip],128):
			continue
		push_error("Invalid Plug Ugly strip dimensions: "+path+" "+str(size))
		return false
	return true

static func texture(strip: String) -> Texture2D:
	if not _textures.has(strip):
		_textures[strip] = load(ROOT+strip+".png")
	return _textures[strip]

static func frame(actor: Actor) -> int:
	match actor.state:
		"entry","waddle": return int(actor.age*8)%4
		"brace": return mini(1,int(actor.age*2/Actor.BRACE))
		"burst": return int(actor.age*12)%2
		"settle": return mini(2,int(actor.age*3/Actor.SETTLE))
		"death": return mini(3,int(actor.age*4/Actor.DEATH))
	return int(actor.age*4)%2

static func draw(canvas: Node2D, actor: Actor, offset := Vector2.ZERO) -> void:
	var feet := (actor.feet+offset).round()
	var flip := actor.facing > 0
	if actor.state == "burst":
		var jet := texture("jet")
		var index := int(actor.age*18)%maxi(1,jet.get_width()/192)
		var origin := feet+BURST_NOZZLE-Vector2(0,JET.y/2)
		if flip:
			origin.x = feet.x-BURST_NOZZLE.x-JET.x
		canvas.draw_texture_rect_region(jet,Rect2(origin,Vector2(-JET.x if flip else JET.x,JET.y)),
			Rect2(index*192,0,192,64))
	var strip := "waddle" if actor.state == "entry" else actor.state
	var tint := Color(1,0.55,0.55) if actor.hit_flash > 0 else Color.WHITE
	if actor.state == "brace" and actor.hit_flash <= 0:
		tint = Color.WHITE.lerp(Color(1.65,1.35,0.45),_pulse(actor))
	canvas.draw_texture_rect_region(texture(strip),Rect2(feet-PIVOT,Vector2(-CELL.x if flip else CELL.x,CELL.y)),
		Rect2(frame(actor)*128,0,128,128),tint)

static func _pulse(actor: Actor) -> float:
	return 0.5-0.5*cos(TAU*3.0*actor.age/Actor.BRACE)

## Draw last so a jumping hero or crossing shot cannot hide the warning.
static func draw_warning(canvas: Node2D, actor: Actor, offset := Vector2.ZERO) -> void:
	if actor.state != "brace":
		return
	var feet := (actor.feet+offset).round()
	var amber := Color("ffb31a").lerp(Color("fff194"),_pulse(actor))
	# Keep the outlined warning above the optional health bar, including during hit flashes.
	var font := ThemeDB.fallback_font
	var origin := feet+Vector2(-20,-79)
	canvas.draw_string_outline(font,origin,"!",HORIZONTAL_ALIGNMENT_CENTER,40,36,5,Color.BLACK)
	canvas.draw_string_outline(font,origin,"!",HORIZONTAL_ALIGNMENT_CENTER,40,36,1,amber)
	canvas.draw_string(font,origin,"!",HORIZONTAL_ALIGNMENT_CENTER,40,36,amber)
