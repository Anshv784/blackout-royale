## How BLACKOUT works, in two tabs:
##   THE NIGHT       how to play: light, sound, the zone, loot, cover, winning
##   UNDER THE HOOD  the web's How page (app/src/ui/How.tsx): the numbers, every MagicBlock
##                   building block, one night end to end, and who can read what
extends Control

const NIGHT := [
	["target", "Last one standing", "Eight operators, one dark map, five minutes. Be the last one alive when the zone closes."],
	["scope", "A light is a target", "Your flashlight shows you the way, and shows everyone where you are. Switch it off and move by memory."],
	["fire", "Every shot is a flare", "Firing lights you up for a moment. Shoot only when it counts."],
	["sound", "Listen", "Footsteps and gunfire show up as pings around you. So do yours."],
	["crouch", "Crouch and go prone", "Crouching is quiet. Prone in the Meadow's long grass, you're almost invisible."],
	["map", "The zone closes", "The safe circle shrinks in steps. Outside it you lose health every second. The clock shows when it moves."],
	["gadget", "Loot", "Crates hold medkits, armour, flares and better guns. VRF decides what's where, so nobody can rig it."],
	["lock", "Nobody can see you", "Not other players, not the RPC, not us. Your position is sealed until the lights come on."],
	["how", "Lights on", "When the night ends everything is revealed: replay every move and verify the result yourself."],
]
const BLOCKS := [
	["Private Ephemeral Rollup", "#a64dff", "The whole match (physics, bullets, bots, vision) runs on MagicBlock's TEE validator, a Solana runtime inside an Intel TDX enclave.", "delegate_room", "Every position is public state. Fog of war is impossible on-chain."],
	["Ephemeral permissions", "#ffd166", "Each account has its own reader list. The World has zero readers, each View exactly one (its seat's key), the Room everyone.", "join · kick · finish → UpdateEphemeralPermissionCpi", "Anyone with RPC access reads everything."],
	["Ephemeral accounts", "#ef476f", "World, 8 Views and a 5-chunk flight recorder exist only inside the rollup. The room sponsors their rent.", "setup_core · setup_view · setup_rec", "Over 50 KB of per-match state would need rent deposits."],
	["Crank", "#06d6a0", "A scheduled task calls tick() every 50 ms: 20 simulation steps a second, no game server anywhere.", "start_match → ScheduleCrankCpi(50 ms)", "Someone would have to run a server."],
	["VRF", "#c77dff", "One verifiable seed rolls spawns, loot, bot behaviour and every zone centre, sealed until lights-on.", "start_match → on_seed", "The host could pick spawns, or players predict the zone."],
	["Magic Action", "#4cc9f0", "When the room commits back to Solana, settle() runs: it pays the staked pot and writes the leaderboard.", "finish → commit + settle", "Payouts would need a trusted relayer."],
	["Gasless session keys", "#ff8c42", "This phone makes a key with 0 SOL. Every move, shot and heartbeat is signed silently, no popup mid-match.", "input × ~20/s", "A wallet popup for every step."],
	["Delegation & commit", "#8ecae6", "Rooms live on Solana, are delegated to the TEE for play, and committed back after each night.", "create_room · delegate_room · finish", "Results would stay stuck in the rollup."],
]
const TIMELINE := [
	["SOLANA", "A table is built", "Room created on Solana and delegated to the TEE validator."],
	["TEE", "Sealed rooms inside", "World, View and Recorder accounts, each with its own reader list."],
	["TEE", "Players sit down", "Joining makes your View readable by your session key only."],
	["SOLANA", "Staked nights only", "Your wallet pays the stake into the room's bank."],
	["TEE", "VRF rolls the night", "Spawns, loot and the zone plan come from the sealed seed."],
	["TEE", "20 ticks a second", "The crank runs the night and writes each seat only what its light hits."],
	["TEE", "Lights on", "World and Recorder flip to public: anyone can replay and verify."],
	["SOLANA", "Magic Action settles", "The pot goes to the winner and the leaderboard updates on L1."],
]
const MATRIX := [
	["The room: names, alive count, kill feed, zone", [true, true, true, true]],
	["Your view: you, plus what your flashlight hits", [true, false, false, true]],
	["The World: every position, bullet and crate", [false, false, false, true]],
	["The VRF seed and future zone circles", [false, false, false, true]],
	["The flight recorder (the replay)", [false, false, false, true]],
]

