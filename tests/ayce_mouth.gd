extends SceneTree
const Mouth = preload("res://scripts/ayce_mouth.gd")
const Cannon = preload("res://scripts/ride_bfp.gd")
class Audio extends RefCounted:
	func bfp_charge_start() -> void: pass
	func bfp_release(_charged: bool) -> void: pass
	func bfp_stop() -> void: pass
var failures := []
var checks := 0
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message)
func _initialize() -> void:
	for rect: Rect2 in [Rect2(555,140,393.928,360),Rect2(420,100,300,274.16),Rect2(600,210,500,456.94)]:
		for y in [100,270,350,470,550,650,700,710,735,760,775,850,1000]:
			var a := rect.position+Vector2(-100,y)/Mouth.SOURCE_SIZE*rect.size
			var b := rect.position+Vector2(1000,y)/Mouth.SOURCE_SIZE*rect.size
			var hit := Mouth.entry(a,b,rect)
			check(not hit.is_empty() == (y in [650,700,710,735,760,775]),"Wrong face/mouth result at "+str(y))
			if not hit.is_empty(): check(hit.stop.x > hit.entry.x and hit.stop.x < b.x,"Beam did not stop inside mouth")
			var contact := Mouth.trace(a,b,rect)
			if y == 350:
				check(contact.has("stop") and not contact.has("entry"),"Forehead must block without damage")
			if not hit.is_empty():
				check(contact.stop == hit.stop,"Visible and scored contact disagree")
		var above := rect.position-Vector2(30,20)
		check(Mouth.trace(above,above+Vector2(800,0),rect).is_empty(),"Empty space blocked")
		var inside := rect.position+Vector2(320,730)/Mouth.SOURCE_SIZE*rect.size
		check(not Mouth.entry(inside,inside+Vector2(200,0),rect).is_empty(),"Close muzzle rejected")
		var target := rect.position+Vector2(300,735)/Mouth.SOURCE_SIZE*rect.size
		check(Mouth.entry(target+Vector2(10,0),target-Vector2(100,0),rect).is_empty(),"Backward shot entered mouth")
		check(Mouth.entry(target-Vector2(100,0),target-Vector2(1,0),rect).is_empty(),"Unextended beam hit early")
		# This ray reaches the mouth after first passing through upper teeth/face.
		var a := rect.position+Vector2(0,200)/Mouth.SOURCE_SIZE*rect.size
		var b := rect.position+Vector2(600,1270)/Mouth.SOURCE_SIZE*rect.size
		check(Mouth.entry(a,b,rect).is_empty(),"Ray tunneled through face into mouth")
	# Open recovery jaws used to absorb a visible ray while the attack timer vetoed damage.
	var beam = preload("res://scripts/ride_bfp_view.gd")
	var boss = preload("res://scripts/ride_ayce.gd").new()
	var pose := {"rect":Rect2(Vector2.ZERO,Mouth.SOURCE_SIZE),"texture":Mouth.HEAD,"mouth":true}
	boss.drawn_head = pose
	boss.mouth_open = false
	for slope in [0.0,.05,-.05]:
		var contact := beam.beam_contact(Vector2(-100,720),Vector2(1100,720+1200*slope),pose)
		check(contact.has("entry") and contact.stop.x <= 651,"Open recovery entry")
		var shot := int(boss.hits)+1
		check(boss.record_shot(shot) and not boss.record_shot(shot),"One decrement per release")
	pose.visible = .4
	check(not beam.beam_contact(Vector2(-100,720),Vector2(1100,720),pose).has("entry"),"Submerged mouth")
	pose.visible = 1.0
	pose.mouth = false
	boss.mouth_open = true
	check(not boss.record_shot(4),"Closed pose overrides scheduled opening")
	var gun := Cannon.new()
	var sound := Audio.new()
	gun.tick(1,true,sound)
	gun.tick(.01,false,sound)
	check(gun.release_id == 0,"Early puff counted as charged shot")
	for shot in 3:
		gun.tick(4,false,sound)
		gun.tick(Cannon.CHARGE_SECONDS,true,sound)
		gun.tick(.01,false,sound)
		check(gun.release_id == shot+1,"Charged release ID not unique")
		for frame in 10: gun.tick(.01,false,sound)
		check(gun.release_id == shot+1,"One beam became multiple shots")
	gun.reset()
	check(gun.release_id == 0,"Reset retained release ID")
	print(JSON.stringify({"checks":checks,"failures":failures}))
	quit(0 if failures.is_empty() else 1)
