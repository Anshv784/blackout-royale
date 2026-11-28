## The chain, for the game: one session key kept on this phone (user://session.key, like the
## browser's), requests that answer later, and live room / view streams. Devnet only.
extends Node

signal room_changed(room: Dictionary)
signal view_changed(view: Dictionary)

const PUBLIC_ROOMS := [1, 2, 3, 4, 6, 13]
const PRIVATE_ROOMS := [7, 8, 9, 10]
const STAKED_ROOMS := [11, 12]
const KEY_PATH := "user://session.key"

var core := NetCore.new()
var waiting := {} # request id -> Callable(ok, data)
var logged_in := false

func _ready() -> void:
	var f := FileAccess.open(KEY_PATH, FileAccess.READ)
	if f:
		core.use_seed(f.get_as_text().strip_edges())
	else:
		var w := FileAccess.open(KEY_PATH, FileAccess.WRITE)
		w.store_string(core.seed_hex())
	call_req("login", [], func(ok, _d): logged_in = ok)

func pubkey() -> String:
	return core.pubkey()

## run a request; `done(ok, data)` is called on the main thread when it finishes
func call_req(kind: String, args: Array, done := Callable()) -> void:
	var id: int = core.request(kind, args)
	if done.is_valid():
		waiting[id] = done

## await-able version: var r = await Net.req("rooms", [1, 2]); r[0] ok, r[1] data
func req(kind: String, args: Array) -> Array:
	# closures copy plain locals, so the answer goes into an array (shared by reference)
	var box := [null]
	call_req(kind, args, func(ok, data): box[0] = [ok, data])
	while box[0] == null:
		await get_tree().process_frame
	return box[0]

## send instructions to the rollup and wait for them to land
func send(ixs: Array) -> Array:
	return await req("send", ixs)

## send and don't wait (heartbeats, finish, reset)
func fire(ixs: Array) -> void:
	call_req("send_fast", ixs)

func _process(_dt: float) -> void:
	for ev in core.poll():
		match ev[0]:
			"done":
				var cb: Callable = waiting.get(ev[1], Callable())
				waiting.erase(ev[1])
				if cb.is_valid():
					cb.call(ev[2], ev[3])
			"room":
				room_changed.emit(ev[1])
			"view":
				view_changed.emit(ev[1])

var watching := -1
func watch_room_for(room: int) -> void:
	if room != watching:
		watching = room
		core.watch_room(room)
