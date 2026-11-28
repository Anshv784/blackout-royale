## Renders every operator mid-emote into assets/emotes/<op>_<emote>.png (transparent), for the
## emote tab:  godot --path . res://tools/emote_thumbs.tscn
extends Node

const Soldier := preload("res://scripts/soldier.gd")
const AT := [0.45, 0.55, 0.4, 0.5, 0.35, 0.45] # how far into each emote the picture is taken

func _ready() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(300, 360)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_4X
	add_child(vp)
	var root := Node3D.new()
	vp.add_child(root)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#3a4260")
	e.ambient_light_energy = 1.6
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.environment = e
	root.add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-35, 25, 0)
	key.light_color = Color("#ffe2b8")
	key.light_energy = 2.4
	root.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-20, 200, 0)
	rim.light_color = Color("#8a7dff")
	rim.light_energy = 1.2
	root.add_child(rim)
	var cam := Camera3D.new()
	cam.fov = 30
	cam.position = Vector3(0, 1.0, 4.4)
	root.add_child(cam)
	cam.look_at(Vector3(0, 0.92, 0))
	for op in 6:
		for i in 6:
			var s := Node3D.new()
			s.set_script(Soldier)
			root.add_child(s)
			s.setup(op)
			s.rotation.y = PI + 0.35
			s.emote(i)
			var c: String = Look.EMOTES[i][2]
			s.ap.play(c, 0.0)
			var a: Animation = s.ap.get_animation(c)
			s.ap.seek(a.length * AT[i], true)
			s.ap.pause()
			s.ap.advance(0.0)
			for f in 4:
				await RenderingServer.frame_post_draw
			var img := vp.get_texture().get_image()
			img.save_png("res://assets/emotes/%d_%d.png" % [op, i])
			s.queue_free()
			await get_tree().process_frame
	print("EMOTES done")
	get_tree().quit()
