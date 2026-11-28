## The staked leaderboard, read from the chain (board3 on devnet), laid out like the web's
## (app/src/ui/Board.tsx) for a phone held sideways: the podium and the board's numbers on the
## left, the full table on the right, and where you stand along the bottom.
extends Control

const MEDAL := [Color("#ffd166"), Color("#cfd8e6"), Color("#d98c5f")]
const ADJ := ["SILENT", "HOLLOW", "NIGHT", "STATIC", "LOW", "COLD", "PALE", "DARK", "QUIET", "BLIND", "ASH", "IRON", "GREY", "LAST", "GHOST", "DEEP"]
const NOUN := ["FOX", "MOTH", "OWL", "LYNX", "CROW", "VIPER", "WOLF", "HARE", "RAVEN", "BAT", "HOUND", "ADDER", "SHRIKE", "JACKAL", "MANTIS", "SHADE"]

var left: VBoxContainer
var table: VBoxContainer
var foot: HBoxContainer
var all_row: Control
var tab_btns := {}

## the web's aliasFor: a stable callsign from a key (FNV-1a)
static func alias_for(key: String) -> String:
	var h := 2166136261
	for c in key.to_utf8_buffer():
		h = ((h ^ c) * 16777619) & 0xffffffff
	return "%s %s" % [ADJ[h % ADJ.size()], NOUN[(h >> 8) % NOUN.size()]]

static func short(k: String) -> String:
	return k.substr(0, 4) + "…" + k.substr(k.length() - 4)

func _ready() -> void:
	var v := Screen.frame(self, "LEADERBOARD", "STAKED NIGHTS ONLY · HUMANS ONLY · SETTLED ON SOLANA (DEVNET)")
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	v.add_child(tabs)
	tabs.visible = false
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 18)
	v.add_child(row)
	left = VBoxContainer.new()
	left.custom_minimum_size = Vector2(560, 0)
	left.add_theme_constant_override("separation", 14)
	row.add_child(left)
	var right := PanelContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(right)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 6)
	right.add_child(rv)
	rv.add_child(_head_row())
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rv.add_child(sc)
	table = VBoxContainer.new()
	table.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	table.add_theme_constant_override("separation", 4)
	sc.add_child(table)
	foot = HBoxContainer.new()
	foot.add_theme_constant_override("separation", 14)
	all_row = row
	for it in [["all", "ALL TIME"]]:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.text = it[1]
		b.custom_minimum_size = Vector2(200, 44)
		b.add_theme_font_override("font", UI.display)
		b.add_theme_font_size_override("font_size", 15)
		var id: String = it[0]
		b.pressed.connect(func(): _tab(id))
		UI.pressable(b)
		tabs.add_child(b)
		tab_btns[id] = b
	_tab("all")
	v.add_child(foot)
	var loading := UI.label("Reading the board from Solana…", 14, UI.DIM)
	table.add_child(loading)
	_load()

func _load() -> void:
	var r: Array = await Net.req("board", [])
	if not is_inside_tree():
		return
	for c in table.get_children():
		c.queue_free()
	if not r[0]:
		table.add_child(UI.label("Couldn't reach Solana devnet. Try again in a moment.", 14, UI.RED))
		return
	var rows: Array = r[1]
	var mine := {Net.pubkey(): true}
	if Wallet.address != "":
		mine[Wallet.address] = true
	_left(rows, mine)
	var my_idx := -1
	for i in rows.size():
		var e: Dictionary = rows[i]
		if mine.has(e["key"]):
			my_idx = i
		table.add_child(_row(i, e, mine.has(e["key"])))
	if rows.is_empty():
		var l := UI.label("Nobody on the board yet. Win a staked night to take #1, and the pot.", 14, UI.DIM)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		table.add_child(l)
	_foot(rows, my_idx)

func _name(e: Dictionary) -> String:
	return e["name"] if String(e["name"]) != "" else alias_for(e["key"])

# ------------------------------------------------------------------ left: numbers + podium

func _left(rows: Array, mine: Dictionary) -> void:
	var won := 0.0
	var nights := 0
	for e in rows:
		won += float(e["earned"]) / 1e9
		nights += int(e["games"])
	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 10)
	left.add_child(stats)
	for s in [[str(rows.size()) if rows.size() > 0 else "—", "STAKERS RANKED"], ["%.2f" % won if won > 0 else "—", "SOL WON"], [str(nights) if nights > 0 else "—", "SEATS PLAYED"]]:
		var p := PanelContainer.new()
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var pv := VBoxContainer.new()
		pv.add_theme_constant_override("separation", 0)
		p.add_child(pv)
		pv.add_child(UI.label(s[0], 26, UI.FG, UI.display))
		pv.add_child(UI.label(s[1], 10, UI.DIM, UI.mono))
		stats.add_child(p)
	# only winners stand on the podium
	var podium := rows.filter(func(e): return int(e["wins"]) > 0 or int(e["earned"]) > 0).slice(0, 3)
	var pod := HBoxContainer.new()
	pod.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pod.alignment = BoxContainer.ALIGNMENT_CENTER
	pod.add_theme_constant_override("separation", 8)
	left.add_child(pod)
	for i in [1, 0, 2]:
		pod.add_child(_pod(i, podium[i] if i < podium.size() else {}, i < podium.size() and mine.has(podium[i]["key"])))
	if podium.is_empty():
		var t := UI.label("The throne is empty. The first winner takes #1, and the pot.", 13, UI.DIM)
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		left.add_child(t)

