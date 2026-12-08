extends SceneTree
const Contact = preload("res://scripts/ayce_capture_contact.gd")
const Aim = preload("res://scripts/ride_bfp_view.gd")
const HEAD = preload("res://assets/world/ride-boss-entrance/head.png")
class View extends Node3D:
	var configured := true
	var camera := Camera3D.new()
	var suit := MeshInstance3D.new()
	var suit_base := Sprite3D.new()
	var board_ink := ShaderMaterial.new()
class Host extends Node2D:
	var employee := {"id":"tony"}
	var difficulty := "normal"
	var flush := {"ride":{"boss_entrance":{"cannon":{"direction":Vector2.RIGHT}},"ayce":{"drawn_head":{}}}}
var checks := 0
var failures := []
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message)
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var opening := {"mouth":true,"rect":Rect2(0,0,1312,1199)}
	check(Contact.inside_mouth(Vector2(320,720),opening),"Transparent mouth must catch")
	for miss in [Vector2(299,720),Vector2(320,589),Vector2(320,851),Vector2(651,720)]:
		check(not Contact.inside_mouth(miss,opening),"Outside mouth "+str(miss))
	opening.visible = .45
	check(not Contact.inside_mouth(Vector2(320,720),opening),"Submerged mouth")
	opening.visible = 1.0
	opening.mouth = false
	check(not Contact.inside_mouth(Vector2(320,720),opening),"Closed mouth")
	Aim.prepare()
	var viewport := SubViewport.new()
	viewport.size = Vector2i(960,540)
	root.add_child(viewport)
	var view := View.new()
	viewport.add_child(view)
	view.add_child(view.camera)
	view.camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	view.camera.size = 5.4
	view.camera.position = Vector3(0,0,5)
	view.camera.current = true
	view.add_child(view.suit)
	view.add_child(view.suit_base)
	view.suit_base.visible = false
	var host := Host.new()
	root.add_child(host)
	for hero in ["tony","sean"]:
		host.employee.id = hero
		for mode in ["easy","normal","hard"]:
			host.difficulty = mode
			for height: float in [0,.6,1.2]:
				view.suit.position.y = height
				for angle: float in [-PI/4,0,PI/4]:
					host.flush.ride.boss_entrance.cannon.direction = Vector2.from_angle(angle)
					var layers := Contact.layers(host,view)
					var part := Aim.parts(host)
					var geometry := Aim.arm_geometry(host,view)
					var uv := Vector2(part.pivot[0],part.pivot[1])/256.0
					check((layers[1].transform*uv).distance_to(geometry.anchor) < .001,"Arm elbow registration changed")
					var body_center: Vector2 = layers[0].transform*Vector2(.5,.5)
					for mirror in [false,true]:
						var pose := {"rect":Rect2(body_center-Vector2(150,150),Vector2(300,300)),"texture":HEAD,"mirror":mirror}
						host.flush.ride.ayce.drawn_head = pose
						check(Contact.touches(host,view),"Visible overlap missed "+str([hero,mode,height,angle,mirror]))
						pose.rect.position.x += 700
						check(not Contact.touches(host,view),"Separated silhouettes captured")
	# Exercise the exposed rider layer and the same removal masks as the shader.
	var white_image := Image.create(4,4,false,Image.FORMAT_RGBA8)
	white_image.fill(Color.WHITE)
	var white := ImageTexture.create_from_image(white_image)
	var black_image := Image.create(4,4,false,Image.FORMAT_RGBA8)
	black_image.fill(Color.BLACK)
	var black := ImageTexture.create_from_image(black_image)
	view.suit_base.texture = white
	view.suit_base.visible = true
	view.suit_base.pixel_size = .005
	view.board_ink.shader = preload("res://scripts/ride_boss_board.gdshader")
	view.board_ink.set_shader_parameter("cell_rect",Vector4(0,0,1,1))
	view.board_ink.set_shader_parameter("mask_cell",Vector2.ZERO)
	view.board_ink.set_shader_parameter("board_regions",black)
	view.board_ink.set_shader_parameter("arm_mask",black)
	view.board_ink.set_shader_parameter("hood_coverage",0.0)
	view.suit_base.offset = Vector2(0,96)
	var base: Dictionary = Contact.layers(host,view).back()
	var expected_top: Vector2 = view.camera.unproject_position(view.suit_base.to_global(Vector3(-.01,.49,0)))
	check(base.transform.origin.distance_to(expected_top) < .001,"Sprite3D upward offset inverted")
	# Normal's 256px frame with offset96 must share the armor's top-left at y1.12.
	var normal_image := Image.create(256,256,false,Image.FORMAT_RGBA8)
	normal_image.fill(Color.WHITE)
	view.suit_base.texture = ImageTexture.create_from_image(normal_image)
	view.suit_base.transform = view.suit.transform
	var registered := Contact.layers(host,view)
	check(registered.back().transform.origin.distance_to(registered[0].transform.origin) < .001,
		"Normal base and armor cell origins detached")
	check((registered.back().transform*Vector2.ONE).distance_to(registered[0].transform*Vector2.ONE) < .001,
		"Normal base and armor extents detached")
	view.suit_base.texture = white
	check(Contact.layer_alpha(base,Vector2(.5,.5)) == 1,"Exposed rider pixels missing")
	view.board_ink.set_shader_parameter("arm_mask",white)
	check(Contact.layer_alpha(base,Vector2(.5,.5)) == 0,"Removed original arm remains solid")
	view.board_ink.set_shader_parameter("arm_mask",black)
	view.board_ink.set_shader_parameter("board_regions",white)
	check(Contact.layer_alpha(base,Vector2(.5,.5)) == 0,"Removed board remains solid")
	view.suit_base.visible = false
	# Profile repeated near-miss bounding boxes rather than only cheap separated poses.
	var profile_layers := Contact.layers(host,view)
	var profile_pose := {"rect":Rect2(480,65,394,360),"texture":HEAD}
	var start := Time.get_ticks_usec()
	for i in 120: Contact.overlaps(profile_pose,profile_layers)
	var average_us := (Time.get_ticks_usec()-start)/120.0
	print(JSON.stringify({"near_contact_average_us":average_us}))
	# A solid patch inside the head rectangle's transparent top-left corner is not contact.
	var image := Image.create(2,2,false,Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	var patch := ImageTexture.create_from_image(image)
	var pose := {"rect":Rect2(0,0,1312,1199),"texture":HEAD}
	check(not Contact.overlaps(pose,[{"texture":patch,"transform":Transform2D(Vector2(3,0),Vector2(0,3),Vector2(1,1))}]),
		"Head rectangle substituted for silhouette")
	# Immersed pixels below the visible water boundary cannot catch the hero.
	pose.visible = .1
	check(not Contact.head_solid(Vector2(650,700),pose),"Submerged head remained solid")
	pose.erase("visible")
	var source := Vector2(650,700)
	var original := Contact.head_solid(source,pose)
	pose.mirror = true
	check(Contact.head_solid(Vector2(1312-source.x,source.y),pose) == original,"Head reflection mismatch")
	pose.mirror = false
	pose.angle = PI/2
	check(Contact.head_solid(pose.rect.get_center()+(source-pose.rect.get_center()).rotated(PI/2),pose) == original,
		"Head rotation mismatch")
	var mouth := preload("res://scripts/ayce_mouth.gd")
	for close: float in [.25,.6,.95]:
		var closing := {"rect":Rect2(0,0,1312,1199),"texture":HEAD,"close":close}
		for y in range(400,1100,50):
			for x in range(100,1000,90):
				var point := Vector2(x,y)
				var expected := not mouth.trace(point,point,closing.rect,HEAD,false,1,0,close).is_empty()
				check(Contact.head_solid(point,closing) == expected,"Jaw silhouette diverged from beam "+str([x,y,close]))
	host.free()
	viewport.free()
	print(JSON.stringify({"checks":checks,"failures":failures}))
	quit(0 if failures.is_empty() else 1)
