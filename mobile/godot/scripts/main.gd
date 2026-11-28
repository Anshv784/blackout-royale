## Phase 1 test scene: the Yard from chain data, an operator with a flashlight, chase camera.
extends Node3D

@onready var cam: Camera3D = $Camera3D
@onready var player: Node3D = $Player

func _ready() -> void:
	var sp: Vector2i = BlackoutMap.spawns(0)[2]
	player.position = Vector3(sp.x + 0.5, 0, sp.y + 0.5)
	var model: Node3D = load("res://assets/models/chars/heraklios.glb").instantiate()
	player.add_child(model)
	var ap: AnimationPlayer = model.find_child("AnimationPlayer", true, false)
	if ap and ap.get_animation_list().size() > 0:
		ap.play(ap.get_animation_list()[0])
	if "--shot" in OS.get_cmdline_user_args():
		await get_tree().create_timer(2.5).timeout
		get_viewport().get_texture().get_image().save_png("user://shot.png")
		print("SHOT ", ProjectSettings.globalize_path("user://shot.png"))
		get_tree().quit()

func _process(_dt: float) -> void:
	var back := -player.global_basis.z
	cam.global_position = player.global_position - back * 4.2 + Vector3(0, 2.6, 0)
	cam.look_at(player.global_position + Vector3(0, 1.2, 0) + back * 3.0)
