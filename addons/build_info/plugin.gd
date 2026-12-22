@tool
extends EditorPlugin

## Editor plugin that registers `_BuildInfoExportPlugin` so every export
## (Editor UI or headless CLI) automatically stamps `res://build_info.json`
## with the build number + date and bumps Android `version/code` for the next build.

var _export_plugin: EditorExportPlugin = null


func _enter_tree() -> void:
	_export_plugin = _BuildInfoExportPlugin.new()
	add_export_plugin(_export_plugin)


func _exit_tree() -> void:
	if _export_plugin != null:
		remove_export_plugin(_export_plugin)
		_export_plugin = null


class _BuildInfoExportPlugin extends EditorExportPlugin:
	const BUILD_INFO_PATH: String = "res://build_info.json"
	const PRESETS_PATH: String = "res://export_presets.cfg"

	var _exported_preset_name: String = ""
	var _exported_build_code: int = 0
	var _is_android_export: bool = false

	func _get_name() -> String:
		return "BuildInfoAutoStamp"

	func _export_begin(features: PackedStringArray, is_debug: bool, _path: String, _flags: int) -> void:
		_is_android_export = features.has("android")
		_exported_preset_name = ""
		_exported_build_code = 0

		var version_name: String = ""
		var preset: EditorExportPreset = get_export_preset()
		if preset != null:
			_exported_preset_name = preset.get_preset_name()
			var code_val: Variant = preset.get_or_env("version/code", "")
			if code_val != null and str(code_val).is_valid_int():
				_exported_build_code = int(code_val)
			var name_val: Variant = preset.get_or_env("version/name", "")
			if name_val != null:
				version_name = str(name_val).strip_edges()

		var dt: Dictionary = Time.get_datetime_dict_from_system()
		var build_date: String = "%04d-%02d-%02d %02d:%02d" % [
			int(dt.get("year", 2026)),
			int(dt.get("month", 1)),
			int(dt.get("day", 1)),
			int(dt.get("hour", 0)),
			int(dt.get("minute", 0)),
		]

		var payload: Dictionary = {
			"build_code": _exported_build_code,
			"version_name": version_name,
			"build_date": build_date,
			"is_debug": is_debug,
		}
		var json_text: String = JSON.stringify(payload, "\t") + "\n"
		var json_bytes: PackedByteArray = json_text.to_utf8_buffer()

		# Write to disk (so Editor F5 runs also show the latest build stamp) and
		# inject directly into the exported PCK so the exported build always matches.
		var out_file: FileAccess = FileAccess.open(BUILD_INFO_PATH, FileAccess.WRITE)
		if out_file != null:
			out_file.store_string(json_text)
			out_file.close()
		add_file(BUILD_INFO_PATH, json_bytes, true)
		print("BuildInfoAutoStamp: stamped #%d (%s) for preset '%s'" % [
			_exported_build_code, build_date, _exported_preset_name
		])

	## Leaves out the regular copy of the stamp, since `_export_begin` already added the fresh one.
	## An APK with the same entry twice cannot be signed.
	func _export_file(path: String, _type: String, _features: PackedStringArray) -> void:
		if path == BUILD_INFO_PATH:
			skip()

	func _export_end() -> void:
		if !_is_android_export or _exported_preset_name.is_empty() or _exported_build_code <= 0:
			return
		var next_code: int = _exported_build_code + 1
		var preset: EditorExportPreset = get_export_preset()
		if preset != null:
			preset.set("version/code", next_code)
		_bump_preset_version_code_on_disk(_exported_preset_name, next_code)

	func _bump_preset_version_code_on_disk(preset_name: String, next_code: int) -> void:
		if !FileAccess.file_exists(PRESETS_PATH):
			return
		var text: String = FileAccess.get_file_as_string(PRESETS_PATH)
		var lines: PackedStringArray = text.split("\n")
		var target_idx: String = ""
		var current_section: String = ""
		for line: String in lines:
			var trimmed: String = line.strip_edges()
			if trimmed.begins_with("[preset.") and trimmed.ends_with("]") and !trimmed.ends_with(".options]"):
				current_section = trimmed.substr(8, trimmed.length() - 9)
			elif !current_section.is_empty() and trimmed == 'name="%s"' % preset_name:
				target_idx = current_section
				break
		if target_idx.is_empty():
			return

		var target_opt_header: String = "[preset.%s.options]" % target_idx
		var in_target_opts: bool = false
		var updated: bool = false
		for i: int in range(lines.size()):
			var trimmed: String = lines[i].strip_edges()
			if trimmed.begins_with("[") and trimmed.ends_with("]"):
				in_target_opts = (trimmed == target_opt_header)
			elif in_target_opts and trimmed.begins_with("version/code="):
				lines[i] = "version/code=%d" % next_code
				updated = true
				break

		if updated:
			var f: FileAccess = FileAccess.open(PRESETS_PATH, FileAccess.WRITE)
			if f != null:
				f.store_string("\n".join(lines))
				f.close()
				print("BuildInfoAutoStamp: bumped '%s' version/code -> %d in export_presets.cfg" % [
					preset_name, next_code
				])
