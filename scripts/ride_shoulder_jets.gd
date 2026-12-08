extends Node3D
## Two fixed shoulder nozzles and a reusable pool of exhaust puffs in rider-local space.
const ART := "res://assets/world/ride-boss-entrance/shoulder-jets/"
const CONTACT := Vector2(128,224)
const PIXEL := .005
const PUFF_COUNT := 6
const LIFETIME := .74
const SOCKETS := {
	"tony": {"normal":[Vector2(100,101),Vector2(150,102)], "easy":[Vector2(98,108),Vector2(161,109)],
		"hard":[Vector2(98,121),Vector2(158,120)]},
	"sean": {"normal":[Vector2(98,131),Vector2(153,132)], "easy":[Vector2(78,115),Vector2(143,113)],
		"hard":[Vector2(100,127),Vector2(153,124)]}
}
var sockets: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var pods: Array[Sprite3D] = []
var exhaust: Array[Sprite3D] = []

func configure() -> void:
	visible = false
	var pod_texture: Texture2D = load(ART+"pauldron-fitted.png")
	var gas_texture: Texture2D = load(ART+"gas.png")
	for side in 2:
		var pod := sprite(pod_texture)
		pod.flip_h = side == 1
		pod.render_priority = 3
		pods.append(pod)
		for i in PUFF_COUNT:
			var puff := sprite(gas_texture)
			# Draw the translucent gas after the water surface and before its nozzle.
			puff.render_priority = 2
			exhaust.append(puff)

func sprite(texture: Texture2D) -> Sprite3D:
	var result := Sprite3D.new()
	result.texture = texture
	result.pixel_size = PIXEL
	result.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	result.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(result)
	return result

func attach_sockets(hero: String, mode: String) -> void:
	for side in 2:
		var at: Vector2 = SOCKETS[hero][mode][side]
		sockets[side] = Vector3((at.x-CONTACT.x)*PIXEL,(CONTACT.y-at.y)*PIXEL,-.014)

func update_formation(coverage: float, powered_age: float, intent: Vector2, boost := 0.0, exhaust_strength := 1.0) -> void:
	var growth := smoothstep(.34,.97,coverage)
	for side in 2:
		var outward := -1 if side == 0 else 1
		var pod := pods[side]
		pod.visible = growth > 0.001
		pod.position = sockets[side] + Vector3(outward*31*.65*sqrt(growth),3*.65*growth,0)*PIXEL
		# Widen the shoulder wrap first, then extend the outlet from the same mass.
		pod.scale = Vector3(.65*sqrt(growth),.65*growth,1.0)
		var outlet := pod.position + Vector3(outward*20.5*PIXEL*.65,-20*PIXEL*.65,-.03)
		for i in PUFF_COUNT:
			var puff := exhaust[side*PUFF_COUNT+i]
			# Stagger the startup too, so ignition begins at the nozzles.
			var since_birth := powered_age - (i+.35*side)*LIFETIME/PUFF_COUNT
			puff.visible = since_birth >= 0 and exhaust_strength > .001
			if not puff.visible: continue
			var t := fposmod(since_birth,LIFETIME)/LIFETIME
			var drift := outward*(.38+.10*sin(7*t+i)) - .20*intent.x
			puff.position = outlet + Vector3(drift*t,-(.92-.18*intent.y)*t*(1.0+boost),-.001*i)
			puff.scale = Vector3.ONE*lerpf(.35,1.58,t)*(1.0+.65*boost)
			puff.rotation.z = outward*(.23*i+.65*t)
			puff.modulate.a = (.95-.045*sin(i*2.1))*(1.0-smoothstep(.56,1,t))*exhaust_strength
