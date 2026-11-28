## Finding and taking a room, the same rules as the web (game/rooms.ts): quick play sits you in the
## busiest open public lobby, or claims a free one; private rooms have a code.
extends Node

const READY_ALL := 1 | (0b11111 << 1) | (0xff << 8)
const STALE_SLOTS := 4500 # devnet: 45 s of rollup slots
const ST_LOBBY := 0

func humans_live(r: Dictionary, slot: int) -> int:
	var n := 0
	for s in r["seats"]:
		if not s["empty"] and not s["bot"] and (slot - int(s["last_seen"])) <= STALE_SLOTS:
			n += 1
	return n

func host_here(r: Dictionary, slot: int) -> bool:
	for s in r["seats"]:
		if not s["empty"] and not s["bot"] and s["key"] == r["host"]:
			return (slot - int(s["last_seen"])) <= STALE_SLOTS
	return false

func my_seat(r: Dictionary) -> int:
	var me := Net.pubkey()
	for i in r["seats"].size():
		if r["seats"][i]["key"] == me:
			return i
	return -1

func first_empty(r: Dictionary) -> int:
	for i in int(r["max_players"]):
		if r["seats"][i]["empty"]:
			return i
	return -1

func _join_args(room: int, seat: int, code: int) -> Array:
	return ["join", room, seat, Game.callsign, "", code, Game.look_bytes()]

## returns [ok, room_id or error text]
func quick_play() -> Array:
	print("quick_play: fetching rooms")
	var got: Array = await Net.req("rooms", PUBLIC_ROOMS_LIST())
	print("quick_play: rooms ", got[0], " ", (got[1].size() if got[0] else got[1]))
	var sl: Array = await Net.req("slot", [])
	print("quick_play: slot ", sl)
	if not got[0] or not sl[0]:
		return [false, "Can't reach the game server. Check your connection."]
	var slot: int = sl[1]
	var rooms: Array = got[1]
	# already seated somewhere: go back to it
	for r in rooms:
		if my_seat(r) >= 0:
			return [true, int(r["id"])]
	var open := rooms.filter(func(r): return int(r["status"]) == ST_LOBBY and not r["unlisted"] and int(r["stake"]) == 0 and host_here(r, slot) and first_empty(r) >= 0)
	open.sort_custom(func(a, b): return humans_live(a, slot) > humans_live(b, slot))
	for r in open:
		var res: Array = await Net.send([_join_args(int(r["id"]), first_empty(r), 0)])
		if res[0]:
			return [true, int(r["id"])]
	return await create(false)

func PUBLIC_ROOMS_LIST() -> Array:
	return Net.PUBLIC_ROOMS

## claim a free room and sit as host. Private rooms get a 6-digit code.
func create(unlisted: bool) -> Array:
	var ids: Array = Net.PRIVATE_ROOMS if unlisted else Net.PUBLIC_ROOMS
	var got: Array = await Net.req("rooms", ids)
	var sl: Array = await Net.req("slot", [])
	if not got[0] or not sl[0]:
		return [false, "Can't reach the game server. Check your connection."]
	var slot: int = sl[1]
	var free: Array = got[1].filter(func(r): return int(r["status"]) == ST_LOBBY and int(r["ready_mask"]) == READY_ALL and int(r["stake"]) == 0 and (humans_live(r, slot) == 0 or not host_here(r, slot)))
	if free.is_empty():
		return [false, "Every %s room is in use right now. Try again in a minute." % ("private" if unlisted else "public")]
	free.shuffle()
	var code := (randi() % 900000 + 100000) if unlisted else 0
	var last := ""
	for r in free.slice(0, 3):
		var res: Array = await Net.send([["claim_join", int(r["id"]), 4, 1 if unlisted else 0, code, Game.callsign, "", Game.look_bytes()]])
		if res[0]:
			Game.room_code = code
			return [true, int(r["id"])]
		last = str(res[1])
	return [false, "Couldn't open a room: " + last]

func join_code(code: int) -> Array:
	var got: Array = await Net.req("rooms", Net.PRIVATE_ROOMS)
	if not got[0]:
		return [false, "Can't reach the game server."]
	for r in got[1]:
		if int(r["private_code"]) == code and int(r["status"]) == ST_LOBBY:
			var seat := first_empty(r)
			if seat < 0:
				return [false, "That room is full."]
			var res: Array = await Net.send([_join_args(int(r["id"]), seat, code)])
			return [true, int(r["id"])] if res[0] else [false, "Couldn't join: " + str(res[1])]
	return [false, "No open room with that code. Check it with the host."]
