## Loading, like a mobile shooter's: full-screen key art (Vex in the Meadow) slowly pushing in,
## the logo top-left, a glowing bar across the bottom with the percentage and what's loading, and
## tips. Everything a night needs is preloaded here so nothing stutters later. First launch goes
## to the story, after that straight to the lobby.
extends Control

const PRELOAD := [
	["res://assets/models/chars/anims_lib.res", "OPERATORS"],
	["res://assets/models/chars/heraklios.glb", "OPERATORS"], ["res://assets/models/chars/arissa.glb", "OPERATORS"],
	["res://assets/models/chars/ganfaul.glb", "OPERATORS"], ["res://assets/models/chars/maria.glb", "OPERATORS"],
	["res://assets/models/chars/medea.glb", "OPERATORS"], ["res://assets/models/chars/vampire.glb", "OPERATORS"],
	["res://assets/models/guns/pistol.glb", "ARMORY"], ["res://assets/models/guns/smg.glb", "ARMORY"],
	["res://assets/models/guns/shotgun.glb", "ARMORY"], ["res://assets/models/guns/rifle.glb", "ARMORY"],
	["res://assets/models/guns/sniper.glb", "ARMORY"], ["res://assets/models/guns/lmg.glb", "ARMORY"],
	["res://assets/models/guns/crossbow.glb", "ARMORY"],
	["res://assets/sfx/shot_9mm.mp3", "SOUND"], ["res://assets/sfx/shot_308.mp3", "SOUND"], ["res://assets/sfx/shot_20g.mp3", "SOUND"],
	["res://assets/tex/floor_yard.png", "THE YARD"], ["res://assets/tex/floor_meadow.png", "THE MEADOW"],
	["res://scenes/home.tscn", "THE LOBBY"], ["res://scenes/night.tscn", "THE NIGHT"], ["res://scenes/story.tscn", "THE STORY"],
]
const TIPS := [
	"A light lets you see, and lets everyone see you.",
	"Every shot is a flare. Fire only when it counts.",
	"Crouch to move silently. Go prone and you're almost invisible.",
	"The Warden sees everything. It tells no one.",
	"Footsteps and gunfire show up as pings. Listen.",
	"In the Meadow, the grass is the only cover.",
	"Every night is provably fair: VRF picks the loot and the zone.",
]

var art: TextureRect
var bar_fill: ColorRect
var bar_glow: ColorRect
var pct: Label
var what: Label
var tip: Label
var spinner: Control
var shown := 0.0      # the bar eases towards the real progress, never jumps
var target := 0.0
var next_i := 0
var started := false
var phase := 0.0
var tip_t := 0.0
var held := []
const WARM := 28 # one step per skin
var warm_vp: SubViewport
var warm_mesh: MeshInstance3D
var warm_swatch: ColorRect

## draw skin `i` once: on a small mesh in a 32x32 viewport (the gun shader) and as a 4x4 swatch
func _warm(i: int) -> void:
	if warm_vp == null:
		warm_vp = SubViewport.new()
		warm_vp.size = Vector2i(32, 32)
		warm_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(warm_vp)
		var cam := Camera3D.new()
		cam.position = Vector3(0, 0, 2)
		warm_vp.add_child(cam)
		var light := DirectionalLight3D.new()
		warm_vp.add_child(light)
		warm_mesh = MeshInstance3D.new()
		warm_mesh.mesh = BoxMesh.new()
		warm_vp.add_child(warm_mesh)
		warm_swatch = ColorRect.new()
		warm_swatch.size = Vector2(4, 4)
		warm_swatch.position = Vector2(-10, -10)
		warm_swatch.modulate.a = 0.01
		add_child(warm_swatch)
	if i == 0:
		return
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/skins/gun_%d.gdshader" % i)
	warm_mesh.material_override = m
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/skins/swatch_%d.gdshader" % i)
	warm_swatch.material = sm
