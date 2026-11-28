## Settings, laid out like a mobile shooter's: sections down the left, the options on the right,
## every row a card with a name, one line on what it does, and its control. Everything here
## really changes the game, and is saved on this phone.
##   CONTROLS  button layout, look sensitivity, invert, button size / see-through, stick, vibration
##   GRAPHICS  quality, frame rate, FPS counter
##   AUDIO     master and ambience volume
##   ACCOUNT   callsign, this phone's session key, wallet, network
##   ABOUT     version, the story, links, reset
extends Control

var nav: VBoxContainer
var body: VBoxContainer
var section := "controls"
const SECTIONS := [["controls", "CONTROLS", "fire"], ["graphics", "GRAPHICS", "scope"], ["audio", "AUDIO", "sound"], ["account", "ACCOUNT", "operator"], ["about", "ABOUT", "how"]]

func _ready() -> void:
	var v := Screen.frame(self, "SETTINGS", "SAVED ON THIS PHONE")
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 18)
	v.add_child(row)
	nav = VBoxContainer.new()
	nav.custom_minimum_size = Vector2(250, 0)
	nav.add_theme_constant_override("separation", 8)
	row.add_child(nav)
	var sc := ScrollContainer.new()
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	row.add_child(sc)
	body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	sc.add_child(body)
	var first := "controls"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--section="):
			first = a.substr(10)
	_show(first)

func _show(id: String) -> void:
	section = id
	for c in nav.get_children():
		c.queue_free()
	for it in SECTIONS:
		var on: bool = it[0] == id
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 56)
		var sb := UI.box(Color(1, 0.82, 0.4, 0.95) if on else Color(0.03, 0.035, 0.055, 0.85), UI.GOLD if on else Color(1, 1, 1, 0.1), 6, 12)
		sb.skew = Vector2(0.16, 0)
		sb.set_border_width_all(1)
		for k in ["normal", "hover", "focus", "pressed"]:
			b.add_theme_stylebox_override(k, sb)
		var h := HBoxContainer.new()
		h.set_anchors_preset(Control.PRESET_FULL_RECT)
		h.offset_left = 22
		h.add_theme_constant_override("separation", 14)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(h)
		var ink := Color("#141006") if on else UI.FG
		var ic := UI.icon(it[2], 20, ink)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(ic)
		var l := UI.label(it[1], 16, ink, UI.display)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(l)
		var sid: String = it[0]
		b.pressed.connect(func():
			if Settings.haptics: Input.vibrate_handheld(6)
			_show(sid))
		UI.pressable(b)
		nav.add_child(b)
	for c in body.get_children():
		c.queue_free()
	match id:
		"controls": _controls()
		"graphics": _graphics()
		"audio": _audio()
		"account": _account()
		"about": _about()

# ------------------------------------------------------------------ building blocks

## a setting row: name and a line of help on the left, the control on the right
func _row(title: String, help: String, control: Control, wide := false) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.glass(14, 16, UI.LINE, Color(0.03, 0.035, 0.055, 0.86)))
	p.custom_minimum_size = Vector2(0, 74)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	p.add_child(h)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.add_theme_constant_override("separation", 2)
	v.add_child(UI.label(title, 16, UI.FG, UI.semi))
	if help != "":
		var hl := UI.label(help, 12, UI.DIM, UI.body)
		hl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(hl)
	h.add_child(v)
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if wide:
		control.custom_minimum_size.x = maxf(control.custom_minimum_size.x, 420)
	h.add_child(control)
	body.add_child(p)

func _head(text: String) -> void:
	var l := UI.label(text, 11, UI.GOLD, UI.mono)
	if body.get_child_count() > 0:
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(0, 6)
		body.add_child(gap)
	body.add_child(l)

func _slider(value: float, lo: float, hi: float, step: float, fmt: String, on: Callable) -> Control:
	var h := HBoxContainer.new()
	h.custom_minimum_size = Vector2(380, 0)
	h.add_theme_constant_override("separation", 12)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = value
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.custom_minimum_size = Vector2(0, 44)
	var grab := UI.box(UI.GOLD, Color(0, 0, 0, 0), 10, 0)
	s.add_theme_stylebox_override("slider", UI.box(Color(1, 1, 1, 0.12), Color(0, 0, 0, 0), 3, 3))
	s.add_theme_stylebox_override("grabber_area", UI.box(UI.GOLD, Color(0, 0, 0, 0), 3, 3))
	s.add_theme_stylebox_override("grabber_area_highlight", UI.box(UI.GOLD, Color(0, 0, 0, 0), 3, 3))
	h.add_child(s)
	var n := UI.label(fmt % value, 16, UI.GOLD, UI.display)
	n.custom_minimum_size = Vector2(64, 0)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(n)
	s.value_changed.connect(func(x):
		n.text = fmt % x
		on.call(x))
	return h

