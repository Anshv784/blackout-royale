## One operator in the night: model, shared animations, the gun in their hand, and the choice of
## clip from what the rules say they're doing (moving, crouched, prone, reloading, dead).
extends Node3D

const OPERATORS := ["heraklios", "arissa", "ganfaul", "maria", "medea", "vampire"]
const GUNS := ["pistol", "smg", "shotgun", "rifle", "sniper", "rifle", "lmg", "crossbow"]

var model: Node3D
var ap: AnimationPlayer
var gun_slot: BoneAttachment3D
var gun_id := -1
var clip := ""
var last_pos := Vector3.ZERO
var speed := 0.0
var dead := false

var finish := 0
var skins := [0, 0, 0, 0, 0, 0, 0, 0]
var glow := 0.6 # skins glow a little less in a night than on the bench
var emote_clip := ""

var op_key := ""

func setup(op: int, outfit := 0) -> void:
	op_key = OPERATORS[op % OPERATORS.size()]
	model = load("res://assets/models/chars/%s.glb" % op_key).instantiate()
	model.rotation.y = PI # the models face +Z; this node looks down -Z
	add_child(model)
	Look.apply_outfit(model, outfit)
	var sk: Skeleton3D = model.find_child("Skeleton3D", true, false)
	var hips_y := 1.0
	if sk:
		var hi := sk.find_bone("mixamorig_Hips")
		if hi >= 0:
			hips_y = sk.get_bone_rest(hi).origin.y
		# VEIL's rig is built at about a tenth of the others' size: bring her up to theirs
		if hips_y < 0.5:
			model.scale = Vector3.ONE * (Anims.BAKED_HIPS / hips_y)
		body_k = clampf(hips_y * model.scale.y / Anims.BAKED_HIPS, 0.85, 1.35)
		gun_slot = BoneAttachment3D.new()
		gun_slot.bone_name = "mixamorig_RightHand"
		sk.add_child(gun_slot)
		skel = sk
		palm_r = _palm_of("Right")
		palm_l = _palm_of("Left")
		curl = HandCurl.new()
		sk.add_child(curl)
		curl.setup(sk)
		# lay the gun in the hands right after the animation has posed them, every frame
		sk.skeleton_updated.connect(func(): _hold(get_process_delta_time()))
	ap = AnimationPlayer.new()
	model.add_child(ap)
	ap.add_animation_library("", Anims.get_library(hips_y))
	play("idle")

func play(name: String, blend := 0.18) -> void:
	# the pistol has its own two-handed stance for standing, walking and running
	# (not NOX: on his hunched frame the raised aim puts his hands over his face)
	if gun_id == 0 and op_key != "vampire" and name in ["idle", "walk", "run"] and ap.has_animation("pistol_" + name):
		name = "pistol_" + name
	if name == clip or not ap.has_animation(name):
		return
	clip = name
	ap.play(name, blend)

## the finish and per-gun skins this operator carries (call before set_gun)
func set_look(fin: int, skin_list: Array) -> void:
	finish = fin
	skins = skin_list.duplicate()
	var w := gun_id
	gun_id = -1
	if w >= 0:
		set_gun(w)

## play an emote once, then back to whatever the rules say
func emote(i: int) -> void:
	var c: String = Look.EMOTES[i % Look.EMOTES.size()][2]
	if ap and ap.has_animation(c):
		emote_clip = c
		clip = c
		ap.play(c, 0.2)
		# like the web: while an emote is on the body the hands hold nothing
		if gun_slot:
			gun_slot.visible = false
		if gun_root:
			gun_root.visible = false
		if curl:
			curl.holding = false

