## Shared frame for menu screens, matching the lobby: the Yard backdrop (dimmed), a slanted
## ‹ LOBBY button, a big title, and glass cards for every PanelContainer inside.
class_name Screen

static func frame(root: Control, title: String, sub := "") -> VBoxContainer:
	# a scene's root Control sits under the Window, not a Control, so anchors don't size it:
	# without this it is 0x0 and every list inside is clipped away (the "empty black screen")
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.size = root.get_viewport_rect().size
	root.get_viewport().size_changed.connect(func(): if is_instance_valid(root): root.size = root.get_viewport_rect().size)
	var bg := ColorRect.new()
	bg.color = Color("#030409")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var vid := VideoStreamPlayer.new()
	vid.stream = load("res://assets/video/lobby_loop.ogv")
	vid.autoplay = true
	vid.loop = true
	vid.expand = true
	vid.set_anchors_preset(Control.PRESET_FULL_RECT)
	vid.modulate = Color(0.45, 0.45, 0.52)
	vid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(vid)
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(0.01, 0.012, 0.02, 0.92), Color(0.01, 0.012, 0.02, 0.55)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0.5)
	gt.fill_to = Vector2(1, 0.5)
	var shade := TextureRect.new()
	shade.texture = gt
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(shade)
	# every PanelContainer on the screen is a glass card unless it sets its own style
	var th := Theme.new()
	th.set_stylebox("panel", "PanelContainer", UI.glass(14, 16, UI.LINE, Color(0.03, 0.035, 0.055, 0.86)))
	root.theme = th
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 28
	v.offset_right = -28
	v.offset_top = 18
	v.offset_bottom = -14
	v.add_theme_constant_override("separation", 14)
	root.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 18)
	v.add_child(head)
	var back := Button.new()
	back.focus_mode = Control.FOCUS_NONE
	back.text = "‹  LOBBY"
	back.custom_minimum_size = Vector2(130, 48)
	back.add_theme_font_override("font", UI.display)
	back.add_theme_font_size_override("font_size", 16)
	var nb := UI.box(Color(0.03, 0.035, 0.055, 0.85), Color(1, 1, 1, 0.12), 6, 12)
	nb.skew = Vector2(0.18, 0)
	nb.set_border_width_all(1)
	var pb := UI.box(Color(1, 0.82, 0.4, 0.25), UI.GOLD, 6, 12)
	pb.skew = Vector2(0.18, 0)
	pb.set_border_width_all(2)
	for k in ["normal", "hover", "focus"]:
		back.add_theme_stylebox_override(k, nb)
	back.add_theme_stylebox_override("pressed", pb)
	back.pressed.connect(func(): Curtain.go("res://scenes/home.tscn"))
	UI.pressable(back)
	head.add_child(back)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 0)
	tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tv.add_child(UI.label(title, 26, UI.FG, UI.display))
	if sub != "":
		tv.add_child(UI.label(sub, 10, UI.DIM, UI.mono))
	head.add_child(tv)
	# slide the content up a little when the screen opens
	v.modulate.a = 0.0
	var tw := root.create_tween().set_parallel()
	tw.tween_property(v, "modulate:a", 1.0, 0.3)
	tw.tween_property(v, "offset_top", 18.0, 0.4).from(48.0).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	return v

static func scroll(v: VBoxContainer) -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_theme_constant_override("separation", 10)
	sc.add_child(inner)
	return inner
