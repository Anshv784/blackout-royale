## The shared Mixamo animation set (anims.glb), retargeted once onto the operators' skeletons:
## tracks that drive "RootNode/mixamorig_X" nodes become bone tracks "Skeleton3D:mixamorig_X".
## Only rotations are kept, plus the hips' height (scaled to the operator), so no clip can slide
## a soldier away from where the rules put them.
extends Node

var library: AnimationLibrary

const BAKED := "res://assets/models/chars/anims_lib.res"

const BAKED_HIPS := 0.990004 # the operator the library was baked for (TITAN)
var variants := {}

## the library fitted to a skeleton whose hips stand at `char_hips_y` (in its own units): only the
## hips' height track differs, so other skeletons get a copy with that one track rescaled
func get_library(char_hips_y: float) -> AnimationLibrary:
	var base := _base(char_hips_y)
	if absf(char_hips_y / BAKED_HIPS - 1.0) < 0.03:
		return base
	var key := snappedf(char_hips_y, 0.001)
	if variants.has(key):
		return variants[key]
	var k := char_hips_y / BAKED_HIPS
	var out := AnimationLibrary.new()
	for n in base.get_animation_list():
		var a: Animation = base.get_animation(n).duplicate(true)
		for t in a.get_track_count():
			if a.track_get_type(t) == Animation.TYPE_POSITION_3D:
				for i in a.track_get_key_count(t):
					a.track_set_key_value(t, i, a.track_get_key_value(t, i) * k)
		out.add_animation(n, a)
	variants[key] = out
	return out

func _base(char_hips_y: float) -> AnimationLibrary:
	if library:
		return library
	# shipped pre-converted (tools/bake_anims.gd): phones load it instead of converting at startup
	if ResourceLoader.exists(BAKED):
		library = load(BAKED)
		return library
	library = AnimationLibrary.new()
	# the main pack, then the clips the web merges over it by name (emote_thumbs; idle_rifle → idle)
	for file in ["anims.glb", "emote_thumbs.glb", "idle_rifle.glb"]:
		_add_from("res://assets/models/chars/" + file, char_hips_y)
	return library

func _add_from(file: String, char_hips_y: float) -> void:
	var src: Node = load(file).instantiate()
	var ap: AnimationPlayer = src.find_child("AnimationPlayer", true, false)
	var hips: Node3D = src.find_child("mixamorig_Hips", true, false)
	var k := char_hips_y / maxf(0.001, hips.position.y) if hips else 1.0
	for name0 in ap.get_animation_list():
		var name := String(name0)
		if name == "idle_rifle":
			name = "idle"
		var a: Animation = ap.get_animation(name0)
		var b := Animation.new()
		b.length = a.length
		b.loop_mode = Animation.LOOP_LINEAR if _loops(name) else Animation.LOOP_NONE
		for t in a.get_track_count():
			var path := String(a.track_get_path(t))
			var bone := path.get_file().replace("mixamorig:", "mixamorig_")
			if bone.begins_with("mixamorig") and not bone.begins_with("mixamorig_"):
				bone = "mixamorig_" + bone.substr(9) # the later clips were exported without the underscore
			var kind := a.track_get_type(t)
			if kind == Animation.TYPE_POSITION_3D and bone != "mixamorig_Hips":
				continue
			if kind == Animation.TYPE_SCALE_3D:
				continue
			var nt := b.add_track(kind)
			b.track_set_path(nt, NodePath("RootNode/Skeleton3D:" + bone))
			b.track_set_interpolation_type(nt, Animation.INTERPOLATION_LINEAR)
			for i in a.track_get_key_count(t):
				var v = a.track_get_key_value(t, i)
				if kind == Animation.TYPE_POSITION_3D:
					v = Vector3(0, v.y * k, 0) # hips: height only
				b.track_insert_key(nt, a.track_get_key_time(t, i), v)
		if library.has_animation(name):
			library.remove_animation(name)
		library.add_animation(name, b)
	src.queue_free()

func _loops(n: String) -> bool:
	return not (n.begins_with("death") or n.begins_with("emote") or n.begins_with("reload") or n in ["jump", "throw", "throw_crouch", "throw_prone", "dive_roll", "aim"])