## The web's table of gun models (app/src/scene/Gun.tsx GUN_MODELS): each is turned so its barrel
## runs along +x, scaled to `len` in "part space" with its rear end at `rear`; `flip` fixes models
## that point the other way or sit upside down; `roll` turns one lying on its side. `grip` is the
## centre of the right palm on the pistol grip, `front` the left palm under the handguard.
## (LANCE has no model on the web, it is built from parts; here it uses the rifle.)
const GUN_MODELS := {
	0: {"len": 0.27, "rear": 0.25, "y": -0.02, "flip": [true, false], "roll": 0.0, "grip": Vector3(0.29, 0.0, 0.045), "front": Vector3(0.31, -0.03, -0.04)},
	1: {"len": 0.55, "rear": 0.05, "y": -0.01, "flip": [false, false], "roll": 0.0, "grip": Vector3(0.42, -0.07, 0.045), "front": Vector3(0.55, -0.065, -0.015)},
	2: {"len": 1.0, "rear": 0.11, "y": -0.01, "flip": [false, false], "roll": 0.0, "grip": Vector3(0.245, -0.01, 0.045), "front": Vector3(0.78, -0.045, -0.015)},
	3: {"len": 0.95, "rear": -0.03, "y": -0.01, "flip": [true, false], "roll": 0.0, "grip": Vector3(0.295, -0.035, 0.045), "front": Vector3(0.66, 0.035, -0.015)},
	4: {"len": 1.2, "rear": 0.12, "y": 0.0, "flip": [false, false], "roll": 0.0, "grip": Vector3(0.39, -0.055, 0.045), "front": Vector3(0.72, -0.035, -0.015)},
	5: {"len": 1.0, "rear": -0.03, "y": -0.01, "flip": [true, false], "roll": 0.0, "grip": Vector3(0.295, -0.035, 0.045), "front": Vector3(0.66, 0.035, -0.015)},
	6: {"len": 1.08, "rear": -0.04, "y": -0.01, "flip": [false, false], "roll": 0.0, "grip": Vector3(0.3, -0.05, 0.045), "front": Vector3(0.64, -0.045, -0.015)},
	7: {"len": 0.86, "rear": 0.1, "y": 0.0, "flip": [false, false], "roll": PI / 2, "grip": Vector3(0.37, -0.045, 0.045), "front": Vector3(0.63, -0.065, -0.015)},
}
## part space -> metres on a person this tall: the web draws guns at 0.72 of part space on a
## 1.38-unit soldier; our operators are about 1.75 m
const PART_TO_M := 0.72 * 1.75 / 1.38
## GRIM's rig rides the stock up into his shoulder plate (web: holdPitch)
const HOLD_PITCH := {2: 0.15}

## the web's fitFor: model space -> part space (barrel +x, up +y)
static func fit_part(g: Node3D, w: int) -> Transform3D:
	var m: Dictionary = GUN_MODELS[w % 8]
	var box := _bounds(g, Transform3D.IDENTITY)
	var size := box.size
	var ax := [0, 1, 2]
	ax.sort_custom(func(a, b): return size[a] > size[b])
	var basis_v := [Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)]
	var X: Vector3 = basis_v[ax[0]] * (-1.0 if m["flip"][0] else 1.0)
	var Y: Vector3 = basis_v[ax[1]] * (-1.0 if m["flip"][1] else 1.0)
	var Z := X.cross(Y)
	var rot := Basis(X, Y, Z).transposed() # rows = the model axes that become x, y, z
	var k: float = m["len"] / size[ax[0]]
	var centre := box.get_center()
	var t := Transform3D(Basis(), Vector3(m["rear"] + m["len"] / 2.0, m["y"], 0))
	t = t * Transform3D(Basis(Vector3(1, 0, 0), m["roll"]), Vector3.ZERO)
	t = t * Transform3D(Basis.from_scale(Vector3.ONE * k), Vector3.ZERO)
	t = t * Transform3D(rot, Vector3.ZERO)
	t = t * Transform3D(Basis(), -centre)
	return t

var gun_root: Node3D       # the gun, placed in this node's space every frame
var muzzle_local := Vector3.ZERO

## where a shot leaves the gun, in world space
func muzzle_point() -> Vector3:
	if gun_root and gun_root.is_inside_tree():
		return gun_root.global_transform * muzzle_local
	return global_position + Vector3(0, 1.3, 0)