const BAR_H := 6.0

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	size = get_viewport_rect().size
	var bg := ColorRect.new()
	bg.color = Color("#020203")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	art = TextureRect.new()
	art.texture = load("res://assets/keyart.jpg")
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(art)
	# darken the left (logo) and the bottom (bar, tips); the art stays bright in the middle
	add_child(_grad(Vector2(0, 0.5), Vector2(1, 0.5), [Color(0.008, 0.008, 0.012, 0.86), Color(0.008, 0.008, 0.012, 0.0)], [0.0, 0.55]))
	add_child(_grad(Vector2(0.5, 1), Vector2(0.5, 0), [Color(0.008, 0.008, 0.012, 0.95), Color(0.008, 0.008, 0.012, 0.0)], [0.0, 0.42]))
	# logo, top-left
	var logo := VBoxContainer.new()
	logo.position = Vector2(48, 40)
	logo.add_theme_constant_override("separation", 6)
	add_child(logo)
	logo.add_child(UI.wordmark(64))
	var tag := UI.label("N O B O D Y   C A N   S E E   Y O U", 12, UI.GOLD, UI.mono)
	logo.add_child(tag)
	# tip, bottom-left
	var tiprow := HBoxContainer.new()
	tiprow.anchor_top = 1.0
	tiprow.anchor_bottom = 1.0
	tiprow.offset_left = 48
	tiprow.offset_top = -92
	tiprow.offset_bottom = -58
	tiprow.add_theme_constant_override("separation", 12)
	add_child(tiprow)
	var badge := PanelContainer.new()
	var bs := UI.box(UI.GOLD, Color(0, 0, 0, 0), 4, 8)
	bs.skew = Vector2(0.2, 0)
	badge.add_theme_stylebox_override("panel", bs)
	var bl := UI.label("TIP", 13, Color("#141006"), UI.display)
	badge.add_child(bl)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tiprow.add_child(badge)
	tip = UI.label(TIPS.pick_random(), 17, UI.FG, UI.body)
	tip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tip.add_theme_color_override("font_shadow_color", Color.BLACK)
	tip.add_theme_constant_override("shadow_outline_size", 4)
	tiprow.add_child(tip)
	# status + percent, just above the bar
	what = UI.label("STARTING", 12, UI.DIM, UI.mono)
	what.anchor_top = 1.0
	what.anchor_bottom = 1.0
	what.anchor_right = 1.0
	what.offset_top = -46
	what.offset_left = 48
	add_child(what)
	pct = UI.label("0%", 30, UI.FG, UI.display)
	pct.anchor_left = 1.0
	pct.anchor_right = 1.0
	pct.anchor_top = 1.0
	pct.anchor_bottom = 1.0
	pct.offset_left = -200
	pct.offset_right = -48
	pct.offset_top = -66
	pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(pct)
	spinner = Control.new()
	spinner.anchor_left = 1.0
	spinner.anchor_right = 1.0
	spinner.anchor_top = 1.0
	spinner.anchor_bottom = 1.0
	spinner.offset_left = -246
	spinner.offset_top = -52
	spinner.draw.connect(_draw_spinner)
	spinner.visible = false # the bar and the percentage say it all
	add_child(spinner)
	# the bar: full width along the bottom, with a soft glow over the fill's edge
	var track := ColorRect.new()
	track.color = Color(1, 1, 1, 0.08)
	track.anchor_top = 1.0
	track.anchor_bottom = 1.0
	track.anchor_right = 1.0
	track.offset_top = -BAR_H - 18
	track.offset_bottom = -18
	track.offset_left = 48
	track.offset_right = -48
	add_child(track)
	bar_fill = ColorRect.new()
	bar_fill.color = UI.GOLD
	bar_fill.anchor_bottom = 1.0
	track.add_child(bar_fill)
	bar_glow = ColorRect.new()
	bar_glow.color = Color(1, 0.86, 0.5, 0.55)
	bar_glow.size = Vector2(60, BAR_H + 10)
	bar_glow.position.y = -5
	var gm := ShaderMaterial.new()
	gm.shader = load("res://scripts/glow.gdshader")
	bar_glow.material = gm
	track.add_child(bar_glow)
	var ver := UI.label("DEVNET · v1.3", 10, Color(1, 1, 1, 0.35), UI.mono)
	ver.anchor_left = 1.0
	ver.anchor_right = 1.0
	ver.offset_left = -200
	ver.offset_right = -24
	ver.offset_top = 16
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(ver)
	if "--splash-shot" in OS.get_cmdline_user_args():
		# the splash is also the curtain between scenes, so it carries only the art and the logo
		# (no bar or "0%" left behind after loading)
		for n in [tiprow, what, pct, spinner, track]:
			n.visible = false
		await get_tree().process_frame
		await get_tree().process_frame
		await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("res://assets/splash.png")
		print("SPLASH saved")
		get_tree().quit()
		return
	# a slow push in on the art
	art.pivot_offset = size / 2
	var z := create_tween().set_loops()
	z.tween_property(art, "scale", Vector2(1.07, 1.07), 14.0).set_trans(Tween.TRANS_SINE)
	z.tween_property(art, "scale", Vector2(1.0, 1.0), 14.0).set_trans(Tween.TRANS_SINE)
	started = true

