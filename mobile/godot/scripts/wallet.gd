## Your Solana wallet. On Android it's the phone wallet (Phantom, Solflare, Seed Vault) through the
## Mobile Wallet Adapter plugin (android-plugin/); elsewhere there's none, and you play as a guest.
## The game itself never needs it: free nights run on the session key.
extends Node

signal changed(address: String)

var address := ""
var plugin: Object

func _ready() -> void:
	if Engine.has_singleton("BlackoutWallet"):
		plugin = Engine.get_singleton("BlackoutWallet")
		plugin.connect("connected", func(addr): address = addr; changed.emit(addr))
		plugin.connect("failed", func(msg): _last_error = msg; _answer = [false, msg])
		plugin.connect("signed_transaction", func(b64): _answer = [true, b64])
		plugin.connect("signed_message", func(sig): _answer = [true, sig])

var _last_error := ""

func available() -> bool:
	return plugin != null

## `toast_on`: where to say why, if it can't connect here
func connect_wallet(toast_on: Control) -> void:
	if plugin == null:
		UI.toast(toast_on, "Phone wallets connect on Android (Phantom, Solflare, Seed Vault)")
		return
	plugin.call("connect_wallet", "devnet")

var _answer = null

## ask the phone wallet to sign a transaction (base64); returns [ok, signed base64 or error]
func sign_tx(b64: String) -> Array:
	if plugin == null:
		return [false, "Phone wallets sign on Android"]
	_answer = null
	plugin.call("sign_transaction", b64)
	while _answer == null:
		await get_tree().process_frame
	return _answer