var body_k := 1.0          # this operator's size against TITAN's (hips height), guns follow it

func part_k() -> float:
	return PART_TO_M * body_k
var hold_dir := Vector3.ZERO
var palm_r := {}           # hand-local finger / palm directions, measured in the rest pose
var palm_l := {}
var skel: Skeleton3D
var curl: Node
const HandCurl := preload("res://scripts/hand_curl.gd")

func set_gun(w: int) -> void:
	if w == gun_id or gun_slot == null:
		return
	gun_id = w
	clip = "" # the pistol and the long guns stand differently
	if gun_root:
		gun_root.queue_free()
	var name: String = GUNS[w % GUNS.size()]
	var g: Node3D = load("res://assets/models/guns/%s.glb" % name).instantiate()
	var fit := fit_part(g, w)
	g.transform = Transform3D(Basis.from_scale(Vector3.ONE * part_k()), Vector3.ZERO) * fit
	gun_root = Node3D.new()
	gun_root.add_child(g)
	add_child(gun_root)
	# the barrel's tip, in gun_root space (the gun points down +x): where shots flash
	var bb := _bounds(g, Transform3D.IDENTITY)
	muzzle_local = Vector3(bb.end.x, bb.position.y + bb.size.y * 0.62, bb.position.z + bb.size.z * 0.5)
	gun_root.visible = gun_slot.visible
	if finish > 0 or skins[w % 8] > 0:
		Look.apply_gun(g, fit, finish, skins[w % 8], glow)
	hold_dir = Vector3.ZERO

## the hand's shape in its rest pose (web gripFor): fingers run wrist -> middle knuckle, the knuckle
## line runs index -> pinky, the palm faces the side the thumb is on (Mixamo T-pose: palms down)
func _palm_of(side: String) -> Dictionary:
	var h := skel.find_bone("mixamorig_%sHand" % side)
	var mid := skel.find_bone("mixamorig_%sHandMiddle1" % side)
	var idx := skel.find_bone("mixamorig_%sHandIndex1" % side)
	var pin := skel.find_bone("mixamorig_%sHandPinky1" % side)
	if h < 0 or mid < 0 or idx < 0 or pin < 0:
		return {}
	var hw := skel.get_bone_global_rest(h)
	var finger := (skel.get_bone_global_rest(mid).origin - hw.origin).normalized()
	var across := (skel.get_bone_global_rest(idx).origin - skel.get_bone_global_rest(pin).origin).normalized()
	var palm := finger.cross(across).normalized()
	if palm.y > 0:
		palm = -palm
	var inv := hw.basis.orthonormalized().inverse()
	return {"bone": h, "finger": inv * finger, "palm": inv * palm}

## where a palm is now, in this node's space
func _palm_pos(p: Dictionary) -> Vector3:
	var gx: Transform3D = skel.global_transform * skel.get_bone_global_pose(p["bone"])
	var b := gx.basis.orthonormalized()
	var k := body_k
	var w: Vector3 = gx.origin + (b * (p["finger"] as Vector3)).normalized() * 0.057 * k + (b * (p["palm"] as Vector3)).normalized() * 0.028 * k
	return to_local(w)