var tabs: HBoxContainer
var body: VBoxContainer
var tab := "night"

func _ready() -> void:
	var v := Screen.frame(self, "HOW IT WORKS", "8 PLAYERS · 5 MINUTES · NOBODY CAN SEE YOU")
	tabs = HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	v.add_child(tabs)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	sc.add_child(body)
	_set_tab("night")

func _set_tab(t: String) -> void:
	tab = t
	for c in tabs.get_children():
		c.queue_free()
	for it in [["night", "THE NIGHT", "play"], ["hood", "UNDER THE HOOD", "lock"]]:
		var on: bool = it[0] == t
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(230, 48)
		var sb := UI.box(Color(1, 0.82, 0.4, 0.95) if on else Color(0.03, 0.035, 0.055, 0.85), UI.GOLD if on else Color(1, 1, 1, 0.12), 6, 10)
		sb.skew = Vector2(0.18, 0)
		sb.set_border_width_all(1)
		for st in ["normal", "hover", "focus", "pressed"]:
			b.add_theme_stylebox_override(st, sb)
		var h := HBoxContainer.new()
		h.set_anchors_preset(Control.PRESET_FULL_RECT)
		h.alignment = BoxContainer.ALIGNMENT_CENTER
		h.add_theme_constant_override("separation", 10)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(h)
		var ink := Color("#141006") if on else UI.FG
		var ic := UI.icon(it[2], 18, ink)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(ic)
		var l := UI.label(it[1], 15, ink, UI.display)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(l)
		var id: String = it[0]
		b.pressed.connect(func():
			if Settings.haptics: Input.vibrate_handheld(6)
			_set_tab(id))
		UI.pressable(b)
		tabs.add_child(b)
	for c in body.get_children():
		c.queue_free()
	if t == "night":
		_night()
	else:
		_hood()

func _wrap(text: String, size: int, color: Color, font: Font = null) -> Label:
	var l := UI.label(text, size, color, font if font else UI.body)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

func _section(title: String, sub: String) -> void:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.add_child(UI.label(title, 22, UI.FG, UI.display))
	if sub != "":
		v.add_child(_wrap(sub, 13, UI.DIM))
	body.add_child(v)

# ------------------------------------------------------------------ the night

func _night() -> void:
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 12)
	body.add_child(g)
	for it in NIGHT:
		var p := PanelContainer.new()
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p.custom_minimum_size = Vector2(0, 150)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 14)
		p.add_child(h)
		var badge := PanelContainer.new()
		badge.add_theme_stylebox_override("panel", UI.box(Color(1, 0.82, 0.4, 0.12), Color(1, 0.82, 0.4, 0.4), 12, 10))
		badge.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		badge.add_child(UI.icon(it[0], 28, UI.GOLD))
		h.add_child(badge)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_theme_constant_override("separation", 4)
		h.add_child(v)
		v.add_child(UI.label(it[1], 17, UI.FG, UI.display))
		v.add_child(_wrap(it[2], 13, Color("#b9c1d6")))
		g.add_child(p)
	var cta := HBoxContainer.new()
	cta.add_theme_constant_override("separation", 12)
	body.add_child(cta)
	var t := _wrap("The best way to learn is a practice night: offline, against bots, nothing at stake.", 14, UI.FG)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cta.add_child(t)
	var b := UI.button("PRACTICE NOW", "primary", 15, func():
		Game.practice = true
		Game.map_choice = 0
		Game.bots = 1
		Curtain.go("res://scenes/night.tscn"))
	b.custom_minimum_size = Vector2(220, 52)
	cta.add_child(b)

# ------------------------------------------------------------------ under the hood

