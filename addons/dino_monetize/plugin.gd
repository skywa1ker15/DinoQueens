@tool
extends EditorPlugin
## Packs the native bridge (android_plugin/) and the Google SDKs into Android exports.

var _export: EditorExportPlugin

func _enter_tree() -> void:
	_export = Export.new()
	add_export_plugin(_export)

func _exit_tree() -> void:
	remove_export_plugin(_export)
	_export = null

class Export extends EditorExportPlugin:
	func _get_name() -> String:
		return "DinoMonetize"

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformAndroid

	func _get_android_libraries(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		return PackedStringArray(["dino_monetize/bin/DinoMonetize-release.aar"])

	## Keep in step with android_plugin/build.gradle.
	func _get_android_dependencies(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		return PackedStringArray([
			"com.google.android.gms:play-services-ads:24.9.0",
			"com.google.android.ump:user-messaging-platform:3.2.0",
			"com.android.billingclient:billing:8.3.0",
		])

	func _get_android_manifest_application_element_contents(_platform: EditorExportPlatform, _debug: bool) -> String:
		var app_id := str(ProjectSettings.get_setting("monetize/admob_app_id", ""))
		return '<meta-data android:name="com.google.android.gms.ads.APPLICATION_ID" android:value="%s"/>\n' % app_id