func _toggle(on: bool, changed: Callable) -> Control:
	var b := CheckButton.new()
	b.button_pressed = on
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(80, 44)
	b.toggled.connect(func(x):
		if Settings.haptics: Input.vibrate_handheld(6)
		changed.call(x))
	return b

func _seg(options: Array, current: int, pick: Callable) -> Control:
	var h := HBoxContainer.new()
	h.custom_minimum_size = Vector2(380, 0)
	h.add_theme_constant_override("separation", 6)
	_fill_seg(h, options, current, pick)
	return h

func _fill_seg(h: HBoxContainer, options: Array, current: int, pick: Callable) -> void:
	for c in h.get_children():
		c.queue_free()
	for i in options.size():
		var on := i == current
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.text = options[i]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 44)
		b.add_theme_font_override("font", UI.display)
		b.add_theme_font_size_override("font_size", 14)
		var sb := UI.box(Color(1, 0.82, 0.4, 0.95) if on else Color(1, 1, 1, 0.04), UI.GOLD if on else Color(1, 1, 1, 0.12), 10, 4)
		sb.set_border_width_all(1)
		for k in ["normal", "hover", "focus", "pressed"]:
			b.add_theme_stylebox_override(k, sb)
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(c, Color("#141006") if on else UI.FG)
		var ii := i
		b.pressed.connect(func():
			if Settings.haptics: Input.vibrate_handheld(6)
			pick.call(ii)
			_fill_seg(h, options, ii, pick))
		UI.pressable(b)
		h.add_child(b)

func _btn(text: String, kind: String, on: Callable) -> Button:
	var b := UI.button(text, kind, 14, on)
	b.custom_minimum_size = Vector2(200, 48)
	return b

# ------------------------------------------------------------------ sections

func _controls() -> void:
	# the layout editor gets a big card of its own
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.glass(16, 18, Color(UI.GOLD, 0.5), Color(0.06, 0.055, 0.04, 0.9)))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	p.add_child(h)
	var ic := PanelContainer.new()
	ic.add_theme_stylebox_override("panel", UI.box(Color(1, 0.82, 0.4, 0.14), Color(1, 0.82, 0.4, 0.4), 14, 12))
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic.add_child(UI.icon("fire", 32, UI.GOLD))
	h.add_child(ic)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.add_child(UI.label("Button layout", 20, UI.FG, UI.display))
	v.add_child(UI.label("Drag every button where your thumbs want it, size it, or hide it.", 13, UI.DIM, UI.body))
	h.add_child(v)
	var e := _btn("EDIT LAYOUT", "primary", func(): Curtain.go("res://scenes/layout_editor.tscn"))
	e.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(e)
	body.add_child(p)
	_head("AIM")
	_row("Look sensitivity", "How far a swipe turns the camera.", _slider(Settings.sens, 8, 120, 1, "%d", func(x): Settings.sens = x; Settings.save()), true)
	_row("Invert vertical look", "Swipe up to look down.", _toggle(Settings.invert_y, func(on): Settings.invert_y = on; Settings.save()))
	_head("BUTTONS")
	_row("Button size", "All the on-screen buttons together.", _slider(Settings.scale * 100.0, 60, 160, 5, "%d%%", func(x): Settings.scale = x / 100.0; Settings.save()), true)
	_row("Button see-through", "Lower lets you see more of the night behind them.", _slider(Settings.opacity * 100.0, 20, 100, 5, "%d%%", func(x): Settings.opacity = x / 100.0; Settings.save()), true)
	_row("Move stick size", "How far your thumb travels for full speed.", _slider(Settings.stick * 100.0, 60, 160, 5, "%d%%", func(x): Settings.stick = x / 100.0; Settings.save()), true)
	_row("Vibration", "A short buzz on hits and button presses.", _toggle(Settings.haptics, func(on): Settings.haptics = on; Settings.save()))
	_row("Reset button layout", "Put every button back where it started.", _btn("RESET", "ghost", func():
		Settings.reset_layout()
		UI.toast(self, "Button layout reset")
		_show("controls")))

func _graphics() -> void:
	_row("Quality", "LOW runs smoothest on older phones. HIGH adds flashlight shadows and glow.", _seg(["LOW", "MEDIUM", "HIGH"], Settings.quality, func(i): Settings.quality = i; Settings.save()), true)
	_row("Frame rate", "60 is smoother. 30 saves battery and keeps the phone cooler.", _seg(["30 FPS", "60 FPS"], 1 if Settings.fps_cap >= 60 else 0, func(i):
		Settings.fps_cap = [30, 60][i]
		Engine.max_fps = Settings.fps_cap
		Settings.save()), true)
	_row("Show FPS", "A small frame-rate counter in the corner during a night.", _toggle(Settings.show_fps, func(on): Settings.show_fps = on; Settings.save()))
	var note := UI.label("Changes apply from your next night.", 12, UI.DIM, UI.body)
	body.add_child(note)