func _hood() -> void:
	var hero := VBoxContainer.new()
	hero.add_theme_constant_override("separation", 6)
	body.add_child(hero)
	hero.add_child(UI.label("BUILT ON MAGICBLOCK · 8 BUILDING BLOCKS · DEVNET", 11, UI.GOLD, UI.mono))
	var h1 := RichTextLabel.new()
	h1.bbcode_enabled = true
	h1.fit_content = true
	h1.scroll_active = false
	h1.add_theme_font_override("normal_font", UI.display)
	h1.add_theme_font_size_override("normal_font_size", 30)
	h1.text = "Fog of war that [color=#ffd166]the chain itself[/color] can't break."
	hero.add_child(h1)
	hero.add_child(_wrap("On a normal blockchain every account is public, so a wallhack is just an RPC call. BLACKOUT runs each night inside a MagicBlock Private Ephemeral Rollup, and decides account by account who may read what. Not even we can see where you are.", 14, Color("#b9c1d6")))
	var nums := HBoxContainer.new()
	nums.add_theme_constant_override("separation", 10)
	body.add_child(nums)
	for n in [["20", "ticks / second, on-chain"], ["0", "game servers"], ["0 SOL", "to play a free night"], ["8", "private views per match"]]:
		var p := PanelContainer.new()
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var pv := VBoxContainer.new()
		pv.add_theme_constant_override("separation", 0)
		p.add_child(pv)
		pv.add_child(UI.label(n[0], 30, UI.GOLD, UI.display))
		pv.add_child(UI.label(n[1], 11, UI.DIM, UI.mono))
		nums.add_child(p)
	_section("Every building block, doing real work", "Take any one of these out and the game stops working.")
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 12)
	body.add_child(g)
	for b in BLOCKS:
		var tone := Color(b[1])
		var p := PanelContainer.new()
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var sb := UI.glass(14, 16, Color(tone, 0.45), Color(0.03, 0.035, 0.055, 0.88))
		sb.border_width_left = 4
		p.add_theme_stylebox_override("panel", sb)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 6)
		p.add_child(v)
		v.add_child(UI.label(b[0], 17, tone, UI.display))
		v.add_child(_wrap(b[2], 13, Color("#c9d0e0")))
		var code := UI.label(b[3], 11, UI.DIM, UI.mono)
		code.add_theme_stylebox_override("normal", UI.box(Color(1, 1, 1, 0.04), Color(0, 0, 0, 0), 6, 6))
		code.clip_text = true
		v.add_child(code)
		v.add_child(_wrap("Without it: " + b[4], 12, UI.DIM))
		g.add_child(p)
	_section("One night, end to end", "Gold steps happen on Solana. Purple steps happen inside the TEE rollup.")
	var tl := GridContainer.new()
	tl.columns = 4
	tl.add_theme_constant_override("h_separation", 10)
	tl.add_theme_constant_override("v_separation", 10)
	body.add_child(tl)
	for i in TIMELINE.size():
		var t: Array = TIMELINE[i]
		var tone := UI.GOLD if t[0] == "SOLANA" else Color("#c58bff")
		var p := PanelContainer.new()
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p.add_theme_stylebox_override("panel", UI.glass(14, 14, Color(tone, 0.4), Color(0.03, 0.035, 0.055, 0.88)))
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 4)
		p.add_child(v)
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 8)
		var num := UI.label(str(i + 1), 13, Color("#141006"), UI.display)
		num.custom_minimum_size = Vector2(26, 26)
		num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		num.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		num.add_theme_stylebox_override("normal", UI.box(tone, Color(0, 0, 0, 0), 13, 0))
		top.add_child(num)
		var lay := UI.label(t[0], 10, tone, UI.mono)
		lay.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(lay)
		v.add_child(top)
		v.add_child(UI.label(t[1], 15, UI.FG, UI.display))
		v.add_child(_wrap(t[2], 12, UI.DIM))
		tl.add_child(p)
	_section("Who can read what", "Enforced by the TEE validator's permission checks on every read.")
	var mx := PanelContainer.new()
	body.add_child(mx)
	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", 6)
	mx.add_child(mv)
	var head := HBoxContainer.new()
	var hl := UI.label("", 11, UI.DIM, UI.mono)
	hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(hl)
	for c in ["YOU", "OTHER PLAYERS", "SPECTATORS · RPC", "AFTER LIGHTS-ON"]:
		var l := UI.label(c, 10, UI.DIM, UI.mono)
		l.custom_minimum_size = Vector2(150, 0)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		head.add_child(l)
	mv.add_child(head)
	for row in MATRIX:
		var h := HBoxContainer.new()
		h.custom_minimum_size = Vector2(0, 38)
		var l := UI.label(row[0], 14, UI.FG, UI.body)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(l)
		for ok in row[1]:
			var m := UI.label("✓" if ok else "✕", 18, Color("#4dff9a") if ok else Color("#ff5d73"), UI.display)
			m.custom_minimum_size = Vector2(150, 0)
			m.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			m.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(m)
		mv.add_child(h)
	body.add_child(_wrap("No ghosting: when you die your view is emptied, so dead players can't call out positions. Bots follow the same vision rules, inside the TEE.", 12, UI.DIM))
