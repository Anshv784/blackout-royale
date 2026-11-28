@tool
extends EditorPlugin

## Packs the Kotlin wallet plugin (android-plugin/) and Solana Mobile's MWA client into the
## Android build.
var exporter: AndroidExport

func _enter_tree() -> void:
	exporter = AndroidExport.new()
	add_export_plugin(exporter)

func _exit_tree() -> void:
	remove_export_plugin(exporter)
	exporter = null

class AndroidExport extends EditorExportPlugin:
	func _get_name() -> String:
		return "BlackoutWallet"
	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformAndroid
	func _get_android_libraries(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		return PackedStringArray(["blackout_wallet/bin/blackout-wallet.aar"])
	func _get_android_dependencies(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		return PackedStringArray([
			"com.solanamobile:mobile-wallet-adapter-clientlib-ktx:2.0.3",
			"org.jetbrains.kotlinx:kotlinx-coroutines-android:1.8.1",
			"androidx.activity:activity-ktx:1.9.3",
		])