func _audio() -> void:
	_row("Master volume", "Every sound in the game.", _slider(Settings.volume * 100.0, 0, 100, 5, "%d", func(x):
		Settings.volume = x / 100.0
		Sfx.volume = Settings.volume
		Settings.save()), true)
	_row("Ambience", "The night itself: wind, distant machinery.", _slider(Settings.amb_vol * 100.0, 0, 100, 5, "%d", func(x): Settings.amb_vol = x / 100.0; Settings.save()), true)
	_row("Test", "Play a gunshot at this volume.", _btn("PLAY A SOUND", "ghost", func(): Sfx.shot(3)))

func _account() -> void:
	var name_l := UI.label(Game.callsign, 18, UI.GOLD, UI.display)
	var nb := HBoxContainer.new()
	nb.add_theme_constant_override("separation", 12)
	nb.add_child(name_l)
	nb.add_child(_btn("CHANGE", "ghost", func(): _rename(name_l)))
	_row("Callsign", "What everyone at your table sees.", nb)
	var key: String = Net.pubkey()
	var kb := HBoxContainer.new()
	kb.add_theme_constant_override("separation", 12)
	kb.add_child(UI.label(key.substr(0, 6) + "…" + key.substr(key.length() - 6), 14, UI.FG, UI.mono))
	kb.add_child(_btn("COPY", "ghost", func():
		DisplayServer.clipboard_set(key)
		UI.toast(self, "Session key copied")))
	_row("Session key", "Made on this phone. It signs your moves in free nights, so there are no popups.", kb)
	var w := Wallet.address
	_row("Wallet", "Needed only for staked nights. Connect it from the lobby." if w == "" else "Connected. Staked nights pay out to this wallet.", UI.label("NOT CONNECTED" if w == "" else w.substr(0, 4) + "…" + w.substr(w.length() - 4), 14, UI.DIM if w == "" else UI.GOLD, UI.mono))
	_row("Network", "This build plays on devnet only: no real money.", UI.label("SOLANA DEVNET · MAGICBLOCK TEE", 13, UI.FG, UI.mono))

func _rename(l: Label) -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.008, 0.01, 0.016, 0.82)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UI.glass(18, 24, Color(UI.GOLD, 0.4), Color(0.035, 0.04, 0.065, 0.97)))
	card.set_anchors_preset(Control.PRESET_CENTER_TOP)
	card.offset_left = -260
	card.offset_right = 260
	card.offset_top = 40
	dim.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	card.add_child(v)
	v.add_child(UI.label("YOUR CALLSIGN", 11, UI.GOLD, UI.mono))
	var ed := LineEdit.new()
	ed.text = Game.callsign
	ed.max_length = 12
	ed.custom_minimum_size = Vector2(0, 54)
	ed.add_theme_font_override("font", UI.display)
	ed.add_theme_font_size_override("font_size", 24)
	v.add_child(ed)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	var no := UI.button("CANCEL", "ghost", 14, func(): dim.queue_free())
	no.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	no.custom_minimum_size = Vector2(0, 50)
	row.add_child(no)
	var yes := UI.button("SAVE", "primary", 14, func():
		var t := ed.text.strip_edges().to_upper()
		if t != "":
			Game.callsign = t
			Game.save()
			l.text = t
		dim.queue_free())
	yes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	yes.custom_minimum_size = Vector2(0, 50)
	row.add_child(yes)
	ed.grab_focus()

func _about() -> void:
	_row("BLACKOUT", "The battle royale nobody can see. Not even the chain.", UI.label("v1.3 · DEVNET", 14, UI.GOLD, UI.mono))
	_row("The story", "Watch the opening cinematic again.", _btn("WATCH", "ghost", func(): Curtain.go("res://scenes/story.tscn")))
	_row("Source code", "The whole game is open source.", _btn("GITHUB", "ghost", func(): OS.shell_open("https://github.com/Anshv784/blackout-royale")))
	_row("Built for", "The Dev3pack University Hackathon.", _btn("DEV3PACK", "ghost", func(): OS.shell_open("https://app.dev3pack.xyz/")))
	_row("Powered by", "MagicBlock: private rollups, VRF and cranks.", _btn("MAGICBLOCK", "ghost", func(): OS.shell_open("https://www.magicblock.xyz/")))
	_row("Reset all settings", "Controls, graphics and sound back to how they started. Your callsign and look stay.", _btn("RESET", "danger", func():
		Settings.reset_all()
		Sfx.volume = Settings.volume
		UI.toast(self, "Settings reset")
		_show("about")))