## one place on the podium: the winner standing on a step, the step's height by rank, a medal
## crest, a soft glow behind first place
func _pod(i: int, e: Dictionary, me: bool) -> Control:
	var col: Color = MEDAL[i]
	var dim := e.is_empty()
	var colw := VBoxContainer.new()
	colw.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	colw.alignment = BoxContainer.ALIGNMENT_END
	colw.add_theme_constant_override("separation", 0)
	# the winner: crest, name, numbers
	var top := Control.new()
	top.custom_minimum_size = Vector2(0, 140 if i == 0 else 122)
	var t0 := Time.get_ticks_msec()
	top.draw.connect(func():
		var w := top.size.x
		var c := Vector2(w / 2, 46 if i == 0 else 40)
		if i == 0 and not dim:
			# a slow pulsing glow behind the champion
			var k := 0.5 + 0.5 * sin((Time.get_ticks_msec() - t0) / 700.0)
			for r in [70, 52, 36]:
				top.draw_circle(c, r, Color(col, (0.05 + 0.04 * k) * (70.0 / r) * 0.5))
		var r := 34.0 if i == 0 else 28.0
		var cc := Color(col, 0.35) if dim else col
		var pts := PackedVector2Array()
		for k2 in 6:
			var a := -PI / 2 + k2 * TAU / 6
			pts.append(c + Vector2(cos(a), sin(a)) * r)
		top.draw_colored_polygon(pts, Color(cc, 0.22))
		pts.append(pts[0])
		top.draw_polyline(pts, cc, 3.0, true)
		if i == 0 and not dim:
			# a little crown over first place
			var cr := PackedVector2Array([c + Vector2(-16, -r - 6), c + Vector2(-16, -r - 20), c + Vector2(-8, -r - 12), c + Vector2(0, -r - 24), c + Vector2(8, -r - 12), c + Vector2(16, -r - 20), c + Vector2(16, -r - 6)])
			top.draw_colored_polygon(cr, col)
		var t: String = ["I", "II", "III"][i]
		var fs := 28 if i == 0 else 22
		var tw := UI.display.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		top.draw_string(UI.display, c + Vector2(-tw / 2, fs * 0.36), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, cc)
		var nm := "?" if dim else _name(e)
		var nfs := 18 if i == 0 else 15
		var nw := minf(UI.display.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x, w - 8)
		top.draw_string(UI.display, Vector2((w - nw) / 2, c.y + r + 26), nm, HORIZONTAL_ALIGNMENT_LEFT, w - 8, nfs, UI.FG if not dim else UI.DIM)
		var sub := "unclaimed" if dim else short(e["key"])
		var sw := UI.mono.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		top.draw_string(UI.mono, Vector2((w - sw) / 2, c.y + r + 44), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, UI.DIM))
	if i == 0 and not dim:
		var tw2 := create_tween().set_loops()
		tw2.tween_callback(top.queue_redraw).set_delay(0.05)
		top.tree_exiting.connect(func(): tw2.kill())
	colw.add_child(top)
	if me:
		var y := UI.label("YOU", 11, Color("#141006"), UI.display)
		y.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		y.add_theme_stylebox_override("normal", UI.box(UI.GOLD, Color(0, 0, 0, 0), 4, 2))
		y.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		colw.add_child(y)
	# the step
	var step := PanelContainer.new()
	step.custom_minimum_size = Vector2(0, [118, 92, 76][i])
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(col, 0.16 if not dim else 0.05)
	sb.border_color = Color(col, 0.8 if not dim else 0.25)
	sb.border_width_top = 3
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.corner_radius_top_left = 10
	sb.corner_radius_top_right = 10
	sb.content_margin_top = 10
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	step.add_theme_stylebox_override("panel", sb)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 2)
	step.add_child(sv)
	var rank := UI.label(str(i + 1), 40 if i == 0 else 32, Color(col, 0.9 if not dim else 0.3), UI.display)
	rank.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sv.add_child(rank)
	if not dim:
		var wins := int(e["wins"])
		var st := UI.label("%d %s" % [wins, "WIN" if wins == 1 else "WINS"], 12, UI.FG, UI.mono)
		st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sv.add_child(st)
		var sol := UI.label("%.2f SOL" % (float(e["earned"]) / 1e9), 13, col, UI.display)
		sol.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sv.add_child(sol)
	colw.add_child(step)
	return colw