## Hold the gun the way the recording does (web Soldier.tsx): every rifle clip carries an invisible
## rifle in both hands, so the gun is laid along the line from the right palm to the left palm with
## its pistol grip in the right palm. The pistol keeps its own two-handed stance, straight ahead.
func _hold(dt: float) -> void:
	if gun_root == null or skel == null or palm_r.is_empty() or palm_l.is_empty() or not is_inside_tree():
		return
	var m: Dictionary = GUN_MODELS[gun_id % 8]
	var r := _palm_pos(palm_r)
	var l := _palm_pos(palm_l)
	var d := l - r
	# in the web's terms: x forward (this node looks down -Z), y up, z to the side
	var f := -d.z
	var u := d.y
	var sd := d.x
	var pistol := gun_id == 0 or d.length() < 0.11
	var dir := Vector3(1, 0, 0) if pistol else Vector3(f, u, sd).normalized()
	# never pointing back or across the body
	if dir.x < 0.6:
		var k := clampf((0.6 - dir.x) / 0.8, 0, 1)
		dir = dir.lerp(Vector3(1, dir.y * 0.4, dir.z * 0.3).normalized(), k).normalized()
		if dir.x < 0.5:
			dir = Vector3(1, clampf(dir.y, -0.4, 0.3), clampf(dir.z, -0.4, 0.4)).normalized()
	if hold_dir.length_squared() < 0.5:
		hold_dir = dir
	hold_dir = hold_dir.lerp(dir, minf(1.0, dt * 18.0)).normalized()
	var a := Vector3(hold_dir.z, hold_dir.y, -hold_dir.x) # back to this node's axes
	var up := (Vector3.UP - a * a.y).normalized()
	var side := a.cross(up)
	var t := Transform3D(Basis(a, up, side), r)
	var grip: Vector3 = m["grip"] * part_k()
	var front: Vector3 = m["front"] * part_k()
	if not pistol:
		# the line between the palms runs grip -> handguard, not along the barrel
		t = t * Transform3D(Basis(Vector3(0, 0, 1), -atan2(front.y - grip.y, front.x - grip.x)), Vector3.ZERO)
	t = t * Transform3D(Basis(), -grip)
	var op_i := OPERATORS.find(op_key)
	if HOLD_PITCH.has(op_i) and not pistol:
		# this operator's own tilt, about the support hand
		t = t * Transform3D(Basis(), front) * Transform3D(Basis(Vector3(0, 0, 1), HOLD_PITCH[op_i]), Vector3.ZERO) * Transform3D(Basis(), -front)
	gun_root.transform = t

static func _bounds(n: Node, xf: Transform3D) -> AABB:
	var out := AABB()
	var first := true
	var t: Transform3D = xf * ((n as Node3D).transform if n is Node3D else Transform3D.IDENTITY)
	if n is MeshInstance3D and n.mesh:
		out = t * n.mesh.get_aabb()
		first = false
	for c in n.get_children():
		var b := _bounds(c, t)
		if b.size == Vector3.ZERO:
			continue
		out = b if first else out.merge(b)
		first = false
	return out

## stance: 0 standing, 1 crouched, 2 prone (from the flags the rules expose)
func animate(dt: float, stance: int, reloading: bool, alive: bool) -> void:
	var p := global_position
	var v := (p - last_pos).length() / maxf(dt, 0.001)
	last_pos = p
	speed = lerpf(speed, v, clampf(dt * 10.0, 0, 1))
	if not alive:
		if not dead:
			dead = true
			play("death_back", 0.1)
		return
	dead = false
	if emote_clip != "":
		if ap.current_animation == emote_clip and ap.is_playing() and speed < 0.35:
			return
		emote_clip = ""
		clip = ""
		if gun_slot:
			gun_slot.visible = true
		if gun_root:
			gun_root.visible = true
		if curl:
			curl.holding = true
	if reloading:
		play("reload_crouch" if stance == 1 else ("reload_prone" if stance == 2 else ("reload_walk" if speed > 0.4 else "reload_stand")))
		return
	if stance == 2:
		play("prone_crawl" if speed > 0.2 else "prone_idle")
	elif stance == 1:
		play("crouchwalk" if speed > 0.3 else "crouch")
	elif speed > 3.2:
		play("run")
	elif speed > 0.35:
		play("walk")
	else:
		play("idle")
	if ap.current_animation in ["walk", "run", "crouchwalk", "pistol_walk", "pistol_run"]:
		ap.speed_scale = clampf(speed / (4.4 if clip.ends_with("run") else 1.7), 0.6, 1.6)
	else:
		ap.speed_scale = 1.0
