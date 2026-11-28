## A curtain over scene changes: the exact launch image stays on top while the next scene builds,
## then fades once that scene has drawn its first frame. So you never see black between screens.
extends CanvasLayer

var rect: TextureRect
var bg: ColorRect
var spin: Control
var msg: Label
var info: Control
var phase := 0.0
const WHAT := {"night": "ENTERING THE NIGHT…", "room": "OPENING THE ROOM…", "home": "THE LOBBY…", "operators": "OPERATORS…", "board": "LEADERBOARD…", "story": "THE STORY…", "settings": "SETTINGS…", "how": "HOW IT WORKS…", "stakes": "STAKED NIGHTS…", "layout_editor": "BUTTON LAYOUT…"}

var shown_for := 0.0
func _process(dt: float) -> void:
	if visible:
		phase += dt
		shown_for += dt
		spin.queue_redraw()
		# safety net: whatever happened, never leave the curtain up over a live scene
		if shown_for > 8.0 and get_tree().current_scene != null:
			going += 1
			visible = false
	else:
		shown_for = 0.0

func _ready() -> void:
	layer = 100
	# keep running when a scene pauses the tree (the in-match menu does): a paused curtain's fade
	# never finished and left "BACK TO THE LOBBY…" up for good
	process_mode = Node.PROCESS_MODE_ALWAYS
	bg = ColorRect.new()
	bg.color = Color("#020203")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	rect = TextureRect.new()
	rect.texture = load("res://assets/splash.png")
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rect)
	# what's loading, so a long load never looks frozen
	var row := HBoxContainer.new()
	row.anchor_top = 1.0
	row.anchor_bottom = 1.0
	row.offset_left = 48
	row.offset_top = -78
	row.offset_bottom = -40
	row.add_theme_constant_override("separation", 14)
	add_child(row)
	spin = Control.new()
	spin.custom_minimum_size = Vector2(28, 28)
	spin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	spin.draw.connect(func():
		spin.draw_arc(Vector2(14, 14), 11, 0, TAU, 32, Color(1, 1, 1, 0.15), 3, true)
		spin.draw_arc(Vector2(14, 14), 11, phase * 5.0, phase * 5.0 + 1.8, 24, UI.GOLD, 3, true))
	row.add_child(spin)
	msg = UI.label("", 18, UI.FG, UI.display)
	msg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	msg.add_theme_color_override("font_shadow_color", Color.BLACK)
	msg.add_theme_constant_override("shadow_outline_size", 6)
	row.add_child(msg)
	info = row
	visible = false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--grab="):
			_grab(a.substr(7))

func _grab(name: String) -> void:
	var wait := 4.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--grabwait="):
			wait = float(a.substr(11))
	await get_tree().create_timer(wait).timeout
	get_viewport().get_texture().get_image().save_png("user://grab_%s.png" % name)
	get_tree().quit()

## close the curtain, change scene behind it, open it after the new scene's first frames
var going := 0
func go(path: String) -> void:
	going += 1
	var my := going
	shown_for = 0.0
	get_tree().paused = false
	visible = true
	bg.modulate.a = 1.0
	rect.modulate.a = 1.0
	info.modulate.a = 1.0
	msg.text = WHAT.get(path.get_file().get_basename(), "LOADING…")
	# two frames so the text and spinner are on screen before the (blocking) scene build
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().change_scene_to_file(path)
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	if my != going:
		return # a newer go() took over; it opens the curtain
	var t := create_tween().set_parallel()
	t.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	t.tween_property(bg, "modulate:a", 0.0, 0.45)
	t.tween_property(rect, "modulate:a", 0.0, 0.3)
	t.tween_property(info, "modulate:a", 0.0, 0.2)
	await t.finished
	if my == going:
		visible = false

## Android back: menus go back to the lobby, the lobby asks twice before closing, a night ignores it
## (leaving a night is in its own menu, so a stray swipe never drops you out of a match)
var back_armed := 0.0
func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_GO_BACK_REQUEST:
		return
	var cur := get_tree().current_scene
	if cur == null or visible:
		return
	var path := cur.scene_file_path
	if path.ends_with("night.tscn") or path.ends_with("boot.tscn"):
		return
	if path.ends_with("home.tscn"):
		var now := Time.get_ticks_msec() / 1000.0
		if now - back_armed < 2.0:
			get_tree().quit()
		else:
			back_armed = now
			UI.toast(cur, "Press back again to exit")
		return
	if path.ends_with("operators.tscn") and Game.room_id >= 0:
		go("res://scenes/room.tscn")
		return
	if path.ends_with("layout_editor.tscn"):
		go("res://scenes/settings.tscn")
		return
	go("res://scenes/home.tscn")
