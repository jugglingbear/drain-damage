extends RefCounted
## City-only replacement inside the original 200 by 56 status area.
const ROOT := "res://assets/ui/city-hud/neighborhood-watch-v1/"
var art: Dictionary = {}
var crops: Dictionary = {}

func prepare() -> void:
	if not art.is_empty(): return
	for key in ["housing","active","depleted","window"]:
		art[key] = load(ROOT+key+".png")

func ink(texture: Texture2D, region: Rect2i) -> Texture2D:
	# Atlas padding differs between costumes. Center only visible pixels and cache the crop.
	var key := [texture,region]
	if not crops.has(key):
		var image := texture.get_image()
		if image.is_compressed(): image.decompress()
		var cell := image.get_region(region)
		crops[key] = ImageTexture.create_from_image(cell.get_region(cell.get_used_rect()))
	return crops[key]

func slot(area: Rect2, index: int, count: int) -> Rect2:
	var width := area.size.x/count
	return Rect2(area.position+Vector2(width*index,0),Vector2(width,area.size.y))

func commands(game: Node2D, origin: Vector2) -> Array[Dictionary]:
	prepare()
	var vitals = game.vitals_hud
	var special = vitals.special_hud
	special.prepare()
	var output: Array[Dictionary] = [
		{"kind":"housing","texture":art.housing,"rect":Rect2(origin,Vector2(200,56))}
	]
	var id: String = game.employee.weapon_id
	var icon: Texture2D = special.textures[id]
	var tool := ink(icon,Rect2i(Vector2i.ZERO,icon.get_size()))
	output.append({"kind":"weapon","texture":tool,"weapon":id,
		"rect":vitals.fitted(tool,Rect2(origin+Vector2(16,16),Vector2(28,22)))})
	for i in 2:
		var filled: bool = i < game.specials.remaining()
		var charge: Texture2D = special.textures["charged" if filled else "depleted"]
		output.append({"kind":"charge","filled":filled,"texture":charge,
			"rect":vitals.fitted(charge,Rect2(origin+Vector2(19+14*i,43),Vector2(8,8)))})
	var maximum: int = game.employee.max_health
	for i in maximum:
		var filled: bool = i < game.health
		var signal_icon: Texture2D = art.active if filled else art.depleted
		var bounds := slot(Rect2(origin+Vector2(65,12),Vector2(108,13)),i,maximum)
		output.append({"kind":"health","filled":filled,"texture":signal_icon,"rect":vitals.fitted(signal_icon,bounds)})
	for i in game.lives:
		var bounds := slot(Rect2(origin+Vector2(57,27.5),Vector2(129,25)),i,game.lives)
		var frame: Rect2 = vitals.fitted(art.window,bounds)
		output.append({"kind":"window","texture":art.window,"rect":frame})
		var head: Dictionary = vitals.head_portrait(game,Vector2.ZERO,16)
		var portrait := ink(head.texture,Rect2i(head.source))
		var fit := Rect2(frame.position+frame.size*Vector2(36.0/176,.16),frame.size*Vector2(104.0/176,.80))
		output.append({"kind":"portrait","hero":head.hero,"texture":portrait,"rect":vitals.fitted(portrait,fit)})
	return output

func draw(game: Node2D, origin: Vector2) -> void:
	for item in commands(game,origin):
		game.draw_texture_rect(item.texture,item.rect,false)