func _grad(from: Vector2, to: Vector2, colors: Array, offsets: Array) -> TextureRect:
	var g := Gradient.new()
	g.colors = PackedColorArray(colors)
	g.offsets = PackedFloat32Array(offsets)
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill_from = from
	t.fill_to = to
	t.width = 64
	t.height = 64
	var r := TextureRect.new()
	r.texture = t
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

func _draw_spinner() -> void:
	var c := Vector2(14, 14)
	spinner.draw_arc(c, 11, 0, TAU, 32, Color(1, 1, 1, 0.12), 2.5, true)
	spinner.draw_arc(c, 11, phase * 5.0, phase * 5.0 + 1.6, 24, UI.GOLD, 2.5, true)

func _process(dt: float) -> void:
	phase += dt
	spinner.queue_redraw()
	tip_t += dt
	if tip_t > 3.2:
		tip_t = 0.0
		var tw := create_tween()
		tw.tween_property(tip, "modulate:a", 0.0, 0.2)
		tw.tween_callback(func(): tip.text = TIPS[(TIPS.find(tip.text) + 1) % TIPS.size()])
		tw.tween_property(tip, "modulate:a", 1.0, 0.3)
	# the bar eases towards the real progress
	shown = lerpf(shown, target, clampf(dt * 8.0, 0, 1))
	var w := (bar_fill.get_parent() as Control).size.x
	bar_fill.size.x = w * shown
	bar_glow.position.x = w * shown - 30
	pct.text = "%d%%" % int(round(shown * 100.0))
	if not started:
		return
	var total := PRELOAD.size() + WARM
	if next_i < PRELOAD.size():
		what.text = "LOADING " + PRELOAD[next_i][1] + "…"
		held.append(load(PRELOAD[next_i][0]))
		next_i += 1
		target = float(next_i) / total
		return
	# gun skins are shaders the phone compiles the first time they're drawn: draw each one once
	# here (tiny, off to the side) so picking a skin later is instant
	if next_i < total:
		what.text = "PREPARING GUN SKINS…"
		_warm(next_i - PRELOAD.size())
		next_i += 1
		target = float(next_i) / total
		return
	if warm_vp:
		warm_vp.queue_free()
		warm_vp = null
	if shown < 0.985:
		return
	started = false
	Anims.get_library(1.0)
	Preloaded.keep = held
	what.text = "READY"
	var next := "res://scenes/home.tscn" if Game.story_seen else "res://scenes/story.tscn"
	if "--practice-test" in (OS.get_cmdline_user_args() + OS.get_cmdline_args()):
		Game.practice = true
		next = "res://scenes/night.tscn"
	Curtain.go(next)
