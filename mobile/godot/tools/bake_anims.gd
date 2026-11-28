## Converts the shared animations once (on the Mac) and saves them for the app to load:
##   godot --headless --path . --script res://tools/bake_anims.gd
extends SceneTree

func _init() -> void:
	var anims = load("res://scripts/anims.gd").new()
	var h: Node = load("res://assets/models/chars/heraklios.glb").instantiate()
	var sk: Skeleton3D = h.find_child("Skeleton3D", true, false)
	var hips_y := sk.get_bone_rest(sk.find_bone("mixamorig_Hips")).origin.y
	var path: String = anims.BAKED
	if ResourceLoader.exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	anims.library = null
	var lib: AnimationLibrary = anims.get_library(hips_y)
	print("baked ", lib.get_animation_list().size(), " animations -> ", ResourceSaver.save(lib, path))
	quit()
