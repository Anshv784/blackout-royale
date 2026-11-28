## Staked tables (devnet SOL in this build): every staker pays the same stake, the winner takes the
## whole pot (no fee), paid by the program straight to their wallet. No host, no bots.
extends Control

var list: VBoxContainer
var busy := false

func _ready() -> void:
	var v := Screen.frame(self, "STAKED NIGHTS")
	var note := UI.label("DEVNET SOL ONLY IN THIS BUILD · NO REAL MONEY · YOUR WALLET PAYS THE STAKE AND THE TICKET'S RENT", 10, UI.DIM, UI.mono)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(note)
	list = Screen.scroll(v)
	if Wallet.address == "":
		var c := UI.button("CONNECT A PHONE WALLET", "primary", 18, func(): Wallet.connect_wallet(self))
		c.custom_minimum_size = Vector2(0, 60)
		list.add_child(c)
		Wallet.changed.connect(func(_a): get_tree().reload_current_scene())
	var r: Array = await Net.req("rooms", Net.STAKED_ROOMS)
	if not r[0]:
		list.add_child(UI.label("Couldn't load the tables: " + str(r[1]).substr(0, 80), 13, UI.RED))
		return
	for room in r[1]:
		var seated := 0
		for s in room["seats"]:
			if not s["empty"]:
				seated += 1
		var card := PanelContainer.new()
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 16)
		card.add_child(h)
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(col)
		col.add_child(UI.label("%.2f SOL TABLE" % (float(room["stake"]) / 1e9), 20, UI.GOLD, UI.display))
		col.add_child(UI.label("%d / %d seated · pot %.3f SOL · %s" % [seated, int(room["max_players"]), float(room["pot"]) / 1e9, ["open", "seeding", "countdown", "live", "ending", "lights on"][int(room["status"])]], 12, UI.DIM, UI.mono))
		var sit := UI.button("TAKE A SEAT", "primary", 15, func(): _sit(room))
		sit.disabled = Wallet.address == "" or int(room["status"]) != 0
		h.add_child(sit)
		list.add_child(card)

func _sit(room: Dictionary) -> void:
	if busy: return
	busy = true
	var id := int(room["id"])
	UI.toast(self, "Preparing your ticket…")
	var t: Array = await Net.req("stake_tx", [id, Wallet.address])
	if not t[0]:
		busy = false
		UI.toast(self, str(t[1]).substr(0, 100))
		return
	var info: Dictionary = JSON.parse_string(t[1])
	var m := int(info["match"])
	if not info.get("have", false):
		var signed: Array = await Wallet.sign_tx(info["tx"])
		if not signed[0]:
			busy = false
			UI.toast(self, "Not signed: " + str(signed[1]).substr(0, 80))
			return
		UI.toast(self, "Buying your ticket on Solana…")
		var sent: Array = await Net.req("send_base", [signed[1]])
		if not sent[0]:
			busy = false
			UI.toast(self, str(sent[1]).substr(0, 100))
			return
	var seat := Rooms.first_empty(room)
	var j: Array = await Net.send([["join", id, seat, Game.callsign, Wallet.address, 0, Game.look_bytes(), m]])
	busy = false
	if not j[0]:
		UI.toast(self, "Couldn't sit: " + str(j[1]).substr(0, 90) + " (your ticket carries over)")
		return
	Game.room_id = id
	Curtain.go("res://scenes/room.tscn")