# ------------------------------------------------------------------ right: the table

const COLS := [["#", 44], ["SURVIVOR", -1], ["WINS", 64], ["SOL WON", 90], ["KILLS", 64], ["NIGHTS", 70], ["WIN RATE", 130]]

func _cell(text: String, w: int, size: int, color: Color, font: Font, align := HORIZONTAL_ALIGNMENT_RIGHT) -> Label:
	var l := UI.label(text, size, color, font)
	if w > 0:
		l.custom_minimum_size = Vector2(w, 0)
	else:
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		align = HORIZONTAL_ALIGNMENT_LEFT
	l.horizontal_alignment = align
	l.clip_text = true
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return l

func _head_row() -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 12)
	pad.add_theme_constant_override("margin_right", 12)
	pad.add_child(h)
	for c in COLS:
		h.add_child(_cell(c[0], c[1], 10, UI.DIM, UI.mono, HORIZONTAL_ALIGNMENT_LEFT if c[0] == "#" else HORIZONTAL_ALIGNMENT_RIGHT))
	return pad

func _row(i: int, e: Dictionary, me: bool) -> Control:
	var p := PanelContainer.new()
	var bg := Color(1, 0.82, 0.4, 0.1) if me else (Color(1, 1, 1, 0.035) if i % 2 == 0 else Color(1, 1, 1, 0.015))
	p.add_theme_stylebox_override("panel", UI.box(bg, Color(UI.GOLD, 0.6) if me else Color(0, 0, 0, 0), 10, 10))
	p.custom_minimum_size = Vector2(0, 52)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	p.add_child(h)
	h.add_child(_cell(str(i + 1), 44, 18, MEDAL[i] if i < 3 else UI.DIM, UI.display, HORIZONTAL_ALIGNMENT_LEFT))
	var nv := VBoxContainer.new()
	nv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nv.add_theme_constant_override("separation", -2)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	var nm := UI.label(_name(e), 15, UI.FG, UI.semi)
	top.add_child(nm)
	if me:
		top.add_child(UI.label("YOU", 10, UI.GOLD, UI.mono))
	nv.add_child(top)
	nv.add_child(UI.label(short(e["key"]), 10, UI.DIM, UI.mono))
	h.add_child(nv)
	var games := int(e["games"])
	var rate := roundi(100.0 * int(e["wins"]) / games) if games > 0 else 0
	h.add_child(_cell(str(int(e["wins"])), 64, 15, UI.FG, UI.display))
	h.add_child(_cell("%.2f" % (float(e["earned"]) / 1e9), 90, 15, UI.GOLD, UI.display))
	h.add_child(_cell(str(int(e["kills"])), 64, 14, UI.FG, UI.mono))
	h.add_child(_cell(str(games), 70, 14, UI.FG, UI.mono))
	var rc := HBoxContainer.new()
	rc.custom_minimum_size = Vector2(130, 0)
	rc.add_theme_constant_override("separation", 8)
	var track := Panel.new()
	track.custom_minimum_size = Vector2(70, 6)
	track.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	track.add_theme_stylebox_override("panel", UI.box(Color(1, 1, 1, 0.1), Color(0, 0, 0, 0), 3, 0))
	var fill := Panel.new()
	fill.add_theme_stylebox_override("panel", UI.box(UI.GOLD, Color(0, 0, 0, 0), 3, 0))
	fill.anchor_bottom = 1.0
	fill.anchor_right = clampf(rate / 100.0, 0.0, 1.0)
	track.add_child(fill)
	rc.add_child(track)
	rc.add_child(_cell("%d%%" % rate, 50, 12, UI.DIM, UI.mono))
	h.add_child(rc)
	return p

# ------------------------------------------------------------------ foot: where you stand

func _foot(rows: Array, my_idx: int) -> void:
	var t := UI.label("", 14, UI.FG, UI.body)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if my_idx < 0:
		t.text = ("You're not on the board yet. Win a staked night to get on it." if rows.size() > 0 else "Be the first.")
	else:
		t.text = "You're #%d of %d." % [my_idx + 1, rows.size()]
	foot.add_child(t)
	var b := UI.button("PLAY A STAKED NIGHT" if my_idx < 0 else "CLIMB HIGHER", "primary", 15, func():
		Curtain.go("res://scenes/stakes.tscn" if my_idx < 0 else "res://scenes/home.tscn"))
	b.custom_minimum_size = Vector2(260, 50)
	foot.add_child(b)

func _tab(_id: String) -> void:
	all_row.visible = true
	foot.visible = true
